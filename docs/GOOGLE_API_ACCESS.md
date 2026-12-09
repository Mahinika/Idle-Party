# Google API access for agents (Play Games boards + Remote Config)

One service account does both: `play-console@idle-party-505709.iam.gserviceaccount.com`
(the same account as Play uploads; do not mint another key).

## Owner setup (once)

1. **Play Console** → Users and permissions → the service account →
   Account permissions → tick **Edit Google Play Games services projects** → Save.
2. **Google Cloud, project `idle-party-505709`** → APIs & Services → Library →
   enable **Google Play Game Services Publishing API** and **Firebase Remote Config API**.
3. **Google Cloud, project `idle-party-4a2e9`** (Firebase) → IAM → Grant access →
   the service account → role **Firebase Remote Config Admin**.
4. **Cloud sessions:** add environment variable `PLAY_SERVICE_ACCOUNT_JSON_B64`
   = base64 of the key file. On Windows:
   `[Convert]::ToBase64String([IO.File]::ReadAllBytes("$env:USERPROFILE\.config\idle-party\play-console.json")) | Set-Clipboard`

Check with `python3 tool/google_api_check.py` (read-only; prints the missing step).

## Tools (dry run by default)

| Task | Command |
|------|---------|
| List boards | `python3 tool/play_games_leaderboards.py list` |
| Create monthly boards | `python3 tool/play_games_leaderboards.py create --months 2027-01..2027-12 [--apply --write-ids]` |
| Show RC template | `python3 tool/remote_config.py get` |
| Change RC keys | `python3 tool/remote_config.py set live_event_mul=1.5 [--publish]` |
| Remove RC keys | `python3 tool/remote_config.py delete live_event_id [--publish]` |
| RC history / undo | `python3 tool/remote_config.py versions`, `rollback <n> [--publish]` |

## Limits

- The Games Publishing API creates boards as **drafts**. Players see them only after
  Play Console → Play Games Services → Publishing → **Publish**. There is no publish endpoint.
- The API cannot set a board icon (`iconUrl` writes are ignored).
- RC `set` checks the WISP ranges from `lib/core/remote_tune.dart` and keeps conditional values.
