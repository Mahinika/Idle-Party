#!/usr/bin/env python3
"""Read-only Firebase Analytics (GA4) report for Idle Party.

Uses the GA4 Data API with the shared service account (see google_sa.py).
Nothing is written to Analytics.

  python3 tool/analytics_report.py                    # last 28 days, Play app
  python3 tool/analytics_report.py --days 7 --stream test
  python3 tool/analytics_report.py --section ads,stability
  python3 tool/analytics_report.py --event rewarded_load_fail --by customEvent:reason
  python3 tool/analytics_report.py --json > out.json

Sections: overview, funnel, retention, ads, store, stability, versions.

Setup (done 2026-12-09): "Google Analytics Data API" enabled in the service
account's Cloud project, and the account has the Viewer role on GA4
property 553483182 (Firebase project idle-party-4a2e9).

Event params are only queryable as dimensions after they are registered as
custom dimensions in GA4 (Admin -> Custom definitions). Registered today:
reason, cohort, step_id. Not registered: placement, build_mode, so the ads
section can't split by placement yet.
"""

from __future__ import annotations

import argparse
import json
import sys
from datetime import date, timedelta
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from google_sa import ApiClient  # noqa: E402

SCOPE_ANALYTICS_READONLY = "https://www.googleapis.com/auth/analytics.readonly"
PROPERTY = "553483182"
API = f"https://analyticsdata.googleapis.com/v1beta/properties/{PROPERTY}"

# Firebase Android data streams on the property.
STREAMS = {
    "prod": "15753272644",  # com.idleparty.app (Play)
    "test": "16247657041",  # com.idleparty.app.test (sideload)
    "capture": "16450234249",  # screenshot build
}

FUNNEL = [
    "first_open",
    "new_game_confirmed",
    "app_ready",
    "first_enter",
    "first_reward",
    "first_boss",
    "first_upgrade",
    "d1_return",
    "d7_return",
    "d14_return",
    "d30_return",
]

AD_EVENTS = [
    "rewarded_offer",
    "rewarded_tap",
    "rewarded_complete",
    "rewarded_skip",
    "rewarded_load_fail",
    "ad_impression",
    "ad_reward",
    "ad_daily_cap_hit",
    "welcome_back",
    "welcome_back_ad_offer",
    "welcome_back_ad_tap",
    "welcome_back_ad",
    "welcome_back_ad_skip",
    "scroll_well_free",
    "scroll_well_ad",
]

STORE_EVENTS = [
    "store_view",
    "store_product_view",
    "ad_free_nudge_view",
    "ad_free_nudge_tap",
    "store_purchase_start",
    "store_purchase",
    "store_purchase_cancel",
    "store_purchase_fail",
    "in_app_purchase",
]

SECTIONS = ["overview", "funnel", "retention", "ads", "store", "stability", "versions"]

SETUP_HINT = (
    "Fix: enable 'Google Analytics Data API' in the service account's Cloud "
    "project, and give the account the Viewer role in GA4 -> Admin -> "
    f"Property access management (property {PROPERTY})."
)


