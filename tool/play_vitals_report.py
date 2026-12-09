#!/usr/bin/env python3
"""Read-only Play Vitals report (crashes and ANRs) for Idle Party.

Uses the Play Developer Reporting API with the shared service account (see
google_sa.py). Nothing is written.

  python3 tool/play_vitals_report.py                 # last 28 days
  python3 tool/play_vitals_report.py --days 7 --issues 20
  python3 tool/play_vitals_report.py --fail-above 1.09   # exit 1 over Play's bad-behavior line
  python3 tool/play_vitals_report.py --json

Play only reports a metric once enough users are behind it. With few
installs the API answers 200 with no rows; the report says so instead of
showing 0%.

Play's bad-behavior thresholds (overall): user-perceived crash rate 1.09%,
user-perceived ANR rate 0.47%.
"""

from __future__ import annotations

import argparse
import json
import sys
from datetime import date, timedelta
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from google_sa import ApiClient  # noqa: E402

SCOPE_REPORTING = "https://www.googleapis.com/auth/playdeveloperreporting"
PACKAGE = "com.idleparty.app"
API = f"https://playdeveloperreporting.googleapis.com/v1beta1/apps/{PACKAGE}"

BAD_CRASH = 1.09
BAD_ANR = 0.47

RATE_SETS = {
    "crash": (
        "crashRateMetricSet",
        ["crashRate", "userPerceivedCrashRate", "distinctUsers"],
    ),
    "anr": (
        "anrRateMetricSet",
        ["anrRate", "userPerceivedAnrRate", "distinctUsers"],
    ),
}

SETUP_HINT = (
    "Fix: Play Console -> Users and permissions -> the service account -> app "
    "permission 'View app information and download bulk reports (read-only)'."
)


def ymd(d: date, tz: dict) -> dict:
    return {"year": d.year, "month": d.month, "day": d.day, "timeZone": tz}


class Vitals:
    def __init__(self) -> None:
        self.api = ApiClient([SCOPE_REPORTING])

    def call(self, method: str, url: str, body: dict | None = None) -> dict:
        status, data, _ = self.api.request(method, url, body)
        if status != 200:
            msg = (data.get("error") or {}).get("message", str(data))[:400]
            hint = f"\n{SETUP_HINT}" if status == 403 else ""
            raise SystemExit(f"{url.rsplit('/', 1)[-1]}: HTTP {status} {msg}{hint}")
        return data

    def latest_daily(self, metric_set: str) -> tuple[date, dict]:
        """Last complete day Play has data for, and its time zone."""
        meta = self.call("GET", f"{API}/{metric_set}")
        for f in meta.get("freshnessInfo", {}).get("freshnesses", []):
            if f.get("aggregationPeriod") == "DAILY":
                t = f["latestEndTime"]
                return date(t["year"], t["month"], t["day"]), t["timeZone"]
        return date.today() - timedelta(days=2), {"id": "America/Los_Angeles"}

    def query(self, metric_set: str, metrics: list[str], days: int,
              dimensions: list[str]) -> tuple[list[dict], date, date]:
        end, tz = self.latest_daily(metric_set)
        start = end - timedelta(days=days)
        body = {
            "timelineSpec": {
                "aggregationPeriod": "DAILY",
                "startTime": ymd(start, tz),
                "endTime": ymd(end, tz),
            },
            "metrics": metrics,
            "dimensions": dimensions,
            "pageSize": 10000,
        }
        data = self.call("POST", f"{API}/{metric_set}:query", body)
        out = []
        for r in data.get("rows", []):
            row: dict = {}
            st = r.get("startTime", {})
            if st:
                row["date"] = f"{st['year']:04d}-{st['month']:02d}-{st['day']:02d}"
            for d in r.get("dimensions", []):
                row[d["dimension"]] = (
                    d.get("stringValue") or d.get("int64Value") or d.get("valueLabel", "")
                )
            for m in r.get("metrics", []):
                v = m.get("decimalValue", {}).get("value")
                if v is None:
                    v = m.get("int64Value", 0)
                row[m["metric"]] = float(v)
            out.append(row)
        return out, start, end

    def issues(self, days: int, limit: int) -> list[dict]:
        end, _ = self.latest_daily("errorCountMetricSet")
        start = end - timedelta(days=days)
        q = (
            f"interval.startTime.year={start.year}&interval.startTime.month={start.month}"
            f"&interval.startTime.day={start.day}"
            f"&interval.endTime.year={end.year}&interval.endTime.month={end.month}"
            f"&interval.endTime.day={end.day}"
            f"&pageSize={limit}&orderBy=errorReportCount%20desc"
        )
        data = self.call("GET", f"{API}/errorIssues:search?{q}")
        return data.get("errorIssues", [])


