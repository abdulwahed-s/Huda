"""Summarize named suites from JUnit XML, VSTest TRX, or XCTest results."""

import glob
import json
import os
from pathlib import Path
import subprocess
import sys
import xml.etree.ElementTree as ET


def counts(path):
    if path.endswith(".xcresult"):
        data = json.loads(subprocess.check_output(
            ["xcrun", "xcresulttool", "get", "test-results", "summary", "--path", path]
        ))
        return data["passedTests"], data["failedTests"], data["skippedTests"]

    root = ET.parse(path).getroot()
    if path.endswith(".trx"):
        counters = root.find(".//{*}Counters")
        if counters is None:
            raise ValueError("Missing TRX counters")
        passed = int(counters.attrib["passed"])
        skipped = int(counters.get("notExecuted", 0))
        return passed, int(counters.attrib["total"]) - passed - skipped, skipped

    tests = root.findall(".//testcase")
    failures = sum(test.find("failure") is not None or test.find("error") is not None
                   for test in tests)
    skipped = sum(test.find("skipped") is not None for test in tests)
    return len(tests) - failures - skipped, failures, skipped


def main():
    rows = [
        "| Suite | Result | Passed | Failed | Skipped |",
        "| --- | --- | ---: | ---: | ---: |",
    ]
    unsuccessful = False
    for suite in sys.argv[1:]:
        name, pattern = suite.split("=", 1)
        try:
            results = [counts(path) for path in sorted(glob.glob(pattern))]
            passed, failed, skipped = map(sum, zip(*results, strict=True)) if results else (0, 0, 0)
            status = "Failed" if failed else "Passed" if passed else "No passing tests"
            rows.append(f"| {name} | {status} | {passed} | {failed} | {skipped} |")
            unsuccessful |= bool(failed) or not passed
        except (OSError, ET.ParseError, KeyError, ValueError, subprocess.CalledProcessError) as error:
            print(f"{name}: {error}", file=sys.stderr)
            rows.append(f"| {name} | Results unavailable | — | — | — |")
            unsuccessful = True
    summary = "\n".join(rows) + "\n"
    print(summary)
    if destination := os.environ.get("GITHUB_STEP_SUMMARY"):
        with Path(destination).open("a", encoding="utf-8") as output:
            output.write(summary)
    return int(unsuccessful)


if __name__ == "__main__":
    sys.exit(main())
