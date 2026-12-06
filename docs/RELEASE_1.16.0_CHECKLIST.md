# Release checklist — Idle Party 1.16.0 (254)

Prepared 2026-12-06. Nothing in this file has been done unless it is ticked.
Every gated step needs the owner's yes **in that turn**. Store screenshots and
the preview video are handled by the owner and are not part of this prep.

| Field | Value |
|-------|-------|
| Package | `com.idleparty.app` |
| Live on Play | **1.15.0 (253)**, production, `completed` at 100% since 2026-11-30 (tag `v1.15.0`) |
| This release | **1.16.0 (254)**: `pubspec.yaml` `version: 1.16.0+254`, `ChangelogCatalog.currentVersion = '1.16.0'` |
| Source | `main` after this prep PR merges (code base `b1418b67`, PR #163 merge + this prep PR) |
| What's New (Play) | `.github/play/whatsnew-en-US`, `.github/play/whatsnew-sv-SE` (each under 500 chars) |
| What's New (in game) | `lib/core/changelog.dart`, release `1.16.0` |
| Repo changelog | `CHANGELOG.md` → `[1.16.0]` |

## What 1.16.0 carries (since `v1.15.0`)

Merged PRs #150–#153, #156, #158, #152, and #163 (combined 1.16 test line). Player-facing
highlights: guided tutorial with spotlight steps and tutorial gold, town premium
cozy art and walkers, fight zoom and combat-number density (All / Fewer / Off),
side-gutter combat text refinements, epic and legendary ground glow, polish 1.16
UI (green go buttons, tap sounds, auto-equip toast merge, copy), locked-building
readability, wipe panel reachability, and many tutorial and gutter fixes. Full
list: `CHANGELOG.md` `[1.16.0]`.

No save-format, price, or reward change is made by the release prep PR itself.
Tutorial gold and combat-number save field landed in their own merges with owner
approval.

**LPC warrior paperdoll:** debug-only (`LpcWarriorPaperdollFlags.enabled` is always
false in release builds; no Remote Config). Release AAB must not ship with the flag on.

**Capture flavor:** `com.idleparty.app.capture` is a separate sideload package for
film mode; prod release builds stay `prod` flavor / `com.idleparty.app`.

## Data safety (diff vs `v1.15.0`)

**Android manifest permissions:** none found (`AndroidManifest.xml` unchanged between tag `v1.15.0` and `b1418b67`).

**Analytics / collection (docs vs tag):** new guided-tutorial events —
`tutorial_start`, `tutorial_step_shown`, `tutorial_step_complete`, `tutorial_skip`,
`tutorial_complete`, `tutorial_tip_shown`, and unsampled `earn_virtual_currency`
when `source` is `tutorial` (wallet gold grants). Documented in `docs/ANALYTICS.md`
and `docs/analytics_events.md`. No new permissions; gold values are analytics
only (not a new Play Data safety category beyond existing Analytics + in-app
economy reporting). Owner: confirm Play Console **Data safety** still matches
`docs/PRIVACY.md` and that tutorial step analytics are covered under existing
**App activity** / **App interactions** declarations before upload.

## Before the tag

- [ ] 1. **Owner phone OK** on a test build from the merged prep commit. The prep PR only
      changes version, patch-note text, Play notes, and docs. Ask whether the owner
      wants a fresh test APK of that exact head.
- [ ] 2. **Merge the prep PR** after the owner says merge (head-SHA lock, no
      force-push). CI must be green on the exact head.
- [ ] 3. **Store listing text** (owner decision): keep the 1.15.0 live text or refresh
      for town and fight visuals. Proposed blocks live in `docs/STORE_LISTING.md`.
- [ ] 4. **Screenshots and preview video**: a new shoot may be needed for warmer town
      and closer fight (skill `store-listing-shoot`). Listing freshness row in
      `docs/PLAY_STORE.md`.
- [ ] 5. **Data safety check** (owner, Play Console): see **Data safety** section above;
      align the form with `docs/PRIVACY.md` if tutorial analytics need an explicit line.
- [ ] 6. Confirm the in-game patch-note date (`Dec 6, 2026` in
      `lib/core/changelog.dart`). If the release goes out on a later day,
      change the date in a small PR first.

## Build

- [ ] 7. **Tag `v1.16.0`** on the merge commit (owner asks that turn).
      `build-apk.yml` builds the release APK + AAB and attaches both to the
      GitHub Release.
- [ ] 8. Check the CI log: upload keystore decoded (not debug signing), the
      AdMob App ID and rewarded unit secrets were written (not the Google
      sample IDs), and `app-release.aab` exists. Check the AAB: versionCode
      **254**, versionName **1.16.0**, package `com.idleparty.app`, upload
      cert CN=Idle Party, native debug symbols packaged. Confirm **prod** flavor, not capture.

## Upload (owner asks that turn)

- [ ] 9. Read `tracks/production` with the Play key (copied for that one run,
      then deleted). Expect **1.15.0 (253)** `completed`. If anything newer is
      there, stop and re-plan the versionCode.
- [ ] 10. Pick the rollout with the owner: 100% (`completed`, what 1.15.0
      used) or staged (`inProgress` + `userFraction`; `play-upload.yml` uses 5%).
- [ ] 11. One Play API edit: bundle → `tracks/production` with release name
      `1.16.0`, versionCode `254`, release notes en-US and sv-SE from
      `.github/play/` → (listing text and images only if steps 3–4 said so)
      → commit. `workflow_dispatch` of `play-upload.yml` with the agent PAT
      returns 403, so the API path is the one that works.
- [ ] 12. Update the Operator status table in `docs/PLAY_STORE.md`: submitted,
      then live once a later `tracks/production` read says `completed`.

## After the upload

- [ ] 13. **Remote Config** — owner's explicit yes before any publish. Review
      `tutorial_enabled` and any keys touched in the 1.16 line; do not publish
      without the owner's call.
- [ ] 14. Play-installed smoke on a license tester: SHOP prices, one restore,
      guided tutorial on a fresh save, combat numbers Fewer/Off, epic drop glow.
- [ ] 15. Watch Crashlytics and the Play vitals ANR rate for 48 hours.
- [ ] 16. Move the next `[Unreleased]` work under a new heading when the next
      version is cut.

## Paused or out of scope

- TikTok and other posts: paused; nothing is posted without the owner's yes.
- Discord or other announcements: only when the owner asks.