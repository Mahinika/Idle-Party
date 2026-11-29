# Release checklist — Idle Party 1.15.0 (253)

Prepared 2026-11-29. Nothing in this file has been done unless it is ticked.
Every gated step needs the owner's yes **in that turn**. Store screenshots and
the preview video are handled by the owner and are not part of this prep.

| Field | Value |
|-------|-------|
| Package | `com.idleparty.app` |
| Live on Play | **1.14.0 (252)**, production, `completed` at 100% since 2026-11-21 (tag `v1.14.0`, `1d17ea25`) |
| This release | **1.15.0 (253)**: `pubspec.yaml` `version: 1.15.0+253`, `ChangelogCatalog.currentVersion = '1.15.0'` |
| Source | `main` after this prep PR merges (code base `f222953c`, PR #145 merge) |
| What's New (Play) | `.github/play/whatsnew-en-US` (432 chars), `.github/play/whatsnew-sv-SE` (466 chars) |
| What's New (in game) | `lib/core/changelog.dart`, release `1.15.0` |
| Repo changelog | `CHANGELOG.md` → `[1.15.0]` |

## What 1.15.0 carries (since `v1.14.0`)

Merged PRs #116, #117, #119, #120, #121, #123, #124, #125, #126, #127, #129,
#130, #133, #135 (which folds #132, #134, #136–#144), and #145. Player-facing
highlights: 61 new abilities (#130), side-gutter combat text (#135), hero
range and melee arcs, WISP pays at least 2h of gold and Welcome Back ×3, Apex
max rank follows Ascend up to 7 at AL20, boss-kill freeze and sparks, calmer
town square (#123), copy polish, and the November audit fixes (saves from a
newer build, consent timing, ad double-grant, wipe and fight fixes). Full
list: `CHANGELOG.md` `[1.15.0]`.

No save-format, price, or reward change is made by the release prep PR itself.
Economy and reward changes in the list above were approved by the owner in
their own PRs.

## Before the tag

- [ ] 1. **Owner phone OK** on the current main test build `test-main-f222953c`
      (arm64 SHA-256 `5cc96986…cdf92`; CI emulator smoke run 46264773693
      passed; local AVD smoke 3 cold starts, no crash or ANR). The prep PR only
      changes the version, patch-note text, and docs. Ask the owner whether
      he wants a fresh test APK of the merged prep commit.
- [ ] 2. **Merge the prep PR** after the owner says "merga" (head-SHA lock, no
      force-push). CI must be green on the exact head.
- [ ] 3. **Store listing text** (owner decision): keep the 2026-11-21 live
      text, or publish the proposed en-US / sv-SE blocks in
      `docs/STORE_LISTING.md` (fixes "permanent SCROLLS", "ads in the town",
      "party level 100"). The other nine locales have the same stale claims.
- [ ] 4. **Screenshots and preview video**: the 1.15.0 shoot is done
      (2026-11-29, 8 phone shots + 9:16 film, 16:9 reserve; icon and feature
      graphic unchanged). The freshness row in `docs/PLAY_STORE.md` carries
      the dates. Still open: owner review of the set, the owner's YouTube
      upload of the 9:16 film (public, ads off, embedding on, no Content ID
      claim), then the new URL in the Play preview field and the eight shots
      in the same Play edit as the bundle.
- [ ] 5. **Data safety check** (owner, Play Console): the form must match
      `docs/PRIVACY.md`. Since the last form update the app also sends
      purchase cancel/fail events, sampled gold earn/spend events, and user
      properties (install day, ad-free / season pass owned). Purchase events
      already carried price and currency. Confirm *App activity → In-app
      purchases / Purchase history* is declared for Analytics; if it is not,
      add it before the upload.
- [ ] 6. Confirm the in-game patch-note date (`Nov 29, 2026` in
      `lib/core/changelog.dart`). If the release goes out on a later day,
      change the date in a small PR first.

## Build

- [ ] 7. **Tag `v1.15.0`** on the merge commit (owner asks that turn).
      `build-apk.yml` builds the release APK + AAB and attaches both to the
      GitHub Release.
- [ ] 8. Check the CI log: upload keystore decoded (not debug signing), the
      AdMob App ID and rewarded unit secrets were written (not the Google
      sample IDs), and `app-release.aab` exists. Check the AAB: versionCode
      **253**, versionName **1.15.0**, package `com.idleparty.app`, upload
      cert CN=Idle Party, native debug symbols packaged.

## Upload (owner asks that turn)

- [ ] 9. Read `tracks/production` with the Play key (copied for that one run,
      then deleted). Expect **1.14.0 (252)** `completed`. If anything newer is
      there, stop and re-plan the versionCode.
- [ ] 10. Pick the rollout with the owner: 100% (`completed`, what 1.14.0
      used) or staged (`inProgress` + `userFraction`; `play-upload.yml` uses 5%).
- [ ] 11. One Play API edit: bundle → `tracks/production` with release name
      `1.15.0`, versionCode `253`, release notes en-US and sv-SE from
      `.github/play/` → (listing text and images only if steps 3–4 said so)
      → commit. `workflow_dispatch` of `play-upload.yml` with the agent PAT
      returns 403, so the API path is the one that works.
- [ ] 12. Update the Operator status table in `docs/PLAY_STORE.md`: submitted,
      then live once a later `tracks/production` read says `completed`.

## After the upload

- [ ] 13. **Remote Config publish — owner's explicit yes required.** Prepared
      diff (not published): `wisp_daily_cap` **6 → 8** and
      `wisp_interval_sec` **600 → 480** in template v1; every other key
      unchanged. 1.15.0 forces 8 / 480 in code and ignores these two keys, so
      this only changes the live **1.14.0** build (it reads them, default
      6 / 600). Ask the owner whether to publish once most players run
      1.15.0, right at release, or not at all.
- [ ] 14. Play-installed smoke on a license tester: SHOP shows local prices for
      Ad-free, Long Away, Supporter, Cinder pouch (25 SEK) and Season pass
      premium (59 SEK); one Cinder pouch buy and one restore.
- [ ] 15. Watch Crashlytics and the Play vitals ANR rate for 48 hours. ANR email
      alerts still need the owner in the Crashlytics console.
- [ ] 16. Move the next `[Unreleased]` work under a new heading when the next
      version is cut.

## Paused or out of scope

- TikTok and other posts: paused; nothing is posted without the owner's yes.
- Discord or other announcements: only when the owner asks.
