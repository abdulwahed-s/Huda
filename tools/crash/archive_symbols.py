#!/usr/bin/env python3
"""Package CI build output and assemble the public release symbol index."""

import argparse
import json
from pathlib import Path, PurePosixPath
import re
import shutil
import sys
import tempfile
import zipfile

from native_symbols import (
    SymbolError, elf_id, is_macho, macho_ids, pdb_id, pe_codeview, run_tool,
)

ARTIFACTS = {
    "android": ("android-native-symbols", "android-symbols"),
    "ios": ("ios-dsyms", "ios-dSYMs"),
    "macos": ("macos-dsyms", "macos-dSYMs"),
    "windows": ("windows-symbols", "windows-symbols"),
    "linux": ("linux-symbols", "linux-symbols"),
}
ANDROID_LIB = re.compile(r"(?:base/)?lib/([^/]+)/([^/]+\.so)")


def warning(message):
    print(f"::warning::{message}")


def save_json(path, data):
    path.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def release_version():
    pubspec = Path("pubspec.yaml").read_text(encoding="utf-8-sig")
    match = re.search(r"^version:\s*(\S+)\+(\d+)\s*$", pubspec, re.MULTILINE)
    if not match:
        raise SymbolError("Could not read version and build from pubspec.yaml")
    return match[1], int(match[2])


def flutter_metadata():
    # Resolve flutter.bat explicitly on Windows.
    executable = shutil.which("flutter")
    output = json.loads(run_tool([executable or "flutter", "--version", "--machine"]))
    for name in ("bin/cache/engine.stamp", "bin/internal/engine.version"):
        if executable:
            file = Path(executable).resolve().parent.parent / name
            if file.is_file():
                engine = file.read_text(encoding="utf-8").strip()
                if re.fullmatch(r"[0-9a-f]{40}", engine):
                    return output, engine
    engine = output.get("engineRevision")
    if not isinstance(engine, str) or not re.fullmatch(r"[0-9a-f]{40}", engine):
        raise SymbolError("Could not read Flutter artifact engine revision")
    return output, engine


def add_entry(symbols, identifier, entry):
    if identifier not in symbols:
        symbols[identifier] = entry
        return
    primary = symbols[identifier]
    if entry == {key: value for key, value in primary.items() if key != "alternates"}:
        return
    alternates = primary.setdefault("alternates", [])
    if entry not in alternates:
        alternates.append(entry)


def stage_android(args):
    variant = f"{args.flavor}Release"
    task = f"merge{variant[0].upper()}{variant[1:]}NativeLibs"
    merged = args.intermediates / "merged_native_libs" / variant / task / "out/lib"
    rows = []
    found_abis = set()
    missing_merged = set()
    with tempfile.TemporaryDirectory() as folder:
        shipped_lib = Path(folder, "lib.so")
        for package in args.packages:
            with zipfile.ZipFile(package) as archive:
                shipped = {match.groups(): member for member in archive.namelist()
                           if (match := ANDROID_LIB.fullmatch(member))}
                abis = {abi for abi, _ in shipped}
                if not abis:
                    raise SymbolError(f"No native libraries in {package.name}")
                found_abis.update(abis)
                for abi in abis:
                    for lib in ("libapp.so", "libflutter.so"):
                        if (abi, lib) not in shipped:
                            raise SymbolError(f"{package.name} lacks {abi}/{lib}")
                for (abi, lib), member in sorted(shipped.items()):
                    source = merged / abi / lib
                    if not source.is_file():
                        missing_merged.add(f"{abi}/{lib}")
                        continue
                    with archive.open(member) as input_file, shipped_lib.open("wb") as output:
                        shutil.copyfileobj(input_file, output)
                    exact_id = elf_id(shipped_lib)
                    source_id = elf_id(source)
                    if exact_id != source_id:
                        raise SymbolError(f"{package.name} and merged {abi}/{lib} have different build IDs")
                    if not exact_id:
                        warning(f"No build ID for {package.name}: {abi}/{lib}")
                        continue
                    member_path = f"{args.flavor}/{args.packaging}/{abi}/{lib}"
                    dest = args.stage / member_path
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    if dest.exists() and elf_id(dest) != exact_id:
                        raise SymbolError(f"Different build IDs at {member_path}")
                    shutil.copyfile(source, dest)
                    rows.append((exact_id, member_path, abi, lib))
    if args.packaging == "apk" and found_abis != {"arm64-v8a", "armeabi-v7a", "x86_64"}:
        raise SymbolError(f"Unexpected {args.flavor} APK ABIs: {', '.join(sorted(found_abis))}")
    if missing_merged:
        warning(f"Missing merged {args.flavor} symbols: {', '.join(sorted(missing_merged))}")
    args.stage.mkdir(parents=True, exist_ok=True)
    save_json(args.stage / f"{args.flavor}-{args.packaging}.json", rows)


