"""Exact identifier lookup for crash envelopes and cached release symbols."""

from collections import defaultdict
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import tempfile
import time
from urllib.error import HTTPError, URLError
from urllib.request import urlopen
import zipfile

from native_symbols import (
    SymbolError, elf_id, macho_ids, pdb_id, pe_codeview, run_tool, symbolize, text_vmaddr,
)

REPO = "abdulwahed-s/Huda"
ENGINE_BASE = "https://storage.googleapis.com/flutter_infra_release/flutter"
UUID = r"[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}"
ENGINE_MODULES = {
    "android": "libflutter.so", "ios": "Flutter", "macos": "FlutterMacOS",
    "windows": "flutter_windows.dll",
}
ENGINE_ARTIFACTS = {
    "ios": "ios-release/artifacts.zip",
    "macos": "darwin-x64-release/framework.zip",
    "windows": "windows-x64-release/windows-x64-flutter.zip",
}


def frame_id(frame, platform):
    if platform in ("ios", "macos"):
        value = str(frame.get("uuid", "")).lower()
        return value if re.fullmatch(UUID, value) else None
    if platform == "windows" and frame.get("pdb_guid"):
        value = str(frame["pdb_guid"]).lower()
        age = frame.get("pdb_age")
        if re.fullmatch(UUID, value) and type(age) is int and age > 0:
            return f"{value}+{age}"
        return None
    value = str(frame.get("build_id", "")).lower()
    return value if re.fullmatch(r"[a-f0-9]{4,128}", value) else None


def frame_offset(frame, platform):
    key = {"android": "rel_pc", "windows": "rva"}.get(platform, "offset")
    offset = frame.get(key)
    try:
        if isinstance(offset, str):
            offset = int(offset, 16 if offset.lower().startswith("0x") else 10)
        return offset if type(offset) is int and offset >= 0 else None
    except ValueError:
        return None


def module_name(frame):
    return re.split(r"[/\\]", str(frame.get("module") or ""))[-1]


def safe_member(name):
    path = PurePosixPath(name)
    if path.is_absolute() or ".." in path.parts or ":" in name or "\\" in name or not path.parts:
        raise SymbolError("Invalid path in symbol archive")
    return path


