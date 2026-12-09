# Idle Party — release runbook

Single source for shipping **`com.idleparty.app`** to Google Play. Older
per-version checklists stay in git for history, e.g.
[`RELEASE_1.15.0_CHECKLIST.md`](RELEASE_1.15.0_CHECKLIST.md).

Every Play upload, promote, or rollout change needs the **owner's explicit yes
in that turn**. Agents must not dispatch Play workflows or call the Play API
without that ask.

## Cadence

| When | What |
|------|------|
| **Saturday** | Scope freeze for the release; fix rounds only. **18:00 Saturday — code freeze.** |
| **Before last CI** | Merge **version bump** PR (pubspec, `ChangelogCatalog`, `CHANGELOG.md`, `.github/play/whatsnew-*`). The green CI run must be the build you ship. |
| **Preflight** | `scripts/release_preflight` (optional `--aab path/to/app-prod-release.aab` after the tag build). |
| **Merge + tag** | Fast-forward merge to `main`, then an **annotated** tag `vX.Y.Z` on that exact SHA. |
| **Build** | Push tag → `.github/workflows/build-apk.yml` produces signed `app-prod-release.aab` / `.apk` and attaches them plus `release-report.md` to the GitHub Release. |
| **Internal** | Dispatch `.github/workflows/play-upload.yml` — mode **upload**, track **internal**, tag `vX.Y.Z`. Uses the **GitHub Release AAB only** (no rebuild). |
| **Phone QA** | Owner installs from **internal testing** **over** the production app (never uninstall `com.idleparty.app`). QA **GO** on that exact AAB. |
| **Sunday ≥ 18:00** | Promote the **same versionCode** to production at **10%** staged (`promote` or `upload` with `user_fraction: 0.10`). |
| **+24 h** | Crashlytics + Play vitals ANR check; then raise staged fraction (e.g. 0.50 → 1.0) or **halt**. |

## Prep PR (before tag)

On a branch from `main`, without unrelated gameplay changes:

1. `pubspec.yaml` — `version: X.Y.Z+versionCode` (monotonic `versionCode`).
2. `lib/core/changelog.dart` — `ChangelogCatalog.currentVersion` and release bullets.
3. `CHANGELOG.md` — run `python3 tool/changelog_assemble.py` to fold
   `changelog.d/` fragments into `[Unreleased]`, then move them under
   section `## [X.Y.Z]`. Preflight fails while fragments are left.
4. `.github/play/whatsnew-en-US` and `whatsnew-sv-SE` — player-facing bullets for
   this send (no version number in the text; see `docs/STORE_LISTING.md`), ≤500
   chars each, **changed** since the last `v*` tag.
5. Update `docs/PLAY_STORE.md` operator table when the owner asks after upload.

Run `flutter analyze lib test --no-fatal-infos` and targeted tests (`changelog_sync_test`, etc.). Open a PR to `main`.

### CI preflight (release prep PRs only)

On non-draft PRs to `main`, job **`release-preflight`** runs
`scripts/release_preflight --skip-aab` (plus rollout unit tests) only when **one**
of these is true:

- Head branch matches `release/**`
- Head branch name contains `release` and `prep` (e.g. `release-1.17-prep`)
- PR title matches `release prep` / `prep release` (case-insensitive)
- The PR changes the `version:` line in `pubspec.yaml`

Ordinary feature PRs skip this job. Draft PRs skip all CI (same as today).

## Preflight

```bash
scripts/release_preflight
# after tag CI finishes, with the downloaded release AAB:
scripts/release_preflight --aab /path/to/app-prod-release.aab
```

Fails with a bullet list if anything is wrong: version ahead of last `v*` tag,
`CHANGELOG` / in-game `currentVersion`, Play whatsnew non-empty and updated since
the last `v*` tag, tree clean, tag absent, AAB `versionCode` matches pubspec,
upload cert **CN=Idle Party**.

## Tag and GitHub Release

```bash
git checkout main && git pull
git tag -a vX.Y.Z -m "Idle Party X.Y.Z" <merge-sha>
git push origin vX.Y.Z
```

`build-apk.yml` signs with repo secrets (`KEYSTORE_BASE64`, `KEY_PROPERTIES`),
packages **native debug symbols** (`ndk.debugSymbolLevel FULL` — do **not**
pass `--obfuscate`). Symbols ride inside the AAB; still confirm Play Console
shows debug files for the bundle after upload.

Verify the CI log: upload keystore decoded, AdMob secrets present when expected,
`app-prod-release.aab` attached. `release-report.md` on the release lists SHA,
`versionCode`, AAB sha256, and changelog excerpt.

## Play upload workflow

`.github/workflows/play-upload.yml` — **`workflow_dispatch` only** (never on
push). Secret: `PLAY_SERVICE_ACCOUNT_JSON` (unchanged name).

| Input | Use |
|-------|-----|
| `mode=upload` | Download `app-prod-release.aab` from GitHub Release `tag`, print sha256 + versionCode, resumable upload + track release. |
| `track` | `internal` (default) or `production` on upload. |
| `user_fraction` | Production only: `0.10` = 10% `inProgress`; `1.0` = `completed` full rollout. |
| `mode=promote` | Move existing `version_code` from internal → production with notes from `.github/play/` (no re-upload). |
| `mode=set_fraction` | Raise/lower `user_fraction` on an `inProgress` production release, or `halt=true` to stop rollout. |

Local equivalent (owner machine, key outside git):

```bash
export PLAY_SERVICE_ACCOUNT_JSON="$(cat ~/.config/idle-party/play-console.json)"
python3 tool/play_upload.py upload --aab app-prod-release.aab --track internal
```

## Debug vs production distribution

| Path | Purpose |
|------|---------|
| **Play internal → production** | Shipped `com.idleparty.app` AAB from `build-apk.yml`. |
| **Firebase App Distribution** | Debug **test** builds only (`.github/workflows/test-apk-prerelease.yml`, `com.idleparty.app.test`). Not a substitute for Play QA. |

## Rollback

Play **cannot** roll back to an older `versionCode`. Plan:

1. **Halt** staged production (`play-upload.yml`, `set_fraction`, `halt=true`).
2. Ship a **hotfix** with a **higher** `versionCode` (new prep PR → tag → internal QA → production).
3. Use Play Console or API to **deactivate** a bad release if needed; players already on the bad build still need the hotfix.

## Owner checklist (reminders)

- Data safety form matches `docs/PRIVACY.md` before production.
- Store listing / screenshots: owner decision (`docs/STORE_LISTING.md`).
- Remote Config publishes are separate and need their own explicit yes.
- After live: watch Crashlytics and ANR 24–48 h before raising rollout.

## History

- [`RELEASE_1.15.0_CHECKLIST.md`](RELEASE_1.15.0_CHECKLIST.md) — 1.15.0 prep (2026-11-29).
- [`RELEASE_1.16.0_CHECKLIST.md`](RELEASE_1.16.0_CHECKLIST.md) — 1.16.0 prep.
- 1.16.0 production upload used the Play Developer API by hand (GitHub workflow
  was hardcoded to 5% production); this runbook + `play-upload.yml` replace that.