"""Reject integration-test code or frameworks in shipped bundles."""

import argparse
from pathlib import Path
import re
import subprocess
import sys
import zipfile


APPLE_MARKERS = (b"integrationtestplugin", b"integration_test", b"xctest")
ANDROID_MARKERS = (
    b"dev/flutter/plugins/integration_test",
    b"dev.flutter.plugins.integration_test",
)


def apple_findings(bundle):
    if not bundle.is_dir() or bundle.suffix != ".app":
        raise ValueError(f"Expected an Apple app bundle: {bundle}")
    executable_count = 0
    for path in bundle.rglob("*"):
        if any(marker.decode() in path.name.lower() for marker in APPLE_MARKERS):
            yield f"test component at {path.relative_to(bundle)}"
        if not path.is_file() or path.is_symlink():
            continue
        if path.stat().st_mode & 0o111 == 0 and path.suffix != ".dylib":
            continue
        if b"Mach-O" not in subprocess.check_output(["file", "-b", str(path)]):
            continue
        executable_count += 1
        dependencies = subprocess.check_output(["otool", "-L", str(path)]).lower()
        if any(marker in dependencies for marker in APPLE_MARKERS):
            yield f"test library dependency in {path.relative_to(bundle)}"
        strings = subprocess.check_output(["strings", "-a", str(path)]).lower()
        if b"integrationtestplugin" in strings or b"integration_test" in strings:
            yield f"integration-test code in {path.relative_to(bundle)}"
    if executable_count == 0:
        raise ValueError(f"No Mach-O files inspected in {bundle}")


def android_findings(bundle):
    if bundle.suffix not in {".apk", ".aab"}:
        raise ValueError(f"Expected an Android APK or AAB: {bundle}")
    with zipfile.ZipFile(bundle) as archive:
        dex_files = [
            name for name in archive.namelist()
            if re.fullmatch(r"classes\d*\.dex", Path(name).name)
        ]
        if not dex_files:
            raise ValueError(f"No DEX files found in {bundle}")
        for name in dex_files:
            contents = archive.read(name)
            if any(marker in contents for marker in ANDROID_MARKERS):
                yield f"integration-test class or reference in {name}"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("platform", choices=("apple", "android"))
    parser.add_argument("bundles", nargs="+", type=Path)
    args = parser.parse_args()
    inspect = apple_findings if args.platform == "apple" else android_findings
    failed = False
    for bundle in args.bundles:
        try:
            findings = list(inspect(bundle))
        except (OSError, ValueError, subprocess.CalledProcessError, zipfile.BadZipFile) as error:
            findings = [f"inspection failed: {error}"]
        for finding in findings:
            print(f"{bundle}: {finding}", file=sys.stderr)
        if findings:
            failed = True
        else:
            print(f"{bundle}: release bundle check passed")
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