class Symbols:
    def __init__(self, directories, cache, online, warning):
        self.directories = directories
        self.cache = cache
        self.online = online
        self.warning = warning
        self.manifests = {}
        self.local = None
        self.local_dwarf = []
        self.local_sidecars = []
        self.checked = {}
        self.resolved = {}
        self.refreshed = False
        self._load_manifests()

    def _load_manifests(self):
        paths = []
        for directory in [*self.directories, self.cache / "releases"]:
            paths.extend(directory.rglob("*symbols-manifest.json"))
        for path in sorted(set(paths)):
            if path in self.manifests:
                continue
            try:
                data = json.loads(path.read_text(encoding="utf-8"))
                if data.get("schema") != 1 or not isinstance(data.get("symbols"), dict):
                    raise ValueError
                self.manifests[path] = data
            except (OSError, ValueError, AttributeError):
                self.warning(f"Ignoring invalid symbol manifest {path.name}")

    def _refresh_manifests(self):
        if not self.online or self.refreshed:
            return
        self.refreshed = True
        marker = self.cache / "release-index-time"
        if marker.exists() and time.time() - marker.stat().st_mtime < 3600:
            return
        try:
            tags = run_tool([
                "gh", "api", f"repos/{REPO}/releases", "--paginate",
                "--jq", '.[] | select(any(.assets[]; .name | endswith("-symbols-manifest.json"))) | .tag_name',
            ], timeout=120).splitlines()
            for tag in tags:
                directory = self.cache / "releases" / hashlib.sha256(tag.encode()).hexdigest()
                if not any(directory.glob("*symbols-manifest.json")):
                    self._download_release(tag, "*-symbols-manifest.json", directory)
            marker.parent.mkdir(parents=True, exist_ok=True)
            marker.touch()
        except SymbolError as error:
            self.warning(str(error))
        self._load_manifests()

    def _download_release(self, tag, pattern, directory):
        directory.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=directory) as scratch:
            run_tool([
                "gh", "release", "download", "--repo", REPO, "--pattern", pattern,
                "--dir", scratch, "--", tag,
            ], timeout=600)
            for file in Path(scratch).iterdir():
                if file.is_file():
                    file.replace(directory / file.name)

    def _records(self, identifier, platform):
        for path, data in self.manifests.items():
            primary = data["symbols"].get(identifier)
            if isinstance(primary, dict):
                for record in [primary, *primary.get("alternates", [])]:
                    if record.get("platform") == platform:
                        yield path, record

    def _verified(self, file, identifier, platform, pdb=None):
        key = (file, identifier, platform, pdb)
        if key in self.checked:
            return self.checked[key]
        result = None
        if file.is_file():
            try:
                if platform in ("ios", "macos"):
                    arch = macho_ids(file).get(identifier)
                    if arch:
                        result = (file, arch, text_vmaddr(file, arch))
                elif platform == "windows" and "+" in identifier:
                    info = pe_codeview(file)
                    if info and info.key == identifier:
                        siblings = list(file.parent.glob("*.pdb"))
                        matching = pdb or next(
                            (item for item in siblings if item.name.lower() == info.pdb_name.lower()), None,
                        )
                        if matching and matching.name.lower() == info.pdb_name.lower() and pdb_id(matching) == identifier:
                            if matching.parent != file.parent:
                                raise SymbolError("PE and its PDB must be siblings")
                            with matching.open("rb") as pdb_file:
                                if pdb_file.read(4) != b"BSJB":
                                    result = (file, None, None)
                elif elf_id(file) == identifier:
                    result = (file, None, None)
            except (OSError, SymbolError):
                pass
        self.checked[key] = result
        return result

    def _local_matches(self, identifier, platform, module):
        if self.local is None:
            self.local = defaultdict(list)
            for directory in self.directories:
                for path in directory.rglob("*"):
                    if path.is_file():
                        self.local[path.name].append(path)
                        if path.parent.name == "DWARF":
                            self.local_dwarf.append(path)
                        elif path.suffix == ".debug":
                            self.local_sidecars.append(path)
        paths = self.local[module] + self.local[f"{module}.debug"]
        if platform in ("ios", "macos"):
            paths += self.local_dwarf
        elif platform in ("android", "linux"):
            paths += self.local_sidecars
        for path in dict.fromkeys(paths):
            if result := self._verified(path, identifier, platform):
                yield result

    def _member(self, zip_path, name):
        name = safe_member(name).as_posix()
        stat = zip_path.stat()
        key = hashlib.sha256(f"{zip_path.resolve()}:{stat.st_size}:{stat.st_mtime_ns}".encode()).hexdigest()
        directory = self.cache / "extracted" / key
        path = directory / name
        if not path.is_file():
            path.parent.mkdir(parents=True, exist_ok=True)
            with zipfile.ZipFile(zip_path) as archive, archive.open(name) as input_file:
                with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as output:
                    temporary = Path(output.name)
                    try:
                        shutil.copyfileobj(input_file, output)
                        output.close()
                        temporary.replace(path)
                    finally:
                        temporary.unlink(missing_ok=True)
        return path

    def _archive_match(self, manifest, record, identifier, platform):
        member = record.get("path_in_zip")
        if not member:
            return None
        asset = record.get("asset")
        if asset and Path(asset).name == asset and re.fullmatch(r"Huda-[A-Za-z0-9_.+-]+\.zip", asset):
            archive = manifest.parent / asset
            # Job fragments may be used directly before create-release renames files.
            if not archive.is_file() and (fragment := manifest.parent / "symbols.zip").is_file():
                archive = fragment
            if not archive.is_file() and self.online:
                suffix = {"android": "android-symbols", "ios": "ios-dSYMs", "macos": "macos-dSYMs",
                          "windows": "windows-symbols", "linux": "linux-symbols"}[platform]
                tail = f"-{suffix}.zip"
                if not asset.endswith(tail):
                    return None
                tag = "v" + asset[len("Huda-"):-len(tail)]
                try:
                    self._download_release(f"symbols-{tag}", asset, manifest.parent)
                except SymbolError:
                    # Up to 5.2.1 the symbols were attached to the app release.
                    self._download_release(tag, asset, manifest.parent)
            if archive.is_file():
                pdb = record.get("pdb_path_in_zip")
                if pdb:
                    pdb = self._member(archive, pdb)
                return self._verified(self._member(archive, member), identifier, platform, pdb)
        return self._verified(manifest.parent / safe_member(member), identifier, platform)

    def _engine_archives(self, identifier, platform, module, device):
        if ENGINE_MODULES.get(platform) != module:
            return
        for _, record in self._records(identifier, platform):
            engine, arch = record.get("flutter_engine"), record.get("arch")
            if not engine or not re.fullmatch(r"[a-f0-9]{40}", engine):
                continue
            if platform == "android":
                arch = arch or device.get("abi") or device.get("arch")
                target = {"arm64-v8a": "arm64", "armeabi-v7a": "arm", "x86_64": "x64"}.get(arch)
                if not target:
                    continue
                artifact = f"android-{target}-release/symbols.zip"
            else:
                artifact = ENGINE_ARTIFACTS[platform]
            directory = self.cache / "engines" / engine
            path = directory / artifact.replace("/", "-")
            if not path.is_file():
                if not self.online:
                    continue
                path.parent.mkdir(parents=True, exist_ok=True)
                try:
                    with urlopen(f"{ENGINE_BASE}/{engine}/{artifact}", timeout=60) as response:
                        with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as output:
                            temporary = Path(output.name)
                            try:
                                shutil.copyfileobj(response, output)
                                output.close()
                                temporary.replace(path)
                            finally:
                                temporary.unlink(missing_ok=True)
                except (HTTPError, URLError, TimeoutError, OSError):
                    self.warning(f"Could not download Flutter engine symbols for {platform}/{arch or 'default'}")
                    continue
            yield path

    def _engine_matches(self, identifier, platform, module, device):
        for path in dict.fromkeys(self._engine_archives(identifier, platform, module, device)):
            with zipfile.ZipFile(path) as archive:
                names = set(archive.namelist())
            for name in sorted(names):
                if PurePosixPath(name).name != module:
                    continue
                if platform in ("ios", "macos") and "/DWARF/" not in name:
                    continue
                pdb = None
                if platform == "windows":
                    pdb_name = name + ".pdb"
                    if pdb_name not in names:
                        continue
                    pdb = self._member(path, pdb_name)
                if result := self._verified(self._member(path, name), identifier, platform, pdb):
                    yield result

    def candidates(self, identifier, platform, module, device):
        key = (identifier, platform, module)
        if key not in self.resolved:
            files = list(self._local_matches(identifier, platform, module))
            self.resolved[key] = {
                "files": files, "paths": set(files), "records": set(), "engine": False,
            }
        state = self.resolved[key]
        yield from state["files"]
        for refresh in (False, True):
            if refresh:
                self._refresh_manifests()
            for manifest, record in self._records(identifier, platform):
                key = (manifest, record.get("path_in_zip"))
                if key in state["records"]:
                    continue
                state["records"].add(key)
                try:
                    result = self._archive_match(manifest, record, identifier, platform)
                except (OSError, KeyError, zipfile.BadZipFile, SymbolError) as error:
                    self.warning(f"Could not read matching release symbol asset: {type(error).__name__}")
                    continue
                if result and result not in state["paths"]:
                    state["paths"].add(result)
                    state["files"].append(result)
                    yield result
        if not state["engine"]:
            state["engine"] = True
            try:
                for result in self._engine_matches(identifier, platform, module, device):
                    if result not in state["paths"]:
                        state["paths"].add(result)
                        state["files"].append(result)
                        yield result
            except (OSError, KeyError, zipfile.BadZipFile, SymbolError) as error:
                self.warning(f"Could not read matching engine symbol asset: {type(error).__name__}")


