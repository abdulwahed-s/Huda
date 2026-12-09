"""Compare Huda's embedded timezone data with the latest IANA TZif files."""

from datetime import UTC, datetime
import io
import json
import os
from pathlib import Path
import struct
import subprocess
import sys
import tarfile
import tempfile
from urllib.request import urlopen
from zoneinfo import ZoneInfo

IANA = "https://data.iana.org/time-zones/tzdata-latest.tar.gz"
SOURCES = (
    "africa", "antarctica", "asia", "australasia", "europe", "northamerica",
    "southamerica", "etcetera", "factory", "backward",
)
DAY = 86400


def compile_latest(directory):
    with urlopen(IANA, timeout=60) as response:
        payload = response.read()
    with tarfile.open(fileobj=io.BytesIO(payload), mode="r:gz") as release:
        for name in (*SOURCES, "version"):
            (directory / name).write_bytes(release.extractfile(name).read())
    subprocess.run(["zic", "-b", "fat", "-d", str(directory / "zones"), *SOURCES],
                   cwd=directory, check=True)
    return (directory / "version").read_text().strip()


def explicit_transitions(data):
    # The TZif v2+ header follows the compatibility block. Read the 64-bit
    # transition times to include even transitions that leave the offset intact.
    counts = struct.unpack_from(">6i", data, 20)
    ut, std, leap, time, kinds, chars = counts
    second_header = 44 + ut + std + 8 * leap + 5 * time + 6 * kinds + chars
    count = struct.unpack_from(">i", data, second_header + 32)[0]
    return struct.unpack_from(f">{count}q", data, second_header + 44)


def reference_offset(zone, timestamp):
    return int(datetime.fromtimestamp(timestamp, zone).utcoffset().total_seconds())


def reference_transitions(zone, raw, start, end):
    transitions = {t for t in explicit_transitions(raw) if start < t < end}
    # TZif's POSIX footer can supply transitions after its explicit table ends.
    # An hourly search plus bisection detects those recurring clock changes.
    previous = start
    old = reference_offset(zone, previous)
    for current in range(start + 3600, end + 3600, 3600):
        current = min(current, end)
        value = reference_offset(zone, current)
        if value != old:
            low, high = previous, current
            while high - low > 1:
                mid = (low + high) // 2
                if reference_offset(zone, mid) == old:
                    low = mid
                else:
                    high = mid
            if high < end:
                transitions.add(high)
        previous, old = current, value
    return transitions


def stamp(value):
    return datetime.fromtimestamp(value, UTC).isoformat(timespec="seconds")


def offset_label(value):
    sign = "+" if value >= 0 else "-"
    hours, remainder = divmod(abs(value), 3600)
    minutes, seconds = divmod(remainder, 60)
    return f"{sign}{hours:02}:{minutes:02}:{seconds:02}"


def mismatches(record, raw, start, end):
    zone = ZoneInfo.from_file(io.BytesIO(raw))
    bundled = dict(record["transitions"])
    points = sorted({start, end, *range(start, end, DAY), *bundled,
                     *reference_transitions(zone, raw, start, end)})
    huda = record["initialOffset"]
    ranges = []
    for first, last in zip(points, points[1:]):
        huda = bundled.get(first, huda)
        reference = reference_offset(zone, first)
        if huda == reference:
            continue
        if ranges and ranges[-1][1:] == (first, huda, reference):
            ranges[-1] = (ranges[-1][0], last, huda, reference)
        else:
            ranges.append((first, last, huda, reference))
    fixture_differences = []
    for instant, offset in sorted(set(map(tuple, record["fixtures"]))):
        reference = reference_offset(zone, instant)
        if offset != reference:
            fixture_differences.append((instant, offset, reference))
    return ranges, fixture_differences


def utc_timestamp(text):
    return int(datetime.fromisoformat(text).timestamp())


