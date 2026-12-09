#!/usr/bin/env python3
"""Crop LPC doll/tank regions from logged rects; pixel-diff self-check."""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path

from PIL import Image

ART = Path(
    os.environ.get('LPC_ARTIFACT_DIR')
    or Path(__file__).resolve().parents[2] / 'build' / 'lpc_artifacts'
)
RECTS = ART / 'lpc_capture_rects.json'
MIN_TANK_DIFF = 500


def load_rects() -> dict[str, dict[str, float]]:
    if not RECTS.exists():
        print(f'missing {RECTS}', file=sys.stderr)
        return {}
    return json.loads(RECTS.read_text(encoding='utf-8'))


def crop_logged(full: Image.Image, name: str, rects: dict) -> Image.Image:
    r = rects.get(name)
    if not r:
        raise KeyError(name)
    box = (
        int(r['left']),
        int(r['top']),
        int(r['left'] + r['width']),
        int(r['top'] + r['height']),
    )
    return full.crop(box)


def nn4x(img: Image.Image) -> Image.Image:
    return img.resize((img.width * 4, img.height * 4), Image.Resampling.NEAREST)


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


def crop_diff(
    full_a: Path,
    full_b: Path,
    rect_name: str,
    rects: dict,
    label: str,
    lines: list[str],
) -> bool:
    ia = Image.open(full_a).convert('RGBA')
    ib = Image.open(full_b).convert('RGBA')
    try:
        ca = crop_logged(ia, rect_name, rects)
        cb = crop_logged(ib, rect_name, rects)
    except KeyError as e:
        print(f'missing rect {e}', file=sys.stderr)
        ia.close()
        ib.close()
        return True
    d = diff_pixels(ca, cb)
    lines.append(f'{label}: {d}')
    ia.close()
    ib.close()
    if d < MIN_TANK_DIFF:
        print(f'FAIL {label}: {d} < {MIN_TANK_DIFF}', file=sys.stderr)
        return True
    return False


def main() -> int:
    rects = load_rects()
    lines: list[str] = []
    fail = False

    for stem in ('none', 'low', 'high'):
        hub = ART / f'lpc_{stem}_hub.png'
        if not hub.exists():
            continue
        img = Image.open(hub).convert('RGBA')
        try:
            doll = nn4x(crop_logged(img, f'lpc_{stem}_hub_doll', rects))
            doll.save(ART / f'lpc_{stem}_hub_tank_4x.png')
        except KeyError as e:
            print(f'hub crop missing {e}', file=sys.stderr)
            fail = True
        img.close()

    for stem in ('none', 'low', 'high', 'flag_off'):
        fight = ART / f'lpc_{stem}_fight.png'
        if not fight.exists():
            print(f'missing {fight}', file=sys.stderr)
            return 1
        img = Image.open(fight).convert('RGBA')
        key = f'lpc_{stem}_fight_tank' if stem != 'flag_off' else 'lpc_flag_off_fight_tank'
        try:
            tank = nn4x(crop_logged(img, key, rects))
            tank.save(ART / f'lpc_{stem}_fight_tank_4x.png')
        except KeyError as e:
            print(f'fight crop missing {e}', file=sys.stderr)
            fail = True
        img.close()

    hub_pairs = [
        ('lpc_none_hub.png', 'lpc_low_hub.png', 'lpc_none_hub_doll', 'hub doll none vs low'),
        ('lpc_low_hub.png', 'lpc_high_hub.png', 'lpc_low_hub_doll', 'hub doll low vs high'),
        ('lpc_none_hub.png', 'lpc_high_hub.png', 'lpc_none_hub_doll', 'hub doll none vs high'),
    ]
    for a, b, rect, label in hub_pairs:
        if (ART / a).exists() and (ART / b).exists():
            fail |= crop_diff(ART / a, ART / b, rect, rects, label, lines)

    fight_pairs = [
        ('lpc_none_fight.png', 'lpc_low_fight.png', 'lpc_none_fight_tank', 'fight tank none vs low'),
        ('lpc_low_fight.png', 'lpc_high_fight.png', 'lpc_low_fight_tank', 'fight tank low vs high'),
        ('lpc_none_fight.png', 'lpc_high_fight.png', 'lpc_none_fight_tank', 'fight tank none vs high'),
        (
            'lpc_high_fight.png',
            'lpc_flag_off_fight.png',
            'lpc_high_fight_tank',
            'fight tank high vs flag-off',
        ),
    ]
    for a, b, rect, label in fight_pairs:
        fail |= crop_diff(ART / a, ART / b, rect, rects, label, lines)

    for a, b, label in [
        ('lpc_none_fight_tank_4x.png', 'lpc_high_fight_tank_4x.png', '4x fight none vs high'),
        ('lpc_high_fight_tank_4x.png', 'lpc_flag_off_fight_tank_4x.png', '4x fight high vs flag-off'),
        ('lpc_none_hub_tank_4x.png', 'lpc_high_hub_tank_4x.png', '4x hub none vs high'),
    ]:
        if (ART / a).exists() and (ART / b).exists():
            ia = Image.open(ART / a).convert('RGBA')
            ib = Image.open(ART / b).convert('RGBA')
            d = diff_pixels(ia, ib)
            lines.append(f'{label}: {d}')
            if d < MIN_TANK_DIFF:
                fail = True
                print(f'FAIL {label}: {d} < {MIN_TANK_DIFF}', file=sys.stderr)
            ia.close()
            ib.close()

    def stitch_row(names: list[str], out_name: str) -> None:
        imgs = []
        for n in names:
            p = ART / n
            if not p.exists():
                return
            imgs.append(Image.open(p).convert('RGBA'))
        if len(imgs) != len(names):
            for im in imgs:
                im.close()
            return
        h = max(im.height for im in imgs)
        w = sum(im.width for im in imgs)
        sheet = Image.new('RGBA', (w, h), (32, 24, 20, 255))
        x = 0
        for im in imgs:
            sheet.alpha_composite(im, (x, (h - im.height) // 2))
            x += im.width
            im.close()
        sheet.save(ART / out_name)
        sheet.close()

    stitch_row(
        ['lpc_none_fight.png', 'lpc_low_fight.png', 'lpc_high_fight.png'],
        'lpc_fight_none_low_high_row.png',
    )
    stitch_row(
        ['lpc_none_hub.png', 'lpc_low_hub.png', 'lpc_high_hub.png'],
        'lpc_hub_none_low_high_row.png',
    )

    frames = Path('assets/custom/char/warrior/lpc/frames')
    nbytes = sum(p.stat().st_size for p in frames.glob('*.png'))
    lines.append(f'LPC frames on disk: {nbytes} bytes (~{nbytes / (1024 * 1024):.2f} MiB)')
    (ART / 'lpc_pixel_diff_report.txt').write_text('\n'.join(lines) + '\n', encoding='utf-8')
    print((ART / 'lpc_pixel_diff_report.txt').read_text())
    return 1 if fail else 0


if __name__ == '__main__':
    raise SystemExit(main())