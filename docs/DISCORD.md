# Discord announcements

Idle Party posts three kinds of news to the community Discord. It costs
nothing: GitHub Actions builds each post and sends it through a Discord
channel **webhook**. There is no bot server to keep running.

| Post | When | Data | Secret (channel) |
|------|------|------|------------------|
| Patch notes | A new production build is live or rolling out on Google Play (checked hourly and right after `play-upload.yml`) | Play production track: version name + `en-US` release notes, the same text the store shows | `DISCORD_WEBHOOK_PATCH_NOTES` |
| Live event | A Remote Config `live_event_*` window is open (checked hourly) | Remote Config template, same rules as `RemoteTune` (id set, 1 < mul ≤ 5, start < end) | `DISCORD_WEBHOOK_EVENTS` |
| Weekly ranks | Mondays 16:00 UTC | UTC calendar month season (`GameLogic.isoMonthKey`): first week, mid season, final week | `DISCORD_WEBHOOK_RANKS` |

`DISCORD_WEBHOOK_URL` is used for any of the three that has no own secret,
so one channel is enough to start.

Files:

- `tool/discord_announce.py`: builds the posts and sends them.
- `tool/discord_announce_test.py`: unit tests (run in CI job `release-preflight`).
- `.github/workflows/discord-announce.yml`: schedule, dedupe and posting.

## Safety

- Nothing runs until a webhook secret exists.
- Google access is read only. The Play edit used to read the production
  track is deleted, never committed. This is not a Play upload or rollout
  change. Remote Config is only read (`GET`).
- Builds at or below versionCode 254 (1.16.0) are never announced, so the
  first run does not re-announce an old release. Change with
  `DISCORD_MIN_VERSION_CODE`.
- Each post's key (`discord-release-<versionCode>`,
  `discord-event-<id>-<start>`, `discord-ranks-<isoYear>-w<week>`) is saved
  as an Actions cache entry after it is sent. The hourly run restores it, so
  the entry stays fresh and the same post is not sent twice.
- `allowed_mentions` is empty: a post can never ping `@everyone` or a role.

## Try it

```bash
python3 tool/discord_announce.py sample                 # all three, offline
python3 tool/discord_announce.py ranks --now 2026-12-28T16:00:00Z
python3 tool/discord_announce.py event --now 2026-12-24T10:00:00Z   # needs the service account
python3 tool/discord_announce.py release --min-version-code 1       # needs the service account
python3 -m unittest discover -s tool -p 'discord_announce_test.py'
```

In GitHub: Actions → **Discord announcements** → Run workflow. `dry_run`
(on by default) prints the message in the log and posts nothing. With
`dry_run` off it posts once; `force` posts again even if it was sent before
(useful for a test message).

## Owner setup

1. In Discord, for each channel: Edit Channel → Integrations → Webhooks →
   New Webhook → name it "Idle Party", optionally upload the app icon →
   Copy Webhook URL.
2. In GitHub: Settings → Secrets and variables → Actions → New repository
   secret, named as in the table above, value = the webhook URL.
3. `PLAY_SERVICE_ACCOUNT_JSON` must already exist (it is the same secret
   `play-upload.yml` uses). The service account reads Remote Config through
   its Firebase Remote Config Admin role.

A webhook URL is a password for that channel. Do not paste it in chats or
commit it; if it leaks, delete the webhook in Discord and make a new one.

## Not yet

Top scores from Play Games leaderboards are not in the weekly post. The
Play Games API only lists scores for a signed-in player, and a service
account is not a player. Adding them needs an OAuth refresh token from a
Google account that has played the game.