APPLE_EXCEPTION_PLUMBING = {
    "corefoundation": {
        "__exceptionPreprocess", "-[NSException init]", "-[NSException initWithName:reason:userInfo:]",
        "+[NSException raise:format:]", "+[NSException raise:format:arguments:]",
    },
    "libobjc.a.dylib": {"objc_exception_throw", "_objc_exception_throw", "objc_exception_rethrow"},
    "libc++abi.dylib": {"__cxa_throw", "__cxa_rethrow"},
}


class MalformedEvent(ValueError):
    pass


DERIVED_FRAME_FIELDS = frozenset(("symbol", "symbol_location"))


def validate_threads(threads, *, with_symbols=False):
    if not isinstance(threads, list):
        raise MalformedEvent("threads")
    labels = {"module", "function", "raw"}
    if with_symbols:
        labels.update(DERIVED_FRAME_FIELDS)
    for thread in threads:
        if not isinstance(thread, dict):
            raise MalformedEvent("thread")
        frames = thread.get("frames")
        if not isinstance(frames, list) or any(not isinstance(frame, dict) for frame in frames):
            raise MalformedEvent("frames")
        if "crashed" in thread and type(thread["crashed"]) is not bool:
            raise MalformedEvent("thread flag")
        if "frames_total" in thread and type(thread["frames_total"]) is not int:
            raise MalformedEvent("frame count")
        for frame in frames:
            if any(frame.get(key) is not None and not isinstance(frame[key], str) for key in labels):
                raise MalformedEvent("frame label")