class KnownDifferences:
    def __init__(self, entries, bundled, reference, start, end):
        self._pending = []
        self._stale = []
        for entry in entries:
            zone = entry["zone"]
            first = max(start, utc_timestamp(entry["fromUtc"]))
            last = min(end, utc_timestamp(entry["untilUtc"]))
            if bundled >= entry["expiresWhenBundledAtLeast"]:
                self._stale.append(f"- {zone}: known item resolved, remove it (bundled {bundled}).")
            elif first >= last or (bundled, reference) != (entry["bundledVersion"], entry["referenceVersion"]):
                self._stale.append(f"- {zone}: known item is stale for this date range or tzdb version pair.")
            else:
                offsets = entry["bundledOffsetSeconds"], entry["referenceOffsetSeconds"]
                self._pending.append((zone, (first, last, *offsets), entry["reason"]))

    def match(self, zone, observed):
        for index, (name, expected, reason) in enumerate(self._pending):
            if (zone, observed) == (name, expected):
                self._pending.pop(index)
                return reason
        return None

    def stale_items(self):
        return [
            *self._stale,
            *(f"- {zone}: recorded difference was not observed as specified, review or remove the known item."
              for zone, _, _ in self._pending),
        ]


def main():
    start = sys.argv[1] if len(sys.argv) == 2 else datetime.now(UTC).date().isoformat()
    rows = iter(subprocess.check_output(
        ["dart", "run", "tools/check_tzdata.dart", start], text=True
    ).splitlines())
    span = json.loads(next(rows))
    with tempfile.TemporaryDirectory(prefix="huda-tzdata-") as scratch:
        directory = Path(scratch)
        reference = compile_latest(directory)
        summary = [
            f"## Timezone freshness",
            f"Huda tzdb **{span['version']}** vs. IANA **{reference}**. "
            f"UTC window {stamp(span['start'])} to {stamp(span['end'])}.",
        ]
        entries = Path(".github/deep-checks/known-tz-differences.json")
        known = KnownDifferences(json.loads(entries.read_text()), span["version"],
                                 reference, span["start"], span["end"])
        acknowledged = []
        differences = []
        zones = 0
        fixture_samples = 0
        for line in rows:
            record = json.loads(line)
            zones += 1
            fixture_samples += len(record["fixtures"])
            name = record["name"]
            if record.get("missing"):
                differences.append(f"- {name} can be returned by the location flow and is absent from Huda tzdb.")
                continue
            file = directory / "zones" / name
            if not file.is_file():
                differences.append(f"- {name} is absent from IANA {reference}.")
                continue
            ranges, fixtures = mismatches(record, file.read_bytes(), span["start"], span["end"])
            for observed in ranges:
                first, last, huda, latest = observed
                detail = (f"{name} from {stamp(first)} until {stamp(last)} "
                          f"has Huda {offset_label(huda)} and IANA {offset_label(latest)}.")
                if reason := known.match(name, observed):
                    acknowledged.append(f"- **Known** — {detail} {reason}")
                else:
                    differences.append(f"- {detail}")
            if fixtures:
                instant, huda, latest = fixtures[0]
                differences.append(f"- {name} has {len(fixtures)} affected parity instants. "
                                   f"At {stamp(instant)} Huda uses {offset_label(huda)} "
                                   f"and IANA uses {offset_label(latest)}.")
        summary.append(f"Checked **{zones} zones** and **{fixture_samples} fixed fixture instants**.")
        summary.extend(acknowledged)
        differences.extend(known.stale_items())
        summary.extend(differences or ["All other checked offsets agree." if acknowledged
                                       else "All checked offsets agree."])
        if differences:
            summary.append("Update the Dart `timezone` package and verify the fixtures again. "
                           "Check Android and Apple OS tzdata and the Noda Time TZDB bundled by "
                           "the Windows taskbar and Linux tray.")
        output = "\n\n".join(summary) + "\n"
        print(output)
        if destination := os.environ.get("GITHUB_STEP_SUMMARY"):
            with Path(destination).open("a", encoding="utf-8") as handle:
                handle.write(output)
        return int(bool(differences))


if __name__ == "__main__":
    sys.exit(main())
