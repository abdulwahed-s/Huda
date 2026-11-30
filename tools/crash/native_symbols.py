"""Read exact native image identifiers and invoke the platform symbolizers."""

from dataclasses import dataclass
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import uuid


class SymbolError(Exception):
    pass


def run_tool(args, *, timeout=60):
    try:
        result = subprocess.run(
            [str(arg) for arg in args], check=True, capture_output=True,
            text=True, encoding="utf-8", errors="replace", timeout=timeout,
            env={key: value for key, value in os.environ.items() if key != "HUDA_SUPABASE_SERVICE_KEY"},
        )
    except FileNotFoundError:
        raise SymbolError(f"Tool unavailable: {args[0]}") from None
    except (subprocess.CalledProcessError, subprocess.TimeoutExpired):
        raise SymbolError(f"{Path(args[0]).name} could not read {Path(args[-1]).name}") from None
    return result.stdout


def llvm_tool(name):
    override = os.environ.get("HUDA_" + name.upper().replace("-", "_"))
    if override:
        return override
    if executable := shutil.which(name):
        return executable
    sdk = os.environ.get("ANDROID_SDK_ROOT") or os.environ.get("ANDROID_HOME")
    if sdk:
        paths = sorted(Path(sdk).glob(f"ndk/*/toolchains/llvm/prebuilt/*/bin/{name}"), reverse=True)
        if paths:
            return paths[0]
    return name


def elf_id(path):
    with path.open("rb") as file:
        if file.read(4) != b"\x7fELF":
            return None
    readelf = llvm_tool("llvm-readelf")
    if readelf == "llvm-readelf":
        readelf = shutil.which("readelf") or readelf
    output = run_tool([readelf, "-n", path])
    found = re.search(r"Build ID:\s*([0-9a-f]+)", output, flags=re.IGNORECASE)
    return found[1].lower() if found else None


def macho_ids(path):
    output = run_tool(["dwarfdump", "--uuid", path])
    return {
        uuid_text.lower(): arch
        for uuid_text, arch in re.findall(r"UUID: ([0-9A-Fa-f-]+) \(([^)]+)\)", output)
    }


def is_macho(path):
    with path.open("rb") as file:
        return file.read(4) in (
            b"\xfe\xed\xfa\xce", b"\xce\xfa\xed\xfe",
            b"\xfe\xed\xfa\xcf", b"\xcf\xfa\xed\xfe",
            b"\xca\xfe\xba\xbe", b"\xbe\xba\xfe\xca",
            b"\xca\xfe\xba\xbf", b"\xbf\xba\xfe\xca",
        )


@dataclass(frozen=True)
class CodeView:
    guid: str
    age: int
    pdb_name: str

    @property
    def key(self):
        return f"{self.guid}+{self.age}"


def pe_codeview(path):
    """Read RSDS from the PE debug directory, through its containing section."""
    with path.open("rb") as file:
        def read_at(position, count):
            file.seek(position)
            data = file.read(count)
            if len(data) != count:
                raise ValueError("truncated PE")
            return data

        try:
            if read_at(0, 2) != b"MZ":
                return None
            coff = struct.unpack("<I", read_at(0x3C, 4))[0]
            header = read_at(coff, 24)
            if header[:4] != b"PE\0\0":
                return None
            count = struct.unpack_from("<H", header, 6)[0]
            option_size = struct.unpack_from("<H", header, 20)[0]
            optional = read_at(coff + 24, option_size)
            offset = {0x10B: 96, 0x20B: 112}.get(struct.unpack_from("<H", optional)[0])
            if offset is None or struct.unpack_from("<I", optional, offset - 4)[0] <= 6:
                return None
            rva, size = struct.unpack_from("<II", optional, offset + 6 * 8)
            if not rva or not 28 <= size <= 65536 or count > 96:
                return None
            sections = read_at(coff + 24 + option_size, count * 40)
            for index in range(0, len(sections), 40):
                virtual, raw_size, raw = struct.unpack_from("<III", sections, index + 12)
                if virtual <= rva and rva + size <= virtual + raw_size:
                    debug = read_at(raw + rva - virtual, size)
                    break
            else:
                return None
            for index in range(0, len(debug) - 27, 28):
                kind, length, _, position = struct.unpack_from("<IIII", debug, index + 12)
                if kind != 2 or not 24 < length <= 65536 or not position:
                    continue
                record = read_at(position, length)
                if record[:4] != b"RSDS":
                    continue
                age = struct.unpack_from("<I", record, 20)[0]
                name = record[24:].split(b"\0", 1)[0].decode("utf-8", "replace")
                name = re.split(r"[/\\]", name)[-1]
                if age and re.fullmatch(r"[^/\\:]+\.pdb", name, flags=re.IGNORECASE):
                    return CodeView(str(uuid.UUID(bytes_le=record[4:20])), age, name)
        except (struct.error, ValueError, OverflowError):
            return None
    return None


