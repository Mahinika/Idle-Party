#!/usr/bin/env python3
"""Fold changelog.d/*.md fragments into CHANGELOG.md under [Unreleased].

Usage: python3 tool/changelog_assemble.py [--check]

--check exits 1 when fragments are waiting (used by release preflight).
Otherwise each fragment's text is inserted at the top of the [Unreleased]
list, oldest first (by the commit that added it), so the newest ends up on
top, and the fragment file is deleted.
"""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FRAG_DIR = ROOT / "changelog.d"
CHANGELOG = ROOT / "CHANGELOG.md"
HEADING = "## [Unreleased]"


def fragments() -> list[Path]:
    if not FRAG_DIR.is_dir():
        return []
    return [
        p
        for p in FRAG_DIR.glob("*.md")
        if p.name.lower() != "readme.md" and p.read_text(encoding="utf-8").strip()
    ]


def added_at(path: Path) -> int:
    try:
        out = subprocess.run(
            ["git", "log", "--diff-filter=A", "--format=%ct", "-1", "--", str(path)],
            cwd=ROOT,
            capture_output=True,
            text=True,
            check=False,
        ).stdout.strip()
        return int(out) if out else 2**62
    except (OSError, ValueError):
        return 2**62


def main(argv: list[str]) -> int:
    frags = fragments()
    if "--check" in argv:
        if frags:
            names = ", ".join(sorted(p.name for p in frags))
            print(f"changelog.d has fragments not yet in CHANGELOG.md: {names}")
            return 1
        return 0
    if not frags:
        print("No changelog fragments.")
        return 0
    frags.sort(key=lambda p: (added_at(p), p.name))
    text = CHANGELOG.read_text(encoding="utf-8")
    idx = text.find(HEADING)
    if idx < 0:
        print(f"CHANGELOG.md has no '{HEADING}' heading.", file=sys.stderr)
        return 1
    insert_at = idx + len(HEADING)
    if text[insert_at:].startswith("\n\n"):
        insert_at += 2
    elif text[insert_at:].startswith("\n"):
        insert_at += 1
    # Oldest first, each prepended, so the newest fragment ends up on top.
    block = ""
    for p in frags:
        block = p.read_text(encoding="utf-8").strip() + "\n" + block
    text = text[:insert_at] + block + text[insert_at:]
    CHANGELOG.write_text(text, encoding="utf-8")
    for p in frags:
        p.unlink()
    print(f"Folded {len(frags)} fragment(s) into CHANGELOG.md.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
