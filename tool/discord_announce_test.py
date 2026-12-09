#!/usr/bin/env python3
"""Unit tests for tool/discord_announce.py (no network)."""

from __future__ import annotations

import sys
import unittest
from datetime import datetime, timezone
from pathlib import Path

_TOOL = Path(__file__).resolve().parent
if str(_TOOL) not in sys.path:
    sys.path.insert(0, str(_TOOL))

import discord_announce as da  # noqa: E402

UTC = timezone.utc

RC = {
    "live_event_id": "xmas_2026",
    "live_event_mul": "2",
    "live_event_start_utc": "2026-12-23T23:00:00Z",
    "live_event_end_utc": "2027-01-01T23:00:00Z",
}


def track(*releases: dict) -> dict:
    return {"track": "production", "releases": list(releases)}


class EventTest(unittest.TestCase):
    def test_announces_inside_window(self) -> None:
        got = da.build_event(RC, datetime(2026, 12, 24, 1, tzinfo=UTC))
        assert got is not None
        key, body = got
        self.assertEqual(key, "discord-event-xmas_2026-1798066800")
        embed = body["embeds"][0]
        self.assertEqual(embed["title"], "XMAS 2026 is live: x2 gold!")
        self.assertIn("<t:1798844400:R>", embed["description"])
        self.assertEqual(body["allowed_mentions"], {"parse": []})

    def test_quiet_before_and_after(self) -> None:
        self.assertIsNone(da.build_event(RC, datetime(2026, 12, 23, 22, tzinfo=UTC)))
        self.assertIsNone(da.build_event(RC, datetime(2027, 1, 1, 23, tzinfo=UTC)))

    def test_uses_published_name(self) -> None:
        rc = dict(RC, live_event_name="Winter Gold")
        _, body = da.build_event(rc, datetime(2026, 12, 25, tzinfo=UTC))
        self.assertTrue(body["embeds"][0]["title"].startswith("Winter Gold is live"))

    def test_off_when_game_would_ignore_it(self) -> None:
        now = datetime(2026, 12, 25, tzinfo=UTC)
        for bad in (
            {"live_event_id": ""},
            {"live_event_mul": "1"},
            {"live_event_mul": "6"},
            {"live_event_mul": "abc"},
            {"live_event_end_utc": "2026-12-01T00:00:00Z"},
            {"live_event_start_utc": "soon"},
        ):
            with self.subTest(bad=bad):
                self.assertIsNone(da.build_event(dict(RC, **bad), now))

    def test_mul_label(self) -> None:
        self.assertEqual(da.mul_label(2), "x2")
        self.assertEqual(da.mul_label(1.5), "x1.5")
        self.assertEqual(da.mul_label(1.25), "x1.2")

    def test_rc_values_reads_groups(self) -> None:
        tpl = {
            "parameters": {"live_event_id": {"defaultValue": {"value": "a"}}},
            "parameterGroups": {
                "Events": {
                    "parameters": {"live_event_mul": {"defaultValue": {"value": "2"}}}
                }
            },
        }
        self.assertEqual(da.rc_values(tpl), {"live_event_id": "a", "live_event_mul": "2"})


class ReleaseTest(unittest.TestCase):
    REL = {
        "name": "1.17.0",
        "versionCodes": ["255"],
        "status": "inProgress",
        "releaseNotes": [
            {"language": "sv-SE", "text": "Svenska"},
            {"language": "en-US", "text": "First line.\n\nSecond line."},
        ],
    }

    def test_builds_post_with_en_notes(self) -> None:
        key, body = da.build_release(track(self.REL), 255)
        self.assertEqual(key, "discord-release-255")
        embed = body["embeds"][0]
        self.assertEqual(embed["title"], "Idle Party 1.17.0 update")
        self.assertIn("• First line.\n• Second line.", embed["description"])
        self.assertIn("Rolling out", embed["description"])
        self.assertEqual(embed["url"], da.PLAY_URL)

    def test_skips_builds_from_before_the_bot(self) -> None:
        old = dict(self.REL, versionCodes=["254"], status="completed")
        self.assertIsNone(da.build_release(track(old), 255))

    def test_picks_newest_live_release(self) -> None:
        done = dict(self.REL, name="1.16.0", versionCodes=["254"], status="completed")
        halted = dict(self.REL, name="1.18.0", versionCodes=["256"], status="halted")
        key, body = da.build_release(track(done, self.REL, halted), 0)
        self.assertEqual(key, "discord-release-255")

    def test_version_from_long_name(self) -> None:
        rel = dict(self.REL, name="255 (1.17.0)", status="completed")
        _, body = da.build_release(track(rel), 0)
        self.assertEqual(body["embeds"][0]["title"], "Idle Party 1.17.0 update")
        self.assertIn("Out now on Google Play.", body["embeds"][0]["description"])

    def test_no_live_release(self) -> None:
        self.assertIsNone(da.build_release(track(), 0))
        draft = dict(self.REL, status="draft")
        self.assertIsNone(da.build_release(track(draft), 0))

    def test_long_notes_are_cut(self) -> None:
        rel = dict(self.REL, releaseNotes=[{"language": "en-US", "text": "x" * 5000}])
        _, body = da.build_release(track(rel), 0)
        self.assertLessEqual(len(body["embeds"][0]["description"]), da.DESCRIPTION_LIMIT)


class RanksTest(unittest.TestCase):
    def test_mid_month(self) -> None:
        key, body = da.build_ranks(datetime(2026, 12, 14, 16, tzinfo=UTC))
        self.assertEqual(key, "discord-ranks-2026-w51")
        embed = body["embeds"][0]
        self.assertEqual(embed["title"], "Weekly ranks: December season")
        # Season ends at 2027-01-01 00:00 UTC.
        self.assertIn("<t:1798761600:R>", embed["description"])

    def test_final_week(self) -> None:
        _, body = da.build_ranks(datetime(2026, 12, 28, 16, tzinfo=UTC))
        self.assertEqual(body["embeds"][0]["title"], "Final week of the December season!")

    def test_first_week(self) -> None:
        _, body = da.build_ranks(datetime(2027, 1, 4, 16, tzinfo=UTC))
        self.assertEqual(body["embeds"][0]["title"], "The January season has started")


class WebhookTest(unittest.TestCase):
    def test_accepts_discord_urls_only(self) -> None:
        self.assertTrue(da.WEBHOOK_RE.match("https://discord.com/api/webhooks/123/abc-DEF_9"))
        self.assertFalse(da.WEBHOOK_RE.match("https://example.com/api/webhooks/123/abc"))
        self.assertFalse(da.WEBHOOK_RE.match("http://discord.com/api/webhooks/123/abc"))


if __name__ == "__main__":
    unittest.main()