def captured_frame(frame):
    return {key: value for key, value in frame.items() if key not in DERIVED_FRAME_FIELDS}


def captured_threads(threads):
    if threads is None:
        return []
    validate_threads(threads)
    return [
        {**thread, "frames": [captured_frame(frame) for frame in thread["frames"]]}
        for thread in threads
    ]


def saved_threads(document):
    if document is None:
        return []
    threads = document.get("threads") if isinstance(document, dict) else document
    validate_threads(threads, with_symbols=True)
    return threads


def retain_saved_symbols(threads, previous, platform):
    if len(threads) != len(previous):
        return False
    retained = False
    for thread, saved_thread in zip(threads, previous):
        if len(thread["frames"]) != len(saved_thread["frames"]):
            continue
        if {key: value for key, value in thread.items() if key != "frames"} != {
            key: value for key, value in saved_thread.items() if key != "frames"
        }:
            continue
        for frame, saved in zip(thread["frames"], saved_thread["frames"]):
            if (frame.get("symbol") or not saved.get("symbol") or not frame_id(frame, platform)
                or frame_offset(frame, platform) is None or captured_frame(saved) != frame):
                continue
            frame["symbol"] = saved["symbol"]
            if saved.get("symbol_location"):
                frame["symbol_location"] = saved["symbol_location"]
            retained = True
    return retained


def validate_payload(payload):
    if not isinstance(payload, dict):
        raise MalformedEvent("payload")
    device = payload.get("device")
    if not isinstance(device, dict) or device.get("platform") not in ("android", "ios", "macos", "windows", "linux"):
        raise MalformedEvent("device platform")
    exception = payload.get("exception")
    if exception is not None:
        if not isinstance(exception, dict):
            raise MalformedEvent("exception")
        for key in ("signal", "mach_exception"):
            if exception.get(key) is not None and not isinstance(exception[key], dict):
                raise MalformedEvent("exception " + key)
    return device["platform"]