def pdb_id(path):
    """Read PDB stream 1 (MSF 7) or #Pdb metadata (portable .NET PDB)."""
    with path.open("rb") as file:
        header = file.read(56)
        try:
            if header.startswith(b"BSJB"):
                version_size = struct.unpack_from("<I", header, 12)[0]
                if version_size > 4096:
                    return None
                file.seek(16 + version_size)
                _, count = struct.unpack("<HH", file.read(4))
                for _ in range(min(count, 32)):
                    offset, size = struct.unpack("<II", file.read(8))
                    name = b""
                    for _ in range(8):
                        chunk = file.read(4)
                        name += chunk
                        if not chunk or b"\0" in chunk:
                            break
                    if name.split(b"\0", 1)[0] == b"#Pdb" and size >= 20:
                        file.seek(offset)
                        return f"{uuid.UUID(bytes_le=file.read(16))}+1"
                return None
            if not header.startswith(b"Microsoft C/C++ MSF 7.00\r\n\x1aDS\0\0\0"):
                return None
            block_size, _, total, directory_size, _, block_map = struct.unpack_from("<6I", header, 32)
            if block_size not in (512, 1024, 2048, 4096, 8192, 16384, 32768):
                return None
            blocks = (directory_size + block_size - 1) // block_size
            if not 0 < blocks <= block_size // 4 or block_map >= total:
                return None
            file.seek(block_map * block_size)
            page_numbers = struct.unpack(f"<{blocks}I", file.read(blocks * 4))
            directory = bytearray()
            for page in page_numbers:
                if page >= total:
                    return None
                file.seek(page * block_size)
                directory.extend(file.read(block_size))
            count = struct.unpack_from("<I", directory)[0]
            if count < 2 or 4 + 4 * count > directory_size:
                return None
            stream0, stream1 = struct.unpack_from("<2I", directory, 4)
            first_page = 4 + 4 * count
            if stream0 != 0xFFFFFFFF:
                first_page += 4 * ((stream0 + block_size - 1) // block_size)
            if stream1 < 28 or stream1 == 0xFFFFFFFF or first_page + 4 > directory_size:
                return None
            page = struct.unpack_from("<I", directory, first_page)[0]
            if page >= total:
                return None
            file.seek(page * block_size + 8)
            age, raw_uuid = struct.unpack("<I16s", file.read(20))
            return f"{uuid.UUID(bytes_le=raw_uuid)}+{age}"
        except (struct.error, ValueError, OverflowError):
            return None


def text_vmaddr(path, arch):
    output = run_tool(["otool", "-arch", arch, "-l", path])
    match = re.search(r"^\s*segname __TEXT\s*\n\s*vmaddr (0x[0-9a-f]+)", output, re.MULTILINE)
    if not match:
        raise SymbolError("Mach-O has no __TEXT vmaddr")
    return int(match[1], 16)


def symbolize(path, offset, platform, arch=None, base=None):
    if platform in ("ios", "macos"):
        address = base + offset
        output = run_tool(["atos", "-arch", arch, "-o", path, "-l", hex(base), hex(address)])
        line = output.strip()
        if not line or line.startswith(("0x", "???")) or " (in " not in line:
            return None
        function, detail = line.split(" (in ", 1)
        function = re.sub(r" \+ \d+$", "", function)
        if not function or re.fullmatch(r"0x[0-9a-fA-F]+", function):
            return None
        location = re.search(r"\) \((.+):([0-9]+)\)$", detail)
        return function, f"{Path(location[1]).name}:{location[2]}" if location else None
    args = [llvm_tool("llvm-symbolizer"), f"--obj={path}", "--no-inlines"]
    if platform == "windows" and path.suffix.lower() != ".so":
        args += ["--relative-address"]
    output = run_tool([*args, hex(offset)]).splitlines()
    if not output or output[0] in ("", "??"):
        return None
    location = output[1] if len(output) > 1 and not output[1].startswith("??") else None
    if location:
        location = re.split(r"[/\\]", location)[-1]
    return output[0], location
