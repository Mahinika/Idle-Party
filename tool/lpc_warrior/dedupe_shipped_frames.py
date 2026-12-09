#!/usr/bin/env python3
"""Replace byte-identical LPC frame PNGs with symlinks to one canonical file.

Do not run before shipping: git symlinks break Windows checkouts (they become
text stubs and the frame fails to decode). The shipped frames are real files.
"""
from __future__ import annotations

import hashlib
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FRAMES = ROOT / "assets/custom/char/warrior/lpc/frames"


def main() -> None:
    raise SystemExit('Refusing: symlinked frames break Windows builds; keep real files.')
    by_hash: dict[tuple[str, str], list[Path]] = {}
    for path in sorted(FRAMES.glob("*.png")):
        tier = path.name.split("_", 1)[0]
        h = hashlib.sha256(path.read_bytes()).hexdigest()
        by_hash.setdefault((h, tier), []).append(path)

    groups = [g for g in by_hash.values() if len(g) > 1]
    linked = 0
    for group in groups:
        keep = sorted(group, key=lambda p: p.name)[0]
        for dup in group:
            if dup == keep:
                continue
            if dup.is_symlink():
                dup.unlink()
            elif dup.exists():
                dup.unlink()
            os.symlink(keep.name, dup)
            linked += 1
    print(f"Duplicate groups: {len(groups)}; symlinks created: {linked}")
    print(f"PNG entries: {len(list(FRAMES.glob('*.png')))}")


if __name__ == "__main__":
    main()