def skip_symbolic_frame(platform, kind, module, function):
    if platform == "windows":
        return module in ("ntdll.dll", "kernelbase.dll")
    if platform in ("ios", "macos"):
        return kind == "ns_exception" and function in APPLE_EXCEPTION_PLUMBING.get(module, ())
    if platform == "android" and module == "libart.so":
        return True
    return bool(function and re.match(
        r"^(?:abort|raise|kill|pthread_kill)(?:$|\()|^(?:__pthread_|__libc_|art::)", function,
    ))


def exception_identity(exception, platform, kind):
    if platform in ("ios", "macos") and kind == "ns_exception":
        name = exception.get("type")
        return [name] if isinstance(name, str) and 0 < len(name) <= 256 else None
    signal = exception.get("signal") or {}
    mach = exception.get("mach_exception") or {}
    code = exception.get("exception_code")

    def scalar(value):
        if type(value) is int:
            return value
        if isinstance(value, str) and 0 < len(value) <= 256:
            if re.fullmatch(r"-?(?:[0-9]+|0[xX][0-9a-fA-F]+)", value):
                return int(value, 16 if "x" in value.lower() else 10)
            return value
        return None

    values = [exception.get("type"), exception.get("mechanism"), signal.get("name"), signal.get("number")]
    if platform in ("linux", "android"):
        values += [signal.get("code"), signal.get("code_name")]
    elif platform in ("ios", "macos"):
        values += [mach.get("type"), mach.get("name"), mach.get("code")]
    elif platform == "windows":
        values.append(code)
    signature = [scalar(value) for value in values]
    return signature if any(value is not None for value in signature) else None


def symbolic_fingerprint(payload, threads, platform):
    kind = payload.get("kind")
    if kind not in ("native_crash", "native_handled", "ns_exception", "watchdog", "hang", "anr"):
        return None
    crashed = next((thread for thread in threads if thread.get("crashed")), {})
    keys = []
    has_symbol = False
    for frame in crashed.get("frames", []):
        module = module_name(frame).lower()
        function = frame.get("symbol") or frame.get("function")
        if skip_symbolic_frame(platform, kind, module, function):
            continue
        if not function or not module or module == "?" or function.startswith(("0x", "???")):
            return None
        keys.append(f"{module}!{function}")
        has_symbol = has_symbol or bool(frame.get("symbol"))
        if len(keys) == 3:
            break
    # A truncated or largely unresolved thread is too weak for automatic merging.
    if not has_symbol or len(keys) != 3:
        return None
    signature = exception_identity(payload.get("exception") or {}, platform, kind)
    if signature is None:
        return None
    value = [2, platform, kind, signature, *keys]
    return hashlib.sha1(json.dumps(value, separators=(",", ":")).encode()).hexdigest()


def symbolicate_payload(payload, symbols, warning):
    platform = validate_payload(payload)
    device = payload["device"]
    threads = captured_threads(payload.get("threads"))
    resolved = 0
    attempted = {}
    tool_errors = set()
    for thread in threads:
        for frame in thread["frames"]:
            identifier = frame_id(frame, platform)
            module = module_name(frame)
            offset = frame_offset(frame, platform)
            key = (identifier, offset, module)
            if identifier and offset is not None:
                if key not in attempted:
                    attempted[key] = None
                    for path, arch, base in symbols.candidates(identifier, platform, module, device):
                        try:
                            result = symbolize(path, offset, platform, arch, base)
                        except SymbolError as error:
                            if str(error) not in tool_errors:
                                warning(str(error))
                                tool_errors.add(str(error))
                            continue
                        if result:
                            attempted[key] = result
                            break
                if result := attempted[key]:
                    frame["symbol"], location = result
                    if location:
                        frame["symbol_location"] = location
                    resolved += 1
    return threads, resolved, symbolic_fingerprint(payload, threads, platform)
