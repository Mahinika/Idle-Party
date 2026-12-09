#!/usr/bin/env python3
"""Post Idle Party news to Discord through channel webhooks.

Three kinds of post, each built from data the game already publishes:

  release  New production build on Google Play. Version and patch notes come
           from the Play production track (the same text players see in the
           store). Read only: the edit used to read the track is deleted.
  event    A Remote Config live event (live_event_*) that is running now.
           Uses the same rules as lib/core/remote_tune.dart, so the bot only
           announces an event the game would actually run.
  ranks    Weekly reminder of the monthly leaderboard season (UTC calendar
           month, like lib/core/game_logic_meta_season.dart).

Usage:

  python3 tool/discord_announce.py release --out payload.json
  python3 tool/discord_announce.py event --out payload.json --github-output
  python3 tool/discord_announce.py ranks --now 2026-12-28T16:00:00Z
  python3 tool/discord_announce.py send payload.json --webhook-env DISCORD_WEBHOOK_PATCH_NOTES
  python3 tool/discord_announce.py sample            # all three, offline

A build command prints the Discord payload (JSON) and, with --github-output,
writes `key=<dedupe key>` to $GITHUB_OUTPUT. The key is empty when nothing is
due. .github/workflows/discord-announce.yml uses the key as an Actions cache
key so each release / event / week is posted once.

`send` is the only command that talks to Discord. It never pings anyone
(allowed_mentions is empty).

Auth for release/event: the Play service account, from
PLAY_SERVICE_ACCOUNT_JSON_B64, PLAY_SERVICE_ACCOUNT_JSON or
PLAY_SERVICE_ACCOUNT_FILE. Never print the key.
"""

from __future__ import annotations

import argparse
import base64
import calendar
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timedelta, timezone
from pathlib import Path

PKG = "com.idleparty.app"
RC_PROJECT = "idle-party-4a2e9"
PLAY_URL = f"https://play.google.com/store/apps/details?id={PKG}"
SCOPE_ANDROIDPUBLISHER = "https://www.googleapis.com/auth/androidpublisher"
SCOPE_REMOTE_CONFIG = "https://www.googleapis.com/auth/firebase.remoteconfig"

BOT_NAME = "Idle Party"
COLOR_RELEASE = 0x4CAF50
COLOR_EVENT = 0xF2B84B
COLOR_RANKS = 0x7E57C2

# Builds at or below this versionCode were live before the bot existed.
# Override with --min-version-code or DISCORD_MIN_VERSION_CODE.
DEFAULT_MIN_VERSION_CODE = 255

# Same bounds as RemoteTune.apply (lib/core/remote_tune.dart).
EVENT_MUL_MAX = 5.0

BOARDS = ("Timed KEY", "Gauntlet", "Greater Rift")

DESCRIPTION_LIMIT = 4096
TITLE_LIMIT = 256


# --------------------------------------------------------------------------
# Pure helpers (unit tested in tool/discord_announce_test.py)
# --------------------------------------------------------------------------


def parse_utc(raw: str) -> datetime | None:
    raw = (raw or "").strip()
    if not raw:
        return None
    try:
        dt = datetime.fromisoformat(raw.replace("Z", "+00:00"))
    except ValueError:
        return None
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


def discord_time(dt: datetime, style: str) -> str:
    """Discord shows <t:unix:style> in each reader's own time zone."""
    return f"<t:{int(dt.timestamp())}:{style}>"


def mul_label(mul: float) -> str:
    """`x2`, `x1.5`. Same as LiveEvent.mulLabel."""
    tenths = round(mul * 10)
    if tenths % 10 == 0:
        return f"x{tenths // 10}"
    return f"x{tenths / 10:.1f}"


def event_display_name(event_id: str, name: str) -> str:
    """Same as LiveEvent.displayName: name, else `winter_gold` -> WINTER GOLD."""
    if name.strip():
        return name.strip()
    words = [w for w in re.split(r"[_\-\s]+", event_id) if w]
    return " ".join(words).upper()


def rc_values(template: dict) -> dict[str, str]:
    """Default values of every parameter, grouped or not."""
    out: dict[str, str] = {}
    groups = [template.get("parameters") or {}]
    groups += [
        (g or {}).get("parameters") or {}
        for g in (template.get("parameterGroups") or {}).values()
    ]
    for params in groups:
        for key, p in params.items():
            value = ((p or {}).get("defaultValue") or {}).get("value")
            if value is not None:
                out[key] = str(value)
    return out


