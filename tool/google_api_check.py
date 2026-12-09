#!/usr/bin/env python3
"""Check that the service account can reach Play Games config and Remote
Config. Read-only. Prints which setup step is still missing.

  python3 tool/google_api_check.py
"""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from google_sa import (  # noqa: E402
    SCOPE_ANDROIDPUBLISHER,
    SCOPE_REMOTE_CONFIG,
    ApiClient,
    load_service_account,
)

CHECKS = [
    (
        "Play Games leaderboards",
        SCOPE_ANDROIDPUBLISHER,
        "https://gamesconfiguration.googleapis.com/games/v1configuration/"
        "applications/986358854278/leaderboards?maxResults=1",
        "Play Console: Users and permissions -> the account -> 'Edit Google Play "
        "Games services projects'; Cloud: enable 'Google Play Game Services "
        "Publishing API' in the account's project.",
    ),
    (
        "Remote Config",
        SCOPE_REMOTE_CONFIG,
        "https://firebaseremoteconfig.googleapis.com/v1/projects/idle-party-4a2e9/"
        "remoteConfig:listVersions?pageSize=1",
        "Firebase project idle-party-4a2e9 -> IAM: role 'Firebase Remote Config "
        "Admin'; Cloud: enable 'Firebase Remote Config API' in the account's project.",
    ),
]


def main() -> int:
    sa = load_service_account()
    print(f"Key found for {sa.get('client_email')}")
    bad = 0
    for name, scope, url, fix in CHECKS:
        try:
            api = ApiClient([scope])
            status, data, _ = api.request("GET", url)
        except Exception as e:  # token exchange failed
            status, data = 0, {"error": {"message": str(e)}}
        if status == 200:
            print(f"  OK    {name}")
            continue
        bad += 1
        msg = (data.get("error") or {}).get("message", str(data))[:300]
        print(f"  FAIL  {name}: HTTP {status} {msg}\n        Fix: {fix}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
