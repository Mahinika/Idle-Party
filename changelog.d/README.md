# Changelog fragments

Each pull request to `main` adds one file here instead of editing
`CHANGELOG.md`, so open PRs no longer conflict on the same line.

- Name: `changelog.d/<branch-or-topic>.md`, for example
  `changelog.d/live-events.md`. Any unique name works.
- Content: one or more Markdown bullets, written the same way as the
  bullets under `[Unreleased]` in `CHANGELOG.md`.
- CI (`changelog-main`) passes when a PR changes `CHANGELOG.md` or adds or
  edits a fragment here. Docs-only PRs need neither.

At release, `python3 tool/changelog_assemble.py` moves every fragment into
`## [Unreleased]` in `CHANGELOG.md` (oldest first by git date, so the newest
ends up on top) and deletes the fragments. `scripts/release_preflight` fails
while fragments are left.