def live_event_from_rc(values: dict[str, str]) -> dict | None:
    """The published window, or None when the game would treat it as off."""
    event_id = values.get("live_event_id", "").strip()
    try:
        mul = float(values.get("live_event_mul", "1") or "1")
    except ValueError:
        mul = 1.0
    if mul < 1 or mul > EVENT_MUL_MAX:
        mul = 1.0
    if not event_id or mul <= 1:
        return None
    start = parse_utc(values.get("live_event_start_utc", ""))
    end = parse_utc(values.get("live_event_end_utc", ""))
    if start is None or end is None or end <= start:
        return None
    return {
        "id": event_id,
        "name": event_display_name(event_id, values.get("live_event_name", "")),
        "mul": mul,
        "start": start,
        "end": end,
    }


def build_event(values: dict[str, str], now: datetime) -> tuple[str, dict] | None:
    ev = live_event_from_rc(values)
    if ev is None or not (ev["start"] <= now < ev["end"]):
        return None
    key = f"discord-event-{ev['id']}-{int(ev['start'].timestamp())}"
    label = mul_label(ev["mul"])
    embed = {
        "title": f"{ev['name']} is live: {label} gold!"[:TITLE_LIMIT],
        "description": (
            f"Every bit of gold your party earns is **{label}** right now.\n\n"
            f"Ends {discord_time(ev['end'], 'F')} ({discord_time(ev['end'], 'R')}).\n"
            "Open the game and make the most of it."
        ),
        "color": COLOR_EVENT,
        "url": PLAY_URL,
    }
    return key, payload([embed])


def notes_text(release: dict, language: str = "en-US") -> str:
    notes = release.get("releaseNotes") or []
    for n in notes:
        if n.get("language") == language:
            return n.get("text", "")
    for n in notes:
        if (n.get("language") or "").startswith("en"):
            return n.get("text", "")
    return ""


def notes_to_bullets(text: str) -> str:
    """Play notes are paragraphs or lines. Show each as a bullet."""
    parts = [p.strip() for p in re.split(r"\n\s*\n|\n", text) if p.strip()]
    lines = []
    for p in parts:
        p = re.sub(r"^[-*•]\s*", "", p)
        lines.append(f"• {p}")
    return "\n".join(lines)


def release_version_code(release: dict) -> int:
    codes = [int(c) for c in release.get("versionCodes") or [] if str(c).isdigit()]
    return max(codes) if codes else 0


def latest_live_release(track: dict) -> dict | None:
    """Newest production release that players can get (rolling out or done)."""
    live = [
        r
        for r in track.get("releases") or []
        if r.get("status") in ("completed", "inProgress")
    ]
    if not live:
        return None
    return max(live, key=release_version_code)


def build_release(track: dict, min_version_code: int) -> tuple[str, dict] | None:
    rel = latest_live_release(track)
    if rel is None:
        return None
    code = release_version_code(rel)
    if code < min_version_code:
        return None
    name = (rel.get("name") or "").strip() or str(code)
    # Play release names look like "1.16.0" or "254 (1.16.0)".
    m = re.search(r"\d+\.\d+\.\d+", name)
    version = m.group(0) if m else name
    bullets = notes_to_bullets(notes_text(rel))
    body = bullets or "Bug fixes and polish."
    if rel.get("status") == "inProgress":
        tail = "Rolling out on Google Play now. It can take a day or two to reach every phone."
    else:
        tail = "Out now on Google Play."
    description = f"{body}\n\n{tail}"
    if len(description) > DESCRIPTION_LIMIT:
        description = description[: DESCRIPTION_LIMIT - 1] + "…"
    embed = {
        "title": f"Idle Party {version} update"[:TITLE_LIMIT],
        "description": description,
        "color": COLOR_RELEASE,
        "url": PLAY_URL,
    }
    return f"discord-release-{code}", payload([embed])


def season_bounds(now: datetime) -> tuple[datetime, datetime]:
    start = datetime(now.year, now.month, 1, tzinfo=timezone.utc)
    days = calendar.monthrange(now.year, now.month)[1]
    return start, start + timedelta(days=days)


