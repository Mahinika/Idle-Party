#!/usr/bin/env python3
"""Write a GitHub Release markdown report for a tagged Idle Party build."""

from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

_TOOL = Path(__file__).resolve().parent
if str(_TOOL) not in sys.path:
    sys.path.insert(0, str(_TOOL))

from aab_info import inspect_aab


def _changelog_section(version: str) -> str:
    text = Path("CHANGELOG.md").read_text(encoding="utf-8")
    pat = re.compile(
        rf"## \[{re.escape(version)}\][^\n]*\n(.*?)(?=\n## \[|\Z)",
        re.DOTALL,
    )
    m = pat.search(text)
    if not m:
        return f"_No `CHANGELOG.md` section for {version}._"
    body = m.group(1).strip()
    lines = [ln for ln in body.splitlines() if ln.strip()]
    return "\n".join(lines[:40])


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--tag", required=True, help="e.g. v1.17.0")
    parser.add_argument("--aab", type=Path, required=True)
    parser.add_argument("--out", type=Path, default=Path("release-report.md"))
    args = parser.parse_args()

    tag = args.tag
    version = tag.lstrip("v")
    sha = (
        os.environ.get("GITHUB_SHA")
        or subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()
    )
    repo = os.environ.get("GITHUB_REPOSITORY", "")
    run_id = os.environ.get("GITHUB_RUN_ID", "")
    server = os.environ.get("GITHUB_SERVER_URL", "https://github.com")

    info = inspect_aab(args.aab)
    ci_links = []
    if repo and run_id:
        ci_links.append(f"- [Build workflow run]({server}/{repo}/actions/runs/{run_id})")
    if repo:
        ci_links.append(f"- [Tag `{tag}`]({server}/{repo}/releases/tag/{tag})")

    now = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    md = [
        f"# Idle Party release report — {tag}",
        "",
        f"_Generated {now}_",
        "",
        "## Build identity",
        "",
        f"| Field | Value |",
        f"|-------|-------|",
        f"| Git tag | `{tag}` |",
        f"| Commit | `{sha}` |",
        f"| versionName | `{info.get('versionName')}` |",
        f"| versionCode | **{info['versionCode']}** |",
        f"| Package | `{info['package']}` |",
        f"| AAB sha256 | `{info['sha256']}` |",
        f"| Upload cert CN | {info['certCn']} |",
        "",
        "## CI",
        "",
    ]
    md.extend(ci_links or ["_CI links not available locally._"])
    md.extend(
        [
            "",
            "## Changelog (`CHANGELOG.md`)",
            "",
            _changelog_section(version),
            "",
            "## Play next steps",
            "",
            "1. Owner **explicit yes** before any Play dispatch.",
            "2. Upload this exact AAB to **internal** (`play-upload.yml`, mode upload).",
            "3. QA on internal over the production install (no uninstall).",
            "4. Promote or production upload at staged fraction per `docs/RELEASE.md`.",
            "",
        ]
    )
    args.out.write_text("\n".join(md), encoding="utf-8")
    print(f"Wrote {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())