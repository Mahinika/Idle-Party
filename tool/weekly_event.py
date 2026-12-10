#!/usr/bin/env python3
"""Plan (and optionally publish) the next weekend gold event.

One template for every weekend: Friday 16:00 UTC to Sunday 22:00 UTC, gold x2.
The name rotates by ISO week, so players see a new name each weekend. The
app shows a "Starts in ..." line during the 48 hours before the window and
the live "x2 GOLD / Ends in ..." line inside it, and sends one ping at the
start for players who opted in.

  python3 tool/weekly_event.py                 # plan the next Friday, print only
  python3 tool/weekly_event.py --friday 2027-01-08
  python3 tool/weekly_event.py --publish       # sets the five live_event_* keys

Without --publish the Remote Config call is a dry run (it only validates).
Publish at least a day before the start: phones read the template at most
every 12 hours and apply it on the next launch. Clear the keys afterwards with
`python3 tool/remote_config.py delete live_event_id live_event_mul
live_event_start_utc live_event_end_utc live_event_name --publish`, or just
set the next weekend over them.
"""

from __future__ import annotations

import argparse
import datetime as dt
import subprocess
import sys
from pathlib import Path

NAMES = ["WEEKEND RUSH", "GOLD FEVER", "TREASURE WEEKEND", "DRAGON HOARD"]
MULTIPLIER = "2"
START_HOUR_UTC = 16  # Friday
END_HOUR_UTC = 22  # Sunday
MIN_LEAD = dt.timedelta(hours=24)


def next_friday(today: dt.date) -> dt.date:
    """The next Friday strictly after `today`."""
    return today + dt.timedelta(days=(4 - today.weekday()) % 7 or 7)


def plan(friday: dt.date) -> dict[str, str]:
    if friday.weekday() != 4:
        raise SystemExit(f"{friday} is not a Friday")
    week = friday.isocalendar().week
    name = NAMES[week % len(NAMES)]
    start = dt.datetime.combine(friday, dt.time(START_HOUR_UTC), dt.timezone.utc)
    end = dt.datetime.combine(
        friday + dt.timedelta(days=2), dt.time(END_HOUR_UTC), dt.timezone.utc
    )
    fmt = "%Y-%m-%dT%H:%M:%SZ"
    return {
        "live_event_id": f"weekend_{friday.isoformat()}",
        "live_event_mul": MULTIPLIER,
        "live_event_start_utc": start.strftime(fmt),
        "live_event_end_utc": end.strftime(fmt),
        "live_event_name": name,
    }


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--friday", type=dt.date.fromisoformat, help="YYYY-MM-DD, a Friday")
    ap.add_argument("--publish", action="store_true")
    args = ap.parse_args()
    now = dt.datetime.now(dt.timezone.utc)
    friday = args.friday or next_friday(now.date())
    keys = plan(friday)
    start = dt.datetime.strptime(keys["live_event_start_utc"], "%Y-%m-%dT%H:%M:%SZ").replace(
        tzinfo=dt.timezone.utc
    )
    for k, v in keys.items():
        print(f"{k} = {v}")
    if start - now < MIN_LEAD:
        print("\nWarning: less than 24 h to the start; many phones will miss it.", file=sys.stderr)
    cmd = [sys.executable, str(Path(__file__).with_name("remote_config.py")), "set"]
    cmd += [f"{k}={v}" for k, v in keys.items()]
    cmd += ["--type", "live_event_mul=NUMBER"]
    if args.publish:
        cmd.append("--publish")
    sys.exit(subprocess.call(cmd))


if __name__ == "__main__":
    main()
