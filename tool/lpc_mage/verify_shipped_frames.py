#!/usr/bin/env python3
"""Verify shipped mage LPC tier frames match tool/lpc_mage/build.py stems.

Exit 0 when assets/custom/char/mage/lpc/frames has the expected PNG set.
Does not need ULPC vendor spritesheets (reads disk only).
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FRAMES = ROOT / "assets/custom/char/mage/lpc/frames"
TIERS = ("none", "low", "high")

# Keep in sync with lib/visual/lpc/lpc_frame_catalog.dart (_mageFrameCounts).
STEM_COUNTS = {
    "idle": 2,
    "walk": 8,
    "attack": 7,
    "block": 5,
    "dodge": 6,
    "parry": 5,
    "hurt": 4,
    "death": 7,
}


def main() -> int:
    if not FRAMES.is_dir():
        print(f"missing {FRAMES}", file=sys.stderr)
        return 1
    found: dict[tuple[str, str], set[int]] = {}
    for path in FRAMES.glob("*.png"):
        m = re.match(r"(none|low|high)_(\w+)_(\d+)\.png$", path.name)
        if not m:
            print(f"unexpected filename {path.name}", file=sys.stderr)
            return 1
        found.setdefault((m.group(1), m.group(2)), set()).add(int(m.group(3)))
    expected_total = sum(STEM_COUNTS.values()) * len(TIERS)
    actual_total = sum(len(v) for v in found.values())
    if actual_total != expected_total:
        print(
            f"frame count {actual_total}, expected {expected_total}",
            file=sys.stderr,
        )
        return 1
    for tier in TIERS:
        for stem, count in STEM_COUNTS.items():
            key = (tier, stem)
            indices = found.get(key, set())
            want = set(range(count))
            if indices != want:
                print(
                    f"{tier}_{stem}: have {sorted(indices)}, want {sorted(want)}",
                    file=sys.stderr,
                )
                return 1
    print(f"ok: {expected_total} mage LPC tier frames")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())