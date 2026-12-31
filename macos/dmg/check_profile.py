#!/usr/bin/env python3
"""Prepares the entitlements for re-signing one bundle with Developer ID.

Reads the entitlements the bundle is signed with now, checks that the Developer
ID profile allows each one that needs a profile, and writes them out. macOS
refuses to open an app whose profile does not cover its entitlements, and
neither codesign nor notarization reports that.
"""
import argparse
import fnmatch
import hashlib
import plistlib
import subprocess
import sys

DEBUG_ONLY = ("com.apple.security.get-task-allow",)
NEEDS_PROFILE = (
    "com.apple.application-identifier",
    "com.apple.security.application-groups",
    "keychain-access-groups",
)


def fail(message):
    sys.exit(f"::error::{message}")


def run(*command):
    return subprocess.run(command, check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE).stdout


def as_list(value):
    return value if isinstance(value, list) else [value]


def allowed(wanted, granted):
    if granted is None:
        return False
    if isinstance(wanted, bool):
        return wanted == granted
    return all(
        any(fnmatch.fnmatchcase(str(item), str(pattern)) for pattern in as_list(granted))
        for item in as_list(wanted)
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bundle")
    parser.add_argument("profile")
    parser.add_argument("identity", help="SHA-1 of the signing certificate")
    parser.add_argument("output")
    args = parser.parse_args()

    signed = run("codesign", "-d", "--entitlements", "-", "--xml", args.bundle)
    if not signed:
        fail(f"{args.bundle} has no entitlements to carry over")
    entitlements = plistlib.loads(signed)
    for key in DEBUG_ONLY:
        entitlements.pop(key, None)

    profile = plistlib.loads(run("security", "cms", "-D", "-i", args.profile))
    name = profile.get("Name", args.profile)
    if not profile.get("ProvisionsAllDevices"):
        fail(f"'{name}' is not a Developer ID profile")
    certificates = {hashlib.sha1(c).hexdigest().upper() for c in profile["DeveloperCertificates"]}
    if args.identity.upper() not in certificates:
        fail(f"'{name}' was made for a different certificate")

    granted = profile["Entitlements"]
    missing = [
        key for key, value in entitlements.items()
        if (key in NEEDS_PROFILE or key.startswith("com.apple.developer."))
        and not allowed(value, granted.get(key))
    ]
    if missing:
        fail(f"'{name}' does not allow: {', '.join(missing)}")

    with open(args.output, "wb") as file:
        plistlib.dump(entitlements, file)
    print(f"{name}: covers all {len(entitlements)} entitlements")


if __name__ == "__main__":
    main()
