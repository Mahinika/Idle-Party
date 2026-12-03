#!/usr/bin/env python3
"""Raise brightness/contrast on high-tier LPC composite frames (plate reads on dark UI)."""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageEnhance

ROOT = Path('assets/custom/char/warrior/lpc/frames')


def adjust(path: Path) -> None:
    img = Image.open(path).convert('RGBA')
    r, g, b, a = img.split()
    rgb = Image.merge('RGB', (r, g, b))
    rgb = ImageEnhance.Brightness(rgb).enhance(1.14)
    rgb = ImageEnhance.Contrast(rgb).enhance(1.18)
    r, g, b = rgb.split()
    out = Image.merge('RGBA', (r, g, b, a))
    out.save(path, optimize=True)


def main() -> None:
    for path in sorted(ROOT.glob('high_*.png')):
        adjust(path)
        print(path.name)


if __name__ == '__main__':
    main()