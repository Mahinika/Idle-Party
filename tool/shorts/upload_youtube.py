"""Upload approved Shorts to the Cognifox Studio YouTube channel.

Only clips with status `approved` in tool/out/shorts/queue/ are touched
(`factory.py approve <clip>` after the owner says yes). One clip per day:
each upload is scheduled (`publishAt`) on the next free day at --hour local
time, never two on the same day.

One-time setup (free):
  1. Google Cloud project (the one with the Play service account is fine):
     enable "YouTube Data API v3".
  2. OAuth consent screen: External, add the Cognifox Google account as a
     test user. Credentials -> OAuth client ID -> Desktop app -> download JSON
     to tool/shorts/.secrets/client_secret.json (git-ignored).
  3. py -3 -m pip install google-api-python-client google-auth-oauthlib
  4. py -3 tool/shorts/upload_youtube.py login   (pick the Cognifox channel)

Note: YouTube keeps videos uploaded by an unaudited API project private
(https://developers.google.com/youtube/v3/docs/videos/insert). Until the
free audit (https://support.google.com/youtube/contact/yt_api_form) passes,
run with --private and set the schedule in YouTube Studio.

    py -3 tool/shorts/upload_youtube.py login
    py -3 tool/shorts/upload_youtube.py upload [--private] [--hour 18] [--dry-run]
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
from pathlib import Path

import shorts_lib as L

SECRETS = L.SHORTS / ".secrets"
CLIENT = SECRETS / "client_secret.json"
TOKEN = SECRETS / "youtube_token.json"
SCOPES = ["https://www.googleapis.com/auth/youtube.upload"]
GAMING = "20"


def credentials():
    from google.auth.transport.requests import Request
    from google.oauth2.credentials import Credentials
    from google_auth_oauthlib.flow import InstalledAppFlow

    creds = None
    if TOKEN.exists():
        creds = Credentials.from_authorized_user_file(str(TOKEN), SCOPES)
    if creds and creds.expired and creds.refresh_token:
        creds.refresh(Request())
    if not creds or not creds.valid:
        if not CLIENT.exists():
            raise SystemExit(f"missing {CLIENT} (see setup in this file)")
        flow = InstalledAppFlow.from_client_secrets_file(str(CLIENT), SCOPES)
        creds = flow.run_local_server(port=0)
    SECRETS.mkdir(parents=True, exist_ok=True)
    TOKEN.write_text(creds.to_json())
    return creds


def queue() -> list[dict]:
    items = []
    if L.QUEUE.exists():
        for d in sorted(L.QUEUE.iterdir()):
            f = d / "clip.json"
            if f.exists():
                items.append(json.loads(f.read_text(encoding="utf-8")))
    return items


def taken_days() -> set[dt.date]:
    days = set()
    for m in queue():
        at = m.get("published", {}).get("youtube_at")
        if at:
            days.add(dt.datetime.fromisoformat(at).astimezone().date())
    return days


def next_slot(hour: int, taken: set[dt.date]) -> dt.datetime:
    now = dt.datetime.now().astimezone()
    day = now.date()
    while True:
        slot = dt.datetime.combine(day, dt.time(hour), tzinfo=now.tzinfo)
        if slot > now + dt.timedelta(minutes=30) and day not in taken:
            return slot
        day += dt.timedelta(days=1)


def upload(a) -> None:
    ready = [m for m in queue()
             if m["status"] == "approved" and "youtube" not in m.get("published", {})]
    if not ready:
        print("nothing approved to upload")
        return
    taken = taken_days()
    yt = None
    if not a.dry_run:
        from googleapiclient.discovery import build
        from googleapiclient.http import MediaFileUpload
        yt = build("youtube", "v3", credentials=credentials())
    for m in ready[: a.max]:
        slot = next_slot(a.hour, taken)
        taken.add(slot.date())
        cap = m["captions"]["youtube"]
        status = {
            "privacyStatus": "private",
            "selfDeclaredMadeForKids": False,
            "containsSyntheticMedia": bool(m.get("ai_content", False)),
        }
        if not a.private:
            status["publishAt"] = slot.astimezone(dt.timezone.utc).isoformat()
        body = {
            "snippet": {
                "title": cap["title"],
                "description": cap["description"],
                "tags": cap["tags"],
                "categoryId": GAMING,
                "defaultLanguage": "en",
            },
            "status": status,
        }
        video = L.QUEUE / m["id"] / f"{m['id']}.mp4"
        print(f"{m['id']} -> {'private' if a.private else slot.isoformat()}")
        if a.dry_run:
            continue
        req = yt.videos().insert(
            part="snippet,status", body=body,
            media_body=MediaFileUpload(str(video), chunksize=-1, resumable=True))
        resp = None
        while resp is None:
            _, resp = req.next_chunk()
        m.setdefault("published", {})["youtube"] = resp["id"]
        m["published"]["youtube_at"] = slot.isoformat()
        m["status"] = "published"
        (L.QUEUE / m["id"] / "clip.json").write_text(
            json.dumps(m, indent=2), encoding="utf-8")
        print(f"  https://youtube.com/shorts/{resp['id']}")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("login")
    p = sub.add_parser("upload")
    p.add_argument("--hour", type=int, default=18)
    p.add_argument("--max", type=int, default=3)
    p.add_argument("--private", action="store_true",
                   help="upload private, no schedule (until the API audit passes)")
    p.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()
    if a.cmd == "login":
        credentials()
        print(f"token saved to {TOKEN}")
    else:
        upload(a)


if __name__ == "__main__":
    main()
