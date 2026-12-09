# Contributing to Idle Party

Idle Party is a solo-owned game. Pull requests are welcome when the owner has
asked for the work. Install the game from
[Google Play](https://play.google.com/store/apps/details?id=com.idleparty.app),
not from GitHub Releases.

## Setup

```bash
bash tool/ci/install_flutter_pinned.sh   # Flutter version from .flutter-version
flutter pub get
flutter analyze lib test --no-fatal-infos
```

Run the tests you touch while you work. CI runs the full suite
(`flutter test --exclude-tags sim`). See [docs/TESTING.md](docs/TESTING.md).

## Pull requests

- Branch from `main`. Name the branch for the change (`fix/…`, `feat/…`,
  `docs/…`; agent branches use `claude/…` or `cursor/…`).
- Add a changelog entry as a new file in [changelog.d/](changelog.d/README.md),
  such as `changelog.d/my-change.md` with one bullet. Do not edit
  `CHANGELOG.md` directly; the fragments are folded in at release. CI fails
  a PR to `main` without an entry.
- Player-facing changes also need a line in `lib/core/changelog.dart`
  (`ChangelogCatalog`) when they ship in a release.
- PRs are squash-merged, so the PR title becomes the commit on `main`. Write
  it as a short imperative sentence.
- Keep the version in `pubspec.yaml` and `ChangelogCatalog.currentVersion` in
  step. Releases follow [docs/RELEASE.md](docs/RELEASE.md).

## Assets and legal

Code is MIT. Art and audio are not: read [LICENSE-ASSETS.md](LICENSE-ASSETS.md)
before you add or change anything under `assets/`.

## Agents

Coding agents start from [AGENTS.md](AGENTS.md) and the rules in
`.cursor/rules/`.
