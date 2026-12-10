import datetime as dt
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import weekly_event as w  # noqa: E402


class WeeklyEventTest(unittest.TestCase):
    def test_next_friday_is_strictly_after_today(self):
        self.assertEqual(w.next_friday(dt.date(2026, 12, 10)), dt.date(2026, 12, 11))
        self.assertEqual(w.next_friday(dt.date(2026, 12, 11)), dt.date(2026, 12, 18))
        self.assertEqual(w.next_friday(dt.date(2026, 12, 12)), dt.date(2026, 12, 18))

    def test_window_is_friday_to_sunday(self):
        k = w.plan(dt.date(2027, 1, 8))
        self.assertEqual(k["live_event_start_utc"], "2027-01-08T16:00:00Z")
        self.assertEqual(k["live_event_end_utc"], "2027-01-10T22:00:00Z")
        self.assertEqual(k["live_event_id"], "weekend_2027-01-08")
        self.assertEqual(k["live_event_mul"], "2")

    def test_name_rotates_each_week(self):
        a = w.plan(dt.date(2027, 1, 8))["live_event_name"]
        b = w.plan(dt.date(2027, 1, 15))["live_event_name"]
        self.assertNotEqual(a, b)
        self.assertIn(a, w.NAMES)

    def test_rejects_non_friday(self):
        with self.assertRaises(SystemExit):
            w.plan(dt.date(2027, 1, 9))


if __name__ == "__main__":
    unittest.main()