def build_ranks(now: datetime) -> tuple[str, dict]:
    start, end = season_bounds(now)
    month = now.strftime("%B")
    left = end - now
    iso_year, iso_week, _ = now.isocalendar()
    key = f"discord-ranks-{iso_year}-w{iso_week:02d}"
    boards = ", ".join(f"**{b}**" for b in BOARDS[:-1]) + f" and **{BOARDS[-1]}**"
    if left <= timedelta(days=7):
        title = f"Final week of the {month} season!"
        lead = "Last chance to push your best runs before the boards lock."
    elif now - start < timedelta(days=7):
        title = f"The {month} season has started"
        lead = "Fresh boards, everyone starts from zero."
    else:
        title = f"Weekly ranks: {month} season"
        lead = "The monthly boards are still open."
    description = (
        f"{lead}\n\n"
        f"Boards this month: {boards}.\n"
        f"Season ends {discord_time(end, 'F')} ({discord_time(end, 'R')}). "
        "New boards open right after.\n\n"
        "Open **RANKS** in the game to see where you stand, "
        "and share your best run here!"
    )
    embed = {
        "title": title[:TITLE_LIMIT],
        "description": description,
        "color": COLOR_RANKS,
    }
    return key, payload([embed])


def payload(embeds: list[dict]) -> dict:
    return {
        "username": BOT_NAME,
        "embeds": embeds,
        "allowed_mentions": {"parse": []},
    }


# --------------------------------------------------------------------------
# Google APIs (service account)
# --------------------------------------------------------------------------


def load_service_account() -> dict:
    b64 = os.environ.get("PLAY_SERVICE_ACCOUNT_JSON_B64", "").strip()
    if b64:
        return json.loads(base64.b64decode(b64).decode("utf-8-sig"))
    raw = os.environ.get("PLAY_SERVICE_ACCOUNT_JSON", "").strip()
    if raw:
        return json.loads(raw)
    path = os.environ.get("PLAY_SERVICE_ACCOUNT_FILE", "").strip()
    if path:
        return json.loads(Path(path).read_text(encoding="utf-8"))
    default = Path.home() / ".config" / "idle-party" / "play-console.json"
    if default.is_file():
        return json.loads(default.read_text(encoding="utf-8"))
    raise SystemExit(
        "No service-account key: set PLAY_SERVICE_ACCOUNT_JSON_B64, "
        "PLAY_SERVICE_ACCOUNT_JSON or PLAY_SERVICE_ACCOUNT_FILE."
    )


def access_token(scope: str) -> str:
    try:
        import jwt  # type: ignore
    except ImportError as e:
        raise SystemExit("pip install 'PyJWT[crypto]'") from e
    sa = load_service_account()
    now = int(time.time())
    assertion = jwt.encode(
        {
            "iss": sa["client_email"],
            "scope": scope,
            "aud": sa["token_uri"],
            "iat": now,
            "exp": now + 3600,
        },
        sa["private_key"],
        algorithm="RS256",
    )
    data = urllib.parse.urlencode(
        {
            "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
            "assertion": assertion,
        }
    ).encode()
    req = urllib.request.Request(sa["token_uri"], data=data, method="POST")
    with urllib.request.urlopen(req, timeout=60) as res:
        return json.load(res)["access_token"]


def _google(method: str, url: str, token: str) -> dict | None:
    req = urllib.request.Request(
        url,
        method=method,
        data=b"{}" if method == "POST" else None,
        headers={
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json",
        },
    )
    with urllib.request.urlopen(req, timeout=60) as res:
        body = res.read()
    return json.loads(body) if body else None


def fetch_production_track() -> dict:
    """Read the production track. The edit is never committed."""
    token = access_token(SCOPE_ANDROIDPUBLISHER)
    base = f"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PKG}/edits"
    edit = _google("POST", base, token) or {}
    edit_id = edit["id"]
    try:
        return _google("GET", f"{base}/{edit_id}/tracks/production", token) or {}
    finally:
        try:
            _google("DELETE", f"{base}/{edit_id}", token)
        except urllib.error.URLError:
            pass


def fetch_rc_template() -> dict:
    token = access_token(SCOPE_REMOTE_CONFIG)
    url = f"https://firebaseremoteconfig.googleapis.com/v1/projects/{RC_PROJECT}/remoteConfig"
    return _google("GET", url, token) or {}


# --------------------------------------------------------------------------
# Discord
# --------------------------------------------------------------------------

WEBHOOK_RE = re.compile(
    r"^https://(?:canary\.|ptb\.)?(?:discord|discordapp)\.com/api/webhooks/\d+/[\w-]+$"
)


def resolve_webhook(env_name: str) -> str:
    url = os.environ.get(env_name, "").strip() or os.environ.get(
        "DISCORD_WEBHOOK_URL", ""
    ).strip()
    if not url:
        raise SystemExit(f"{env_name} (or DISCORD_WEBHOOK_URL) is not set.")
    if not WEBHOOK_RE.match(url):
        raise SystemExit(f"{env_name} does not look like a Discord webhook URL.")
    return url