def android_rows(stage):
    paths = {}
    for file in sorted(stage.glob("*.json")):
        for identifier, member, abi, module in json.loads(file.read_text(encoding="utf-8")):
            flavor, packaging = member.split("/")[:2]
            member = paths.setdefault((identifier, abi, module), member)
            yield identifier, stage / member, member, {
                "flavor": flavor, "packaging": packaging, "arch": abi, "module": module,
                "engine": module == "libflutter.so",
            }, None


def apple_rows(root, shipped_root, engine_module):
    engine_ids = set()
    if shipped_root and shipped_root.is_dir():
        # The product directory also holds build intermediates and other apps.
        # Only UUIDs actually present in the released product belong in its index.
        shipped = set()
        for path in sorted(shipped_root.rglob("*")):
            if path.is_file() and not path.is_symlink() and is_macho(path):
                image_ids = macho_ids(path)
                shipped.update(image_ids)
                if path.name == engine_module:
                    for identifier, arch in image_ids.items():
                        engine_ids.add(identifier)
                        yield identifier, None, None, {
                            "arch": arch, "module": engine_module, "engine": True,
                        }, None
    else:
        shipped = None
    for dsym in sorted(root.rglob("*.dSYM")):
        engine = dsym.name in ("Flutter.framework.dSYM", "FlutterMacOS.framework.dSYM")
        for file in sorted((dsym / "Contents/Resources/DWARF").glob("*")):
            if not file.is_file():
                continue
            # Keep whole bundles, including Info.plist and any relocation maps.
            for identifier, arch in macho_ids(file).items():
                if identifier in engine_ids or (shipped is not None and identifier not in shipped):
                    continue
                member = file.relative_to(root).as_posix()
                yield identifier, None if engine else dsym, None if engine else member, {
                    "arch": arch, "module": file.name, "engine": engine,
                }, None


def pe_rows(images, pdbs, prefix, *, engine_module=None):
    by_name = {}
    for path in pdbs:
        by_name.setdefault(path.name.lower(), []).append(path)
    for pe in images:
        if not pe.is_file() or pe.is_symlink():
            continue
        info = pe_codeview(pe)
        if not info:
            continue
        engine = pe.name.lower() == engine_module
        extra = {"module": pe.name, "engine": engine}
        if engine:
            yield info.key, None, None, extra, None
            continue
        matches = by_name.get(info.pdb_name.lower(), [])
        pdb = next((path for path in matches if pdb_id(path) == info.key), None)
        if pdb is None:
            if matches:
                warning(f"CodeView GUID+age differs from available PDB for {pe.name}")
            continue
        member = f"{prefix}/{pe.name}"
        pdb_member = f"{prefix}/{info.pdb_name}"
        extra["pdb_path_in_zip"] = pdb_member
        yield info.key, pe, member, extra, (pdb, pdb_member)


def windows_rows(root, pdb_root):
    companion = root / "prayer_taskbar"
    images = sorted([*root.glob("*.dll"), *root.glob("*.exe")])
    yield from pe_rows(images, sorted(pdb_root.rglob("*.pdb")), "runner", engine_module="flutter_windows.dll")
    yield from pe_rows(
        sorted([*companion.glob("*.dll"), *companion.glob("*.exe")]),
        sorted(companion.glob("*.pdb")), "prayer_taskbar",
    )
    aot = root / "data/app.so"
    if aot.is_file() and (identifier := elf_id(aot)):
        yield identifier, aot, "data/app.so", {"module": "app.so"}, None


def linux_rows(root, sidecar_root):
    companion = root / "prayer-tray"
    sidecars = {path.name: path for path in sorted(sidecar_root.glob("*.debug"))}
    for image in sorted([root / "huda", *(root / "lib").rglob("*")]):
        if not image.is_file() or image.is_symlink():
            continue
        identifier = elf_id(image)
        if not identifier:
            continue
        debug = sidecars.get(image.name + ".debug")
        extra = {"module": image.name}
        if debug and elf_id(debug) == identifier:
            yield identifier, debug, debug.name, extra, None
        elif image.name == "libapp.so":
            yield identifier, image, "lib/libapp.so", extra, None
        else:
            if debug:
                warning(f"Snap GNU build ID differs from exported {debug.name}")
            yield identifier, None, None, extra, None
    yield from pe_rows(
        sorted(companion.glob("Huda.*.dll")),
        sorted(companion.glob("Huda.*.pdb")), "prayer-tray",
    )


