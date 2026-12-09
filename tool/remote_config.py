#!/usr/bin/env python3
"""Read and change Idle Party's Firebase Remote Config template over REST.

Dry run is the default: `set`/`delete`/`rollback` show the change and ask
Firebase to validate it (validateOnly), but publish nothing without
--publish.

  python3 tool/remote_config.py get [--out template.json]
  python3 tool/remote_config.py versions
  python3 tool/remote_config.py set wisp_daily_cap=8 live_event_mul=1.5
  python3 tool/remote_config.py set live_event_id=winter --type live_event_id=STRING --publish
  python3 tool/remote_config.py delete live_event_id live_event_mul --publish
  python3 tool/remote_config.py push template.json [--publish]
  python3 tool/remote_config.py rollback 3 [--publish]

Values are typed from the existing parameter, else guessed (true/false ->
BOOLEAN, numbers -> NUMBER, else STRING). Known numeric keys are checked
against the ranges the game accepts (lib/core/remote_tune.dart).

Auth: tool/google_sa.py. The service account needs the role
"Firebase Remote Config Admin" on the Firebase project.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

_TOOL = Path(__file__).resolve().parent
sys.path.insert(0, str(_TOOL))

from google_sa import SCOPE_REMOTE_CONFIG, ApiClient  # noqa: E402

PROJECT = "idle-party-4a2e9"  # android/app/google-services.json
BASE = f"https://firebaseremoteconfig.googleapis.com/v1/projects/{PROJECT}"

# Ranges the client accepts; outside them the shipped default stays.
RANGES = {
    "wisp_daily_cap": (1, 12),
    "wisp_first_delay_sec": (15, 3600),
    "wisp_interval_sec": (60, 3600),
    "wisp_visible_sec": (5, 30),
}


def fetch(api: ApiClient, version: int | None = None) -> tuple[dict, str]:
    url = f"{BASE}/remoteConfig"
    if version:
        url += f"?versionNumber={version}"
    data, hdrs = api.ok("GET", url, headers={"Accept-Encoding": "gzip"})
    etag = hdrs.get("ETag") or hdrs.get("etag") or ""
    return data, etag


def find_param(tpl: dict, key: str) -> dict | None:
    if key in tpl.get("parameters", {}):
        return tpl["parameters"]
    for group in tpl.get("parameterGroups", {}).values():
        if key in group.get("parameters", {}):
            return group["parameters"]
    return None


def guess_type(value: str) -> str:
    if value in ("true", "false"):
        return "BOOLEAN"
    if re.fullmatch(r"-?\d+(\.\d+)?", value):
        return "NUMBER"
    if value[:1] in "[{":
        try:
            json.loads(value)
            return "JSON"
        except json.JSONDecodeError:
            pass
    return "STRING"


def default_of(p: dict) -> str | None:
    dv = p.get("defaultValue") or {}
    if dv.get("useInAppDefault"):
        return "(in-app default)"
    return dv.get("value")


def put(api: ApiClient, tpl: dict, etag: str, publish: bool) -> None:
    body = {k: v for k, v in tpl.items() if k != "version"}
    q = "" if publish else "?validateOnly=true"
    data, hdrs = api.ok("PUT", f"{BASE}/remoteConfig{q}", body,
                        {"If-Match": etag, "Accept-Encoding": "gzip"})
    if publish:
        v = (data.get("version") or {}).get("versionNumber", "?")
        print(f"Published. Template version {v}.")
    else:
        print("Firebase says the template is valid. Dry run: nothing published. "
              "Add --publish to publish.")


def cmd_get(api, args) -> None:
    tpl, etag = fetch(api, args.version)
    if args.out:
        Path(args.out).write_text(json.dumps(tpl, indent=2) + "\n", encoding="utf-8")
        print(f"Wrote {args.out} (etag {etag})")
        return
    v = tpl.get("version", {})
    print(f"Version {v.get('versionNumber')} by {v.get('updateUser', {}).get('email', '?')} "
          f"at {v.get('updateTime')}")
    rows = dict(tpl.get("parameters", {}))
    for g in tpl.get("parameterGroups", {}).values():
        rows.update(g.get("parameters", {}))
    for k in sorted(rows):
        p = rows[k]
        cond = ", ".join(sorted(p.get("conditionalValues", {}))) or ""
        print(f"  {k:34s} {p.get('valueType', 'STRING'):8s} {default_of(p)!s:20s} {cond}")
    for c in tpl.get("conditions", []):
        print(f"  condition {c['name']}: {c.get('expression')}")


def cmd_versions(api, _args) -> None:
    data, _ = api.ok("GET", f"{BASE}/remoteConfig:listVersions?pageSize=20")
    for v in data.get("versions", []):
        print(f"  v{v.get('versionNumber'):>4}  {v.get('updateTime')}  "
              f"{v.get('updateUser', {}).get('email', '?'):40s} {v.get('description', '')}")


def cmd_set(api, args) -> None:
    tpl, etag = fetch(api)
    types = dict(t.split("=", 1) for t in args.type or [])
    for pair in args.pairs:
        if "=" not in pair:
            raise SystemExit(f"Use key=value, got {pair!r}")
        key, value = pair.split("=", 1)
        params = find_param(tpl, key)
        old = params.get(key) if params else None
        vtype = types.get(key) or (old or {}).get("valueType") or guess_type(value)
        if key in RANGES and vtype == "NUMBER":
            lo, hi = RANGES[key]
            if not lo <= float(value) <= hi:
                raise SystemExit(f"{key}={value} is outside {lo}-{hi}; the game would ignore it")
        if params is None:
            params = tpl.setdefault("parameters", {})
        entry = dict(old or {})
        entry["defaultValue"] = {"value": value}
        entry["valueType"] = vtype
        if args.description:
            entry["description"] = args.description
        params[key] = entry
        before = default_of(old) if old else "(missing)"
        print(f"  {key}: {before} -> {value} ({vtype})"
              + ("  [conditional values kept]" if entry.get("conditionalValues") else ""))
    put(api, tpl, etag, args.publish)


def cmd_delete(api, args) -> None:
    tpl, etag = fetch(api)
    for key in args.keys:
        params = find_param(tpl, key)
        if params is None:
            print(f"  {key}: not in template, skipped")
            continue
        print(f"  {key}: {default_of(params[key])} -> (removed, game uses shipped default)")
        del params[key]
    put(api, tpl, etag, args.publish)


def cmd_push(api, args) -> None:
    new = json.loads(Path(args.file).read_text(encoding="utf-8"))
    _, etag = fetch(api)
    put(api, new, etag, args.publish)


def cmd_rollback(api, args) -> None:
    if not args.publish:
        tpl, _ = fetch(api, args.version)
        print(f"Would roll back to v{args.version} "
              f"({len(tpl.get('parameters', {}))} top-level parameters). Add --publish.")
        return
    data, _ = api.ok("POST", f"{BASE}/remoteConfig:rollback",
                     {"versionNumber": str(args.version)})
    print(f"Rolled back. New version {(data.get('version') or {}).get('versionNumber')}.")


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    sub = p.add_subparsers(dest="cmd", required=True)
    g = sub.add_parser("get")
    g.add_argument("--out")
    g.add_argument("--version", type=int)
    sub.add_parser("versions")
    s = sub.add_parser("set")
    s.add_argument("pairs", nargs="+", metavar="key=value")
    s.add_argument("--type", action="append", metavar="key=STRING|NUMBER|BOOLEAN|JSON")
    s.add_argument("--description")
    s.add_argument("--publish", action="store_true")
    d = sub.add_parser("delete")
    d.add_argument("keys", nargs="+")
    d.add_argument("--publish", action="store_true")
    u = sub.add_parser("push")
    u.add_argument("file")
    u.add_argument("--publish", action="store_true")
    r = sub.add_parser("rollback")
    r.add_argument("version", type=int)
    r.add_argument("--publish", action="store_true")
    args = p.parse_args()
    api = ApiClient([SCOPE_REMOTE_CONFIG])
    {"get": cmd_get, "versions": cmd_versions, "set": cmd_set, "delete": cmd_delete,
     "push": cmd_push, "rollback": cmd_rollback}[args.cmd](api, args)


if __name__ == "__main__":
    main()