def send(webhook: str, body: dict) -> None:
    data = json.dumps(body).encode("utf-8")
    for attempt in range(4):
        req = urllib.request.Request(
            webhook + "?wait=true",
            data=data,
            method="POST",
            headers={
                "Content-Type": "application/json",
                "User-Agent": "IdlePartyAnnouncer (github actions, 1.0)",
            },
        )
        try:
            with urllib.request.urlopen(req, timeout=30) as res:
                msg = json.load(res)
                print(f"Posted message {msg.get('id', '?')} to channel {msg.get('channel_id', '?')}.")
                return
        except urllib.error.HTTPError as e:
            if e.code == 429 and attempt < 3:
                try:
                    wait = float(json.load(e).get("retry_after", 2))
                except Exception:  # noqa: BLE001
                    wait = 2.0
                time.sleep(min(wait, 30) + 0.5)
                continue
            detail = e.read()[:300].decode("utf-8", "replace")
            raise SystemExit(f"Discord answered {e.code}: {detail}") from e
    raise SystemExit("Discord kept rate limiting; gave up.")


# --------------------------------------------------------------------------
# CLI
# --------------------------------------------------------------------------


def _emit(result: tuple[str, dict] | None, args) -> None:
    key, body = result if result else ("", None)
    if body is None:
        print("Nothing due.")
    else:
        text = json.dumps(body, indent=2, ensure_ascii=False)
        print(text)
        if args.out:
            Path(args.out).write_text(text, encoding="utf-8")
    if args.github_output:
        out = os.environ.get("GITHUB_OUTPUT")
        if out:
            with open(out, "a", encoding="utf-8") as fh:
                fh.write(f"key={key}\n")
    print(f"key={key}")


def _now(args) -> datetime:
    if args.now:
        dt = parse_utc(args.now)
        if dt is None:
            raise SystemExit(f"Bad --now: {args.now!r}")
        return dt
    return datetime.now(timezone.utc)


SAMPLE_TRACK = {
    "releases": [
        {
            "name": "1.17.0",
            "versionCodes": ["255"],
            "status": "inProgress",
            "releaseNotes": [
                {
                    "language": "en-US",
                    "text": (
                        "Live events: a gold strip shows the event name, the bonus and the time left.\n\n"
                        "Battery saver and Readable text options in Settings.\n\n"
                        "Apex Forge fixes and many smaller polish fixes."
                    ),
                }
            ],
        }
    ]
}

SAMPLE_RC = {
    "live_event_id": "xmas_2026",
    "live_event_mul": "2",
    "live_event_start_utc": "2026-12-23T23:00:00Z",
    "live_event_end_utc": "2027-01-01T23:00:00Z",
}


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    for name in ("release", "event", "ranks"):
        p = sub.add_parser(name)
        p.add_argument("--out", help="write the payload JSON here")
        p.add_argument("--github-output", action="store_true")
        p.add_argument("--now", help="pretend it is this UTC time (ISO 8601)")
        if name == "release":
            p.add_argument("--min-version-code", type=int)
    s = sub.add_parser("send")
    s.add_argument("payload")
    s.add_argument("--webhook-env", required=True)
    sub.add_parser("sample")
    args = ap.parse_args(argv)

    if args.cmd == "release":
        floor = args.min_version_code or int(
            os.environ.get("DISCORD_MIN_VERSION_CODE") or DEFAULT_MIN_VERSION_CODE
        )
        _emit(build_release(fetch_production_track(), floor), args)
    elif args.cmd == "event":
        _emit(build_event(rc_values(fetch_rc_template()), _now(args)), args)
    elif args.cmd == "ranks":
        _emit(build_ranks(_now(args)), args)
    elif args.cmd == "send":
        body = json.loads(Path(args.payload).read_text(encoding="utf-8"))
        send(resolve_webhook(args.webhook_env), body)
    elif args.cmd == "sample":
        when = datetime(2026, 12, 24, 0, 0, tzinfo=timezone.utc)
        samples = {
            "release": build_release(SAMPLE_TRACK, 0),
            "event": build_event(SAMPLE_RC, when),
            "ranks": build_ranks(datetime(2026, 12, 28, 16, 0, tzinfo=timezone.utc)),
        }
        print(json.dumps({k: v[1] for k, v in samples.items() if v}, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