def archive_platform(args):
    platform = args.platform
    version, build = release_version()
    metadata, engine = flutter_metadata() if platform != "linux" else (None, None)
    assets = {
        "android": lambda: android_rows(args.root),
        "ios": lambda: apple_rows(args.root, args.shipped_root, "Flutter"),
        "macos": lambda: apple_rows(args.root, args.shipped_root, "FlutterMacOS"),
        "linux": lambda: linux_rows(args.root, args.sidecars),
        "windows": lambda: windows_rows(args.root, args.sidecars),
    }
    args.output.mkdir(parents=True, exist_ok=True)
    symbols = {}
    archived = set()
    with zipfile.ZipFile(args.output / "symbols.zip", "w", zipfile.ZIP_DEFLATED, compresslevel=3) as archive:
        for identifier, source, member, extra, companion in assets[platform]():
            entry = {
                "asset": f"Huda-{version}-{ARTIFACTS[platform][1]}.zip" if source else None,
                "path_in_zip": member, "platform": platform, "flavor": None,
                "version": version, "build": build, **extra,
            }
            if entry.get("engine") and engine:
                entry["flutter_engine"] = engine
            add_entry(symbols, identifier, entry)
            if not source:
                continue
            files = [companion] if companion else []
            if source.is_dir():
                parent = source.parents[0]
                member_parent = PurePosixPath(member)
                while member_parent.name != source.name:
                    member_parent = member_parent.parent
                files.extend(
                    (path, (member_parent.parent / path.relative_to(parent).as_posix()).as_posix())
                    for path in sorted(source.rglob("*")) if path.is_file() and not path.is_symlink()
                )
            else:
                files.append((source, member))
            for file, name in files:
                if name not in archived:
                    archive.write(file, name)
                    archived.add(name)
    if not archived:
        warning(f"No {platform} symbol files were found in the release build")
        (args.output / "symbols.zip").unlink()
    save_json(args.output / "symbols-manifest.json", {
        "schema": 1, "version": version, "build": build, "platform": platform,
        "flutter": metadata, "flutter_engine": engine, "symbols": symbols,
    })
    print(f"{platform}: {len(symbols)} exact IDs, {len(archived)} archived files")


def merge_manifests(args):
    symbols = {}
    flutter = {}
    engines = {}
    args.output.mkdir(parents=True, exist_ok=True)
    version, build = release_version()
    for platform, (artifact_name, asset_suffix) in ARTIFACTS.items():
        folder = args.artifacts / artifact_name
        manifest = folder / "symbols-manifest.json"
        if not manifest.is_file():
            warning(f"Missing {artifact_name} manifest")
            continue
        fragment = json.loads(manifest.read_text(encoding="utf-8"))
        if (fragment["schema"], fragment["version"], fragment["build"], fragment["platform"]) != (
            1, version, build, platform,
        ):
            raise SymbolError(f"Release metadata mismatch for {artifact_name}")
        flutter[platform] = fragment["flutter"]
        engines[platform] = fragment["flutter_engine"]
        zip_file = folder / "symbols.zip"
        if zip_file.is_file():
            with zipfile.ZipFile(zip_file) as archive:
                members = set(archive.namelist())
            shutil.copyfile(zip_file, args.output / f"Huda-{args.release_version}-{asset_suffix}.zip")
        else:
            members = set()
        for identifier, entry in fragment["symbols"].items():
            alternates = entry.pop("alternates", [])
            for record in [entry, *alternates]:
                if record.get("asset"):
                    for key in ("path_in_zip", "pdb_path_in_zip"):
                        if key in record and record[key] not in members:
                            raise SymbolError(f"Manifest member missing from {artifact_name}: {record[key]}")
                    record["asset"] = f"Huda-{args.release_version}-{asset_suffix}.zip"
                add_entry(symbols, identifier, record)
    save_json(args.output / f"Huda-{args.release_version}-symbols-manifest.json", {
        "schema": 1, "version": version, "build": build,
        "flutter": flutter, "flutter_engines": engines, "symbols": symbols,
    })


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(required=True)
    stage = commands.add_parser("stage-android")
    stage.add_argument("flavor", choices=("gplay", "foss", "appgallery"))
    stage.add_argument("packaging", choices=("apk", "aab"))
    stage.add_argument("packages", type=Path, nargs="+")
    stage.add_argument("--intermediates", type=Path, default=Path("build/app/intermediates"))
    stage.add_argument("--stage", type=Path, default=Path("build/crash-symbols/android-stage"))
    stage.set_defaults(run=stage_android)
    build = commands.add_parser("archive")
    build.add_argument("platform", choices=tuple(ARTIFACTS))
    build.add_argument("root", type=Path)
    build.add_argument("--output", type=Path, default=Path("build/crash-symbols/artifact"))
    build.add_argument("--sidecars", type=Path)
    build.add_argument("--shipped-root", type=Path)
    build.set_defaults(run=archive_platform)
    merge = commands.add_parser("merge")
    merge.add_argument("artifacts", type=Path)
    merge.add_argument("output", type=Path)
    merge.add_argument("release_version")
    merge.set_defaults(run=merge_manifests)
    args = parser.parse_args()
    if getattr(args, "platform", None) in ("linux", "windows") and not args.sidecars:
        parser.error("--sidecars is required for Linux and Windows")
    try:
        args.run(args)
    except (OSError, ValueError, SymbolError, zipfile.BadZipFile) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
