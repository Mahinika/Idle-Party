#!/usr/bin/env python3
"""Create Idle Party's monthly Play Games leaderboards through the
Play Games Services Publishing API (gamesconfiguration.googleapis.com).

Dry run is the default. Nothing is created without --apply.

  python3 tool/play_games_leaderboards.py list
  python3 tool/play_games_leaderboards.py create --months 2027-01
  python3 tool/play_games_leaderboards.py create --months 2027-01..2027-12 --apply --write-ids

Each new board copies score format, order and min/max from the live
2026 board of the same type. A board whose name already exists is skipped,
so re-running is safe. --write-ids replaces the matching
XXXX_<yyyy>_<mm>_<TYPE> placeholders in lib/core/play_leaderboard_ids.dart.

What the API cannot do (still in Play Console):
  * Publish. New boards are drafts: testers see them, players do not until
    Play Games Services -> Publishing -> Publish.
  * Icons. The API ignores iconUrl; a board without an icon uses the game's.

Auth: see tool/google_sa.py. The service account needs the Play Console
account permission "Edit Google Play Games services projects" and the
"Google Play Game Services Publishing API" enabled in its Cloud project.
"""

from __future__ import annotations

import argparse
import copy
import json
import re
import sys
from pathlib import Path

_TOOL = Path(__file__).resolve().parent
sys.path.insert(0, str(_TOOL))

from google_sa import SCOPE_ANDROIDPUBLISHER, ApiClient  # noqa: E402

APP_ID = "986358854278"  # android/app/src/main/res/values/games-ids.xml
BASE = "https://gamesconfiguration.googleapis.com/games/v1configuration"
IDS_DART = _TOOL.parent / "lib" / "core" / "play_leaderboard_ids.dart"

# type -> (name prefix, template board id, placeholder suffix)
BOARD_TYPES = {
    "KEY": ("Timed KEY", "CgkIhuXGvNocEAIQAA", "KEY"),
    "GAUNTLET": ("Gauntlet", "CgkIhuXGvNocEAIQAQ", "GAUNTLET"),
    "GR": ("Greater Rift", "CgkIhuXGvNocEAIQAw", "GR"),
}


def parse_months(spec: str) -> list[str]:
    out: list[str] = []
    for part in spec.split(","):
        part = part.strip()
        if ".." in part:
            a, b = part.split("..")
            y, m = map(int, a.split("-"))
            y2, m2 = map(int, b.split("-"))
            while (y, m) <= (y2, m2):
                out.append(f"{y:04d}-{m:02d}")
                m += 1
                if m == 13:
                    y, m = y + 1, 1
        elif re.fullmatch(r"\d{4}-\d{2}", part):
            out.append(part)
        else:
            raise SystemExit(f"Bad month: {part!r} (use yyyy-mm or yyyy-mm..yyyy-mm)")
    return out


def board_name(cfg: dict) -> str:
    detail = cfg.get("draft") or cfg.get("published") or {}
    tr = (detail.get("name") or {}).get("translations") or []
    for t in tr:
        if t.get("locale", "").startswith("en"):
            return t.get("value", "")
    return tr[0].get("value", "") if tr else ""


def list_boards(api: ApiClient) -> list[dict]:
    boards: list[dict] = []
    token = None
    while True:
        url = f"{BASE}/applications/{APP_ID}/leaderboards?maxResults=200"
        if token:
            url += f"&pageToken={token}"
        data, _ = api.ok("GET", url)
        boards += data.get("items", [])
        token = data.get("nextPageToken")
        if not token:
            return boards


def new_board_body(template: dict, name: str) -> dict:
    src = template.get("published") or template.get("draft") or {}
    translations = (src.get("name") or {}).get("translations") or [
        {"locale": "en-US", "value": ""}
    ]
    detail = {
        "name": {
            "translations": [
                {"locale": t["locale"], "value": name} for t in translations
            ]
        },
        "scoreFormat": copy.deepcopy(src.get("scoreFormat")
                                     or {"numberFormatType": "NUMERIC"}),
    }
    body = {"draft": detail, "scoreOrder": template.get("scoreOrder", "LARGER_IS_BETTER")}
    for k in ("scoreMin", "scoreMax"):
        if template.get(k) is not None:
            body[k] = template[k]
    return body


