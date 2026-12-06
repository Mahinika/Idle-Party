#!/usr/bin/env python3
"""Unit tests for production rollout fraction / halt helpers."""

from __future__ import annotations

import copy
import sys
import unittest
from pathlib import Path

_TOOL = Path(__file__).resolve().parent
if str(_TOOL) not in sys.path:
    sys.path.insert(0, str(_TOOL))

from play_upload import (
    apply_set_fraction_to_release,
    find_adjustable_production_release,
)


class FindAdjustableReleaseTest(unittest.TestCase):
    def test_picks_highest_version_in_progress(self) -> None:
        releases = [
            {"status": "completed", "versionCodes": ["250"]},
            {"status": "inProgress", "versionCodes": ["253"], "userFraction": 0.1},
            {"status": "inProgress", "versionCodes": ["254"], "userFraction": 0.05},
        ]
        found = find_adjustable_production_release(releases)
        self.assertIsNotNone(found)
        assert found is not None
        self.assertEqual(found["versionCodes"], ["254"])

    def test_includes_halted_release(self) -> None:
        releases = [
            {"status": "completed", "versionCodes": ["252"]},
            {"status": "halted", "versionCodes": ["254"]},
        ]
        found = find_adjustable_production_release(releases)
        self.assertIsNotNone(found)
        assert found is not None
        self.assertEqual(found["status"], "halted")

    def test_no_adjustable_release(self) -> None:
        releases = [
            {"status": "completed", "versionCodes": ["252"]},
            {"status": "draft", "versionCodes": ["255"]},
        ]
        self.assertIsNone(find_adjustable_production_release(releases))


class ApplySetFractionTest(unittest.TestCase):
    def test_halt_in_progress(self) -> None:
        rel = {"status": "inProgress", "versionCodes": ["254"], "userFraction": 0.1}
        apply_set_fraction_to_release(rel, halt=True, user_fraction=None)
        self.assertEqual(rel["status"], "halted")
        self.assertNotIn("userFraction", rel)

    def test_resume_halted_with_fraction(self) -> None:
        rel = {"status": "halted", "versionCodes": ["254"]}
        apply_set_fraction_to_release(rel, halt=False, user_fraction=0.25)
        self.assertEqual(rel["status"], "inProgress")
        self.assertEqual(rel["userFraction"], 0.25)

    def test_resume_halted_to_completed(self) -> None:
        rel = {"status": "halted", "versionCodes": ["254"]}
        apply_set_fraction_to_release(rel, halt=False, user_fraction=1.0)
        self.assertEqual(rel["status"], "completed")
        self.assertNotIn("userFraction", rel)

    def test_halt_does_not_mutate_other_releases(self) -> None:
        releases = [
            {"status": "completed", "versionCodes": ["252"]},
            {"status": "inProgress", "versionCodes": ["254"], "userFraction": 0.1},
        ]
        snapshot = copy.deepcopy(releases)
        target = find_adjustable_production_release(releases)
        self.assertIsNotNone(target)
        assert target is not None
        apply_set_fraction_to_release(target, halt=True, user_fraction=None)
        self.assertEqual(releases[0], snapshot[0])


if __name__ == "__main__":
    unittest.main()