def weighted(rows: list[dict], rate: str) -> float | None:
    users = sum(r.get("distinctUsers", 0) for r in rows)
    if not users:
        return None
    return 100.0 * sum(r.get(rate, 0) * r.get("distinctUsers", 0) for r in rows) / users


def fmt(v: float | None) -> str:
    return "  n/a" if v is None else f"{v:.2f}%"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--days", type=int, default=28, help="window, default 28")
    ap.add_argument("--issues", type=int, default=10, help="top error issues to list")
    ap.add_argument(
        "--fail-above", type=float, metavar="PCT",
        help="exit 1 if the user-perceived crash rate is above PCT",
    )
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args()

    v = Vitals()
    out: dict = {"package": PACKAGE, "days": args.days}
    lines = [f"Play Vitals for {PACKAGE}, last {args.days} days (as {v.api.client_email})"]

    worst = None
    for key, (metric_set, metrics) in RATE_SETS.items():
        rows, start, end = v.query(metric_set, metrics, args.days, ["versionCode"])
        per_version: dict[str, list[dict]] = {}
        for r in rows:
            per_version.setdefault(str(r.get("versionCode", "?")), []).append(r)
        rate, perceived = metrics[0], metrics[1]
        summary = {
            "from": start.isoformat(),
            "to": end.isoformat(),
            rate: weighted(rows, rate),
            perceived: weighted(rows, perceived),
            "by_version": {
                ver: {
                    rate: weighted(rs, rate),
                    perceived: weighted(rs, perceived),
                    "user_days": int(sum(r.get("distinctUsers", 0) for r in rs)),
                }
                for ver, rs in per_version.items()
            },
        }
        out[key] = summary
        bad = BAD_CRASH if key == "crash" else BAD_ANR
        lines.append(f"\n== {key.upper()} ({start} .. {end}) ==")
        if not rows:
            lines.append(
                "  No rows. Play hides vitals until enough users are on the app;"
                "\n  check again as installs grow."
            )
            continue
        lines.append(
            f"  {rate} {fmt(summary[rate])}   {perceived} {fmt(summary[perceived])}"
            f"   (Play bad-behavior line {bad}%)"
        )
        lines.append("  versionCode   rate   perceived   user-days")
        for ver, s in sorted(summary["by_version"].items(), key=lambda kv: kv[0], reverse=True):
            lines.append(
                f"  {ver:<11} {fmt(s[rate]):>6}   {fmt(s[perceived]):>9}   {s['user_days']:>9}"
            )
        if key == "crash":
            worst = summary[perceived]

    issues = v.issues(args.days, args.issues)
    out["issues"] = issues
    lines.append(f"\n== Top error issues ({len(issues)}) ==")
    if not issues:
        lines.append("  None reported in this window.")
    for i in issues:
        lines.append(
            f"  {i.get('type', '?'):<6} {int(i.get('errorReportCount', 0)):>5} reports"
            f" {int(i.get('distinctUsers', 0)):>4} users  v{i.get('lastAppVersion', {}).get('versionCode', '?')}"
            f"  {i.get('cause', '')[:60]}"
            f"\n         {i.get('location', '')[:100]}"
        )

    if args.json:
        print(json.dumps(out, indent=2, ensure_ascii=False))
    else:
        print("\n".join(lines))

    if args.fail_above is not None and worst is not None and worst > args.fail_above:
        print(f"\nUser-perceived crash rate {worst:.2f}% > {args.fail_above}%", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
