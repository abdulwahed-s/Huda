"""Regression tests for the scoped timezone acknowledgements."""

import runpy
import unittest
from pathlib import Path


check = runpy.run_path(str(Path(__file__).with_name("check-tzdata.py")))
known_differences = check["KnownDifferences"]
timestamp = check["utc_timestamp"]

ENTRY = {
    "zone": "America/Havana",
    "fromUtc": "2026-11-01T05:00:00Z",
    "untilUtc": "2027-03-14T05:00:00Z",
    "bundledVersion": "2026e",
    "referenceVersion": "2026f",
    "bundledOffsetSeconds": -18000,
    "referenceOffsetSeconds": -14400,
    "expiresWhenBundledAtLeast": "2026f",
    "reason": "Cuba deferred its clock change.",
}
START = timestamp("2026-12-06T00:00:00Z")
END = timestamp("2028-06-06T00:00:00Z")
DIFFERENCE = (START, timestamp(ENTRY["untilUtc"]), -18000, -14400)


class KnownDifferenceTest(unittest.TestCase):
    def known(self, bundled="2026e", reference="2026f", start=START):
        return known_differences([ENTRY], bundled, reference, start, END)

    def test_exact_clipped_range_is_known(self):
        known = self.known()
        self.assertEqual(ENTRY["reason"], known.match(ENTRY["zone"], DIFFERENCE))
        self.assertEqual([], known.stale_items())

    def test_other_zone_dates_and_offsets_are_unexpected(self):
        known = self.known()
        self.assertIsNone(known.match("Other/Zone", DIFFERENCE))
        self.assertIsNone(known.match(ENTRY["zone"], (START, DIFFERENCE[1] + 1, -18000, -14400)))
        self.assertIsNone(known.match(ENTRY["zone"], (START, DIFFERENCE[1], -18000, -10800)))
        self.assertTrue(known.stale_items())

    def test_bundled_upgrade_requires_removal(self):
        known = self.known(bundled="2026f")
        self.assertIsNone(known.match(ENTRY["zone"], DIFFERENCE))
        self.assertIn("resolved, remove it", known.stale_items()[0])

    def test_reference_change_or_expired_dates_require_review(self):
        for known in (self.known(reference="2026g"), self.known(start=DIFFERENCE[1])):
            self.assertIsNone(known.match(ENTRY["zone"], DIFFERENCE))
            self.assertTrue(known.stale_items())


if __name__ == "__main__":
    unittest.main()
