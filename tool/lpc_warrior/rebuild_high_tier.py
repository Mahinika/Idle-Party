#!/usr/bin/env python3
"""Rebuild only high-tier LPC warrior frames into shipped assets."""
from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROTO = ROOT / "tool/lpc_warrior/prototype"
SHIPPED = ROOT / "assets/custom/char/warrior/lpc/frames"
ULPC_SS = ROOT / "tool/lpc_warrior/vendor/ulpc/spritesheets"
ULPC_DEF = ROOT / "tool/lpc_warrior/vendor/ulpc/sheet_definitions"


def main() -> None:
    if not ULPC_SS.is_dir():
        raise SystemExit(f"Missing ULPC spritesheets at {ULPC_SS}")
    os.environ["LPC_SPRITESHEETS"] = str(ULPC_SS)
    os.environ["LPC_SHEET_DEF"] = str(ULPC_DEF)
    sys.path.insert(0, str(PROTO))
    os.chdir(PROTO)
    import build as bp
    import lpclib

    lpclib.SS = ULPC_SS
    tier = "high"
    A = bp.anims(tier)
    count = 0
    for anim, seq in A.items():
        for i, (spec, _ms) in enumerate(seq):
            img = bp.render(tier, spec)
            dest = SHIPPED / f"{tier}_{anim}_{i}.png"
            if dest.is_symlink():
                dest.unlink()
            img.save(dest)
            count += 1
    print(f"Wrote {count} high-tier frames to {SHIPPED}")
    subprocess.check_call([sys.executable, str(PROTO / "credits.py")], cwd=PROTO)
    subprocess.check_call(
        [sys.executable, str(ROOT / "tool/lpc_warrior/patch_body_head_credits.py")]
    )
    subprocess.check_call(
        [sys.executable, str(ROOT / "tool/lpc_warrior/filter_part_links.py")]
    )
    subprocess.check_call(
        [sys.executable, str(ROOT / "tool/lpc_warrior/build_shipped_credits.py")]
    )
    subprocess.check_call(
        [sys.executable, str(ROOT / "tool/lpc_warrior/filter_part_links.py")]
    )
    subprocess.check_call(
        [sys.executable, str(ROOT / "tool/lpc_warrior/lighten_high_tier.py")]
    )


if __name__ == "__main__":
    main()