class Ga4:
    def __init__(self, days: int, stream: str) -> None:
        self.api = ApiClient([SCOPE_ANALYTICS_READONLY])
        self.days = days
        self.stream = stream
        self._custom: set[str] | None = None

    def date_range(self) -> dict:
        return {"startDate": f"{self.days}daysAgo", "endDate": "today"}

    def stream_filter(self) -> dict | None:
        if self.stream == "all":
            return None
        return {
            "filter": {
                "fieldName": "streamId",
                "stringFilter": {"value": STREAMS[self.stream]},
            }
        }

    def run(self, body: dict, method: str = "runReport") -> dict:
        status, data, _ = self.api.request("POST", f"{API}:{method}", body)
        if status != 200:
            msg = (data.get("error") or {}).get("message", str(data))[:400]
            hint = f"\n{SETUP_HINT}" if status == 403 else ""
            raise SystemExit(f"GA4 {method}: HTTP {status} {msg}{hint}")
        return data

    def report(
        self,
        dimensions: list[str],
        metrics: list[str],
        *,
        events: list[str] | None = None,
        order_by: str | None = None,
        desc: bool = True,
        limit: int = 1000,
    ) -> list[dict]:
        filters = []
        sf = self.stream_filter()
        if sf:
            filters.append(sf)
        if events:
            filters.append(
                {
                    "filter": {
                        "fieldName": "eventName",
                        "inListFilter": {"values": events},
                    }
                }
            )
        body: dict = {
            "dateRanges": [self.date_range()],
            "dimensions": [{"name": d} for d in dimensions],
            "metrics": [{"name": m} for m in metrics],
            "limit": limit,
        }
        if filters:
            body["dimensionFilter"] = (
                filters[0] if len(filters) == 1 else {"andGroup": {"expressions": filters}}
            )
        if order_by:
            key = "metric" if order_by in metrics else "dimension"
            name_key = "metricName" if key == "metric" else "dimensionName"
            body["orderBys"] = [{key: {name_key: order_by}, "desc": desc}]
        return rows(self.run(body))

    def custom_dimensions(self) -> set[str]:
        if self._custom is None:
            status, data, _ = self.api.request("GET", f"{API}/metadata")
            dims = data.get("dimensions", []) if status == 200 else []
            self._custom = {
                d["apiName"] for d in dims if d["apiName"].startswith("custom")
            }
        return self._custom


def rows(data: dict) -> list[dict]:
    dims = [h["name"] for h in data.get("dimensionHeaders", [])]
    mets = [h["name"] for h in data.get("metricHeaders", [])]
    out = []
    for r in data.get("rows", []):
        row: dict = {}
        for name, v in zip(dims, r.get("dimensionValues", [])):
            row[name] = v.get("value", "")
        for name, v in zip(mets, r.get("metricValues", [])):
            raw = v.get("value", "0")
            try:
                row[name] = int(raw)
            except ValueError:
                row[name] = float(raw)
        out.append(row)
    return out


def pct(n: float, d: float) -> str:
    return f"{100.0 * n / d:5.1f}%" if d else "    -"


def table(title: str, header: list[str], body: list[list]) -> str:
    cells = [header] + [[str(c) for c in r] for r in body]
    widths = [max(len(r[i]) for r in cells) for i in range(len(header))]
    lines = [f"\n== {title} =="]
    for i, r in enumerate(cells):
        lines.append(
            "  ".join(
                c.ljust(widths[j]) if j == 0 else c.rjust(widths[j])
                for j, c in enumerate(r)
            )
        )
        if i == 0:
            lines.append("  ".join("-" * w for w in widths))
    if not body:
        lines.append("(no data)")
    return "\n".join(lines)


def by_event(ga: Ga4, events: list[str]) -> dict[str, dict]:
    got = ga.report(["eventName"], ["eventCount", "totalUsers"], events=events)
    return {r["eventName"]: r for r in got}


# ---------------------------------------------------------------- sections


def sec_overview(ga: Ga4) -> tuple[dict, str]:
    days = ga.report(
        ["date"],
        ["activeUsers", "newUsers", "sessions", "userEngagementDuration"],
        order_by="date",
        desc=False,
    )
    total = ga.report(
        [], ["activeUsers", "newUsers", "sessions", "userEngagementDuration"]
    )
    t = total[0] if total else {}
    body = [
        [
            r["date"],
            r["activeUsers"],
            r["newUsers"],
            r["sessions"],
            f"{r['userEngagementDuration'] / max(r['activeUsers'], 1) / 60:.1f}",
        ]
        for r in days
    ]
    if t:
        body.append(
            [
                "TOTAL",
                t["activeUsers"],
                t["newUsers"],
                t["sessions"],
                f"{t['userEngagementDuration'] / max(t['activeUsers'], 1) / 60:.1f}",
            ]
        )
    text = table(
        "Overview (per day)",
        ["date", "active", "new", "sessions", "eng min/user"],
        body,
    )
    return {"daily": days, "total": t}, text


def sec_funnel(ga: Ga4) -> tuple[dict, str]:
    ev = by_event(ga, FUNNEL)
    base = ev.get("first_open", {}).get("totalUsers", 0)
    body = []
    prev = None
    for name in FUNNEL:
        users = ev.get(name, {}).get("totalUsers", 0)
        step = pct(users, prev) if prev is not None else ""
        body.append([name, users, pct(users, base), step])
        prev = users
    text = table(
        "Install funnel (users who logged each event)",
        ["event", "users", "of first_open", "of previous"],
        body,
    )
    text += (
        "\n  d*_return fire once when a player opens on/after that UTC day, so"
        "\n  they lag: a 28-day window can't show d30 for most installs."
    )
    return {"events": ev}, text


def sec_retention(ga: Ga4) -> tuple[dict, str]:
    """Weekly install cohorts, share of the cohort active on day N."""
    today = date.today()
    cohorts = []
    weeks = max(1, min(ga.days // 7, 8))
    for w in range(weeks, 0, -1):
        start = today - timedelta(days=7 * w + 1)
        end = start + timedelta(days=6)
        cohorts.append(
            {
                "name": f"{start.isoformat()}",
                "dimension": "firstSessionDate",
                "dateRange": {
                    "startDate": start.isoformat(),
                    "endDate": end.isoformat(),
                },
            }
        )
    body: dict = {
        "dimensions": [{"name": "cohort"}, {"name": "cohortNthDay"}],
        "metrics": [{"name": "cohortActiveUsers"}, {"name": "cohortTotalUsers"}],
        "cohortSpec": {
            "cohorts": cohorts,
            "cohortsRange": {"granularity": "DAILY", "endOffset": 30},
        },
        "limit": 10000,
    }
    sf = ga.stream_filter()
    if sf:
        body["dimensionFilter"] = sf
    got = rows(ga.run(body))
    grid: dict[str, dict[int, tuple[int, int]]] = {}
    for r in got:
        grid.setdefault(r["cohort"], {})[int(r["cohortNthDay"])] = (
            r["cohortActiveUsers"],
            r["cohortTotalUsers"],
        )
    marks = [1, 3, 7, 14, 30]
    out_rows = []
    for c in cohorts:
        g = grid.get(c["name"], {})
        size = max((v[1] for v in g.values()), default=0)
        line = [f"week of {c['name']}", size]
        for d in marks:
            first_day = date.fromisoformat(c["dateRange"]["endDate"])
            if first_day + timedelta(days=d) > today:
                line.append("  .")  # not reached yet for the whole cohort
            else:
                line.append(pct(g.get(d, (0, 0))[0], size))
        out_rows.append(line)
    text = table(
        "Retention by install week (active on day N)",
        ["cohort", "installs"] + [f"D{d}" for d in marks],
        out_rows,
    )
    text += "\n  '.' = the youngest install in that week hasn't reached day N yet."
    return {"cohorts": grid}, text


def sec_ads(ga: Ga4) -> tuple[dict, str]:
    ev = by_event(ga, AD_EVENTS)
    body = [
        [name, ev.get(name, {}).get("eventCount", 0), ev.get(name, {}).get("totalUsers", 0)]
        for name in AD_EVENTS
    ]
    offer = ev.get("rewarded_offer", {}).get("eventCount", 0)
    tap = ev.get("rewarded_tap", {}).get("eventCount", 0)
    done = ev.get("rewarded_complete", {}).get("eventCount", 0)
    fail = ev.get("rewarded_load_fail", {}).get("eventCount", 0)
    text = table("Rewarded ads and Welcome Back", ["event", "count", "users"], body)
    text += (
        f"\n  tap/offer {pct(tap, offer).strip()}, complete/tap {pct(done, tap).strip()},"
        f" load_fail/offer {pct(fail, offer).strip()}"
    )
    wb = ev.get("welcome_back", {}).get("eventCount", 0)
    wb_ad = ev.get("welcome_back_ad", {}).get("eventCount", 0)
    text += f"\n  Welcome Back cards {wb}, watched to the end {wb_ad} ({pct(wb_ad, wb).strip()})"
    data: dict = {"events": ev}

    custom = ga.custom_dimensions()
    if "customEvent:reason" in custom:
        fails = ga.report(
            ["customEvent:reason"],
            ["eventCount", "totalUsers"],
            events=["rewarded_load_fail"],
            order_by="eventCount",
        )
        data["load_fail_by_reason"] = fails
        text += table(
            "rewarded_load_fail by reason",
            ["reason", "count", "users"],
            [[r["customEvent:reason"], r["eventCount"], r["totalUsers"]] for r in fails],
        )
    if "customEvent:placement" in custom:
        pl = ga.report(
            ["customEvent:placement", "eventName"],
            ["eventCount"],
            events=["rewarded_offer", "rewarded_tap", "rewarded_complete",
                    "rewarded_skip", "rewarded_load_fail"],
        )
        grid: dict[str, dict[str, int]] = {}
        for r in pl:
            grid.setdefault(r["customEvent:placement"], {})[r["eventName"]] = r["eventCount"]
        data["by_placement"] = grid
        cols = ["rewarded_offer", "rewarded_tap", "rewarded_complete",
                "rewarded_skip", "rewarded_load_fail"]
        text += table(
            "Rewarded by placement",
            ["placement", "offer", "tap", "complete", "skip", "load_fail"],
            [[p] + [g.get(c, 0) for c in cols] for p, g in sorted(grid.items())],
        )
    else:
        text += (
            "\n  (Per-placement split needs 'placement' registered as an event-scoped"
            "\n   custom dimension in GA4. Data starts from the day it is registered.)"
        )
    return data, text


def sec_store(ga: Ga4) -> tuple[dict, str]:
    ev = by_event(ga, STORE_EVENTS)
    body = [
        [name, ev.get(name, {}).get("eventCount", 0), ev.get(name, {}).get("totalUsers", 0)]
        for name in STORE_EVENTS
    ]
    rev = ga.report([], ["purchaseRevenue", "totalPurchasers"])
    r = rev[0] if rev else {"purchaseRevenue": 0, "totalPurchasers": 0}
    text = table("SHOP", ["event", "count", "users"], body)
    text += f"\n  revenue {r['purchaseRevenue']:.2f} (property currency), purchasers {r['totalPurchasers']}"
    return {"events": ev, "revenue": r}, text


def sec_stability(ga: Ga4) -> tuple[dict, str]:
    got = ga.report(
        ["appVersion"],
        ["activeUsers", "crashAffectedUsers", "crashFreeUsersRate"],
        order_by="activeUsers",
    )
    exc = {
        r["appVersion"]: r
        for r in ga.report(
            ["appVersion"], ["eventCount", "totalUsers"], events=["app_exception"]
        )
    }
    body = []
    for r in got:
        e = exc.get(r["appVersion"], {})
        body.append(
            [
                r["appVersion"],
                r["activeUsers"],
                r["crashAffectedUsers"],
                f"{100 * r['crashFreeUsersRate']:.1f}%",
                e.get("eventCount", 0),
                e.get("totalUsers", 0),
            ]
        )
    text = table(
        "Stability by app version (Analytics side)",
        ["version", "active", "crash users", "crash-free", "app_exception", "exc users"],
        body,
    )
    text += (
        "\n  app_exception is logged by Crashlytics for fatal and non-fatal errors."
        "\n  Play's own crash/ANR rates: tool/play_vitals_report.py."
    )
    return {"by_version": got, "app_exception": exc}, text


def sec_versions(ga: Ga4) -> tuple[dict, str]:
    """Per app version: how much each user plays and watches ads."""
    users = {
        r["appVersion"]: r
        for r in ga.report(
            ["appVersion"],
            ["activeUsers", "sessions", "userEngagementDuration"],
        )
    }
    ev = ga.report(
        ["appVersion", "eventName"],
        ["eventCount"],
        events=["rewarded_complete", "enter_dungeon", "ascend", "store_purchase"],
    )
    per: dict[str, dict[str, int]] = {}
    for r in ev:
        per.setdefault(r["appVersion"], {})[r["eventName"]] = r["eventCount"]
    body = []
    for v, u in sorted(users.items(), key=lambda kv: -kv[1]["activeUsers"]):
        n = max(u["activeUsers"], 1)
        e = per.get(v, {})
        body.append(
            [
                v,
                u["activeUsers"],
                f"{u['sessions'] / n:.1f}",
                f"{u['userEngagementDuration'] / n / 60:.1f}",
                f"{e.get('enter_dungeon', 0) / n:.1f}",
                f"{e.get('rewarded_complete', 0) / n:.2f}",
                f"{e.get('ascend', 0) / n:.2f}",
                e.get("store_purchase", 0),
            ]
        )
    text = table(
        "Per app version (per active user)",
        ["version", "active", "sessions", "eng min", "dungeons", "ads done", "ascends", "purchases"],
        body,
    )
    return {"users": users, "events": per}, text


SECTION_FUNCS = {
    "overview": sec_overview,
    "funnel": sec_funnel,
    "retention": sec_retention,
    "ads": sec_ads,
    "store": sec_store,
    "stability": sec_stability,
    "versions": sec_versions,
}


def adhoc(ga: Ga4, event: str, by: list[str]) -> tuple[dict, str]:
    dims = by or ["date"]
    got = ga.report(
        dims, ["eventCount", "totalUsers"], events=[event],
        order_by="date" if dims == ["date"] else "eventCount",
        desc=dims != ["date"],
    )
    text = table(
        f"{event} by {', '.join(dims)}",
        dims + ["count", "users"],
        [[r[d] for d in dims] + [r["eventCount"], r["totalUsers"]] for r in got],
    )
    return {"rows": got}, text


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--days", type=int, default=28, help="window, default 28")
    ap.add_argument(
        "--stream", choices=[*STREAMS, "all"], default="prod",
        help="Firebase app stream (default prod = com.idleparty.app)",
    )
    ap.add_argument(
        "--section", default=",".join(SECTIONS),
        help=f"comma list of: {', '.join(SECTIONS)}",
    )
    ap.add_argument("--event", help="ad-hoc: one event name")
    ap.add_argument(
        "--by", default="",
        help="ad-hoc: comma list of dimensions, e.g. appVersion or customEvent:reason",
    )
    ap.add_argument("--json", action="store_true", help="print JSON instead of tables")
    args = ap.parse_args()

    ga = Ga4(args.days, args.stream)
    out: dict = {"property": PROPERTY, "stream": args.stream, "days": args.days}
    texts = [
        f"Idle Party Analytics, property {PROPERTY}, stream {args.stream},"
        f" last {args.days} days (as {ga.api.client_email})"
    ]
    if args.event:
        by = [d for d in args.by.split(",") if d]
        data, text = adhoc(ga, args.event, by)
        out["event"] = {args.event: data}
        texts.append(text)
    else:
        for name in [s.strip() for s in args.section.split(",") if s.strip()]:
            if name not in SECTION_FUNCS:
                raise SystemExit(f"Unknown section {name!r}; use {', '.join(SECTIONS)}")
            data, text = SECTION_FUNCS[name](ga)
            out[name] = data
            texts.append(text)
    if args.json:
        print(json.dumps(out, indent=2, ensure_ascii=False))
    else:
        print("\n".join(texts))
    return 0


if __name__ == "__main__":
    sys.exit(main())