def write_ids(created: dict[str, str]) -> None:
    text = IDS_DART.read_text(encoding="utf-8")
    changed = 0
    for placeholder, board_id in created.items():
        needle = f"'{placeholder}'"
        if needle in text:
            text = text.replace(needle, f"'{board_id}'")
            changed += 1
        else:
            print(f"  ! {placeholder} not found in {IDS_DART.name}; paste {board_id} by hand")
    IDS_DART.write_text(text, encoding="utf-8")
    print(f"Updated {changed} id(s) in {IDS_DART.relative_to(_TOOL.parent)}")


def cmd_list(api: ApiClient, _args) -> None:
    for b in sorted(list_boards(api), key=board_name):
        state = "published" if b.get("published") else "draft only"
        print(f"{b['id']}  {board_name(b):28s}  {b.get('scoreOrder','?'):18s} {state}")


def cmd_create(api: ApiClient, args) -> None:
    months = parse_months(args.months)
    types = [t.strip().upper() for t in args.types.split(",")]
    for t in types:
        if t not in BOARD_TYPES:
            raise SystemExit(f"Unknown type {t}; use {','.join(BOARD_TYPES)}")
    existing = {board_name(b): b for b in list_boards(api)}
    by_id = {b["id"]: b for b in existing.values()}
    created: dict[str, str] = {}
    mode = "APPLY" if args.apply else "DRY RUN"
    print(f"[{mode}] app {APP_ID} as {api.client_email}")
    for month in months:
        yyyy, mm = month.split("-")
        for t in types:
            prefix, template_id, suffix = BOARD_TYPES[t]
            name = f"{prefix} {month}"
            placeholder = f"XXXX_{yyyy}_{mm}_{suffix}"
            if name in existing:
                print(f"  = {name:24s} exists ({existing[name]['id']})")
                created[placeholder] = existing[name]["id"]
                continue
            template = by_id.get(template_id)
            if template is None:
                template, _ = api.ok("GET", f"{BASE}/leaderboards/{template_id}")
            body = new_board_body(template, name)
            if not args.apply:
                print(f"  + {name:24s} would be created: "
                      f"{body['scoreOrder']}, {body['draft']['scoreFormat'].get('numberFormatType')}")
                if args.verbose:
                    print(json.dumps(body, indent=2))
                continue
            data, _ = api.ok("POST", f"{BASE}/applications/{APP_ID}/leaderboards", body)
            created[placeholder] = data["id"]
            print(f"  + {name:24s} created {data['id']}")
    if args.apply and args.write_ids and created:
        write_ids(created)
    if args.apply:
        print("\nNew boards are drafts. Publish in Play Console: "
              "Play Games Services -> Publishing -> Publish.")
    else:
        print("\nDry run only. Add --apply to create.")


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    sub = p.add_subparsers(dest="cmd", required=True)
    sub.add_parser("list", help="list all leaderboards")
    c = sub.add_parser("create", help="create monthly boards (dry run unless --apply)")
    c.add_argument("--months", required=True, help="2027-01 or 2027-01..2027-12 or a,b")
    c.add_argument("--types", default="KEY,GAUNTLET,GR")
    c.add_argument("--apply", action="store_true", help="really create the boards")
    c.add_argument("--write-ids", action="store_true",
                   help="replace XXXX placeholders in play_leaderboard_ids.dart")
    c.add_argument("-v", "--verbose", action="store_true")
    args = p.parse_args()
    api = ApiClient([SCOPE_ANDROIDPUBLISHER])
    {"list": cmd_list, "create": cmd_create}[args.cmd](api, args)


if __name__ == "__main__":
    main()
