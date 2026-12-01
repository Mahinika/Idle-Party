#!/usr/bin/env python3
"""Crop fight tanks (4x NN) and write pixel-diff report for LPC PR artifacts."""

from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ART = Path('/opt/cursor/artifacts')
MIN_TANK_DIFF = 500


def crop_tank(full: Image.Image) -> Image.Image:
    """Crop the pinned Aegis tile on A56 fight goldens (1080×2340)."""
    w, h = full.size
    # Fractions tuned on pinned fight captures (tank body, not party strip).
    x0, y0, x1, y1 = (0.065, 0.345, 0.155, 0.415)
    box = (int(w * x0), int(h * y0), int(w * x1), int(h * y1))
    crop = full.crop(box)
    return crop.resize((crop.width * 4, crop.height * 4), Image.Resampling.NEAREST)


def diff_pixels(a: Image.Image, b: Image.Image) -> int:
    if a.size != b.size:
        b = b.resize(a.size, Image.Resampling.NEAREST)
    pa = a.convert('RGBA').tobytes()
    pb = b.convert('RGBA').tobytes()
    n = min(len(pa), len(pb)) // 4
    d = 0
    for i in range(n):
        o = i * 4
        if pa[o : o + 4] != pb[o : o + 4]:
            d += 1
    return d


def main() -> int:
    lines: list[str] = []
    for stem in ('none', 'low', 'high'):
        hub = ART / f'lpc_{stem}_hub.png'
        if hub.exists():
            img = Image.open(hub).convert('RGBA')
            w, h = img.size
            box = (int(w * 0.48), int(h * 0.46), int(w * 0.60), int(h * 0.53))
            doll = img.crop(box)
            doll = doll.resize((doll.width * 4, doll.height * 4), Image.Resampling.NEAREST)
            doll.save(ART / f'lpc_{stem}_hub_tank_4x.png')
            img.close()
    for stem in ('none', 'low', 'high', 'flag_off'):
        fight = ART / f'lpc_{stem}_fight.png'
        if not fight.exists():
            print(f'missing {fight}', file=sys.stderr)
            return 1
        img = Image.open(fight).convert('RGBA')
        tank = crop_tank(img)
        out = ART / f'lpc_{stem}_fight_tank_4x.png'
        tank.save(out)
        img.close()

    pairs = [
        ('lpc_none_fight_tank_4x.png', 'lpc_low_fight_tank_4x.png', 'tank none vs low'),
        ('lpc_low_fight_tank_4x.png', 'lpc_high_fight_tank_4x.png', 'tank low vs high'),
        ('lpc_none_fight_tank_4x.png', 'lpc_high_fight_tank_4x.png', 'tank none vs high'),
        ('lpc_high_fight_tank_4x.png', 'lpc_flag_off_fight_tank_4x.png', 'tank high vs flag-off'),
    ]
    fail = False
    for a, b, label in pairs:
        ia = Image.open(ART / a).convert('RGBA')
        ib = Image.open(ART / b).convert('RGBA')
        d = diff_pixels(ia, ib)
        lines.append(f'{label}: {d}')
        if d < MIN_TANK_DIFF:
            fail = True
            print(f'FAIL {label}: {d} < {MIN_TANK_DIFF}', file=sys.stderr)
        ia.close()
        ib.close()

    for fa, fb, label in [
        ('lpc_none_fight.png', 'lpc_high_fight.png', 'full none vs high fight'),
        ('lpc_flag_off_fight.png', 'lpc_high_fight.png', 'full flag_off vs high fight'),
        ('lpc_low_hub.png', 'lpc_high_hub.png', 'full low vs high hub'),
        ('lpc_none_hub.png', 'lpc_high_hub.png', 'full none vs high hub'),
    ]:
        ia = Image.open(ART / fa).convert('RGBA')
        ib = Image.open(ART / fb).convert('RGBA')
        lines.append(f'{label}: {diff_pixels(ia, ib)}')
        ia.close()
        ib.close()

    frames = Path('assets/custom/char/warrior/lpc/frames')
    nbytes = sum(p.stat().st_size for p in frames.glob('*.png'))
    lines.append(f'LPC frames on disk: {nbytes} bytes (~{nbytes / (1024 * 1024):.2f} MiB)')
    (ART / 'lpc_pixel_diff_report.txt').write_text('\n'.join(lines) + '\n', encoding='utf-8')
    print((ART / 'lpc_pixel_diff_report.txt').read_text())
    return 1 if fail else 0


if __name__ == '__main__':
    raise SystemExit(main())