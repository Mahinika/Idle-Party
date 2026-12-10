"""Snap PNG art to the Idle Party palette (tool/idle_palette.py).

Offline only: the game ships the snapped PNGs, so nothing changes at run
time. Each opaque pixel moves to the nearest palette colour in OKLab
(perceptual distance). Alpha is kept as is. Pixels that are fully clear stay
untouched.

  python3 tool/palette_snap.py PATH [PATH ...]        # rewrite in place
  python3 tool/palette_snap.py --check PATH [...]     # exit 1 if off-palette
  python3 tool/palette_snap.py --zones sandy hell     # dungeon tiles + props

Optional --prefer RAMP (blue/red/green) pulls near-grey colours toward that
zone's ramp so a crypt reads green and a lava hall reads red.
"""
from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from idle_palette import BY_NAME, COLORS  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent

RAMPS = {
    "red": ("wine", "rust", "blood", "ember", "flame"),
    "green": ("deepmoss", "moss", "fern", "leaf", "sage"),
    "blue": ("abyss", "navy", "deep", "sky", "ice"),
    # Not a zone tone: only leans sand and wood toward the LPC browns.
    "brown": ("bark", "wood", "leather", "skin"),
}
ZONE_TONES = ("red", "green", "blue")
VIOLET = ("plum", "lilac")


def _lin(c: float) -> float:
    c /= 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def oklab(rgb: tuple[int, int, int]) -> tuple[float, float, float]:
    r, g, b = (_lin(v) for v in rgb)
    l_ = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b
    m_ = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b
    s_ = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b
    l_, m_, s_ = (math.copysign(abs(v) ** (1 / 3), v) for v in (l_, m_, s_))
    return (
        0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
        1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
        0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_,
    )


_LAB = [oklab(c) for c in COLORS]
_PALETTE_SET = set(COLORS)


def _banned(prefer: str | None) -> set[tuple[int, int, int]]:
    """A themed zone never borrows another zone's ramp or the violet."""
    if prefer not in ZONE_TONES:
        return set()
    names = [n for r in ZONE_TONES if r != prefer for n in RAMPS[r]]
    return {BY_NAME[n] for n in (*names, *VIOLET)}


def ranked(rgb: tuple[int, int, int], prefer: str | None = None):
    """Palette colours, nearest first."""
    L, a, b = oklab(rgb)
    scored = []
    favoured = {BY_NAME[n] for n in RAMPS.get(prefer or "", ())}
    banned = _banned(prefer)
    for col, (L2, a2, b2) in zip(COLORS, _LAB):
        if col in banned:
            continue
        # Lightness weighs a bit more so shading steps survive.
        d = 2.0 * (L - L2) ** 2 + (a - a2) ** 2 + (b - b2) ** 2
        if col in favoured:
            d *= 0.4
        scored.append((d, col))
    scored.sort()
    return [c for _, c in scored]


def nearest(rgb: tuple[int, int, int], prefer: str | None = None):
    if rgb in _PALETTE_SET:
        return rgb
    return ranked(rgb, prefer)[0]


def _ramp_of(col):
    for name, rgb_ in BY_NAME.items():
        if rgb_ == col:
            return name
    return None


# Dark to light, in palette order. Used to step a shade up one rung.
_LADDERS = (
    ("ink", "night", "stone", "slate", "ash", "parchment"),
    ("bark", "wood", "leather", "skin"),
    ("brass", "gold", "glow"),
    ("plum", "lilac"),
    *(RAMPS[r] for r in ("red", "green", "blue")),
)


def _step_up(col, prefer: str | None):
    name = _ramp_of(col)
    banned = _banned(prefer)
    for ladder in _LADDERS:
        if name in ladder:
            i = ladder.index(name)
            if i + 1 < len(ladder):
                nxt = BY_NAME[ladder[i + 1]]
                return None if nxt in banned else nxt
    return None


def plan(colors, prefer: str | None = None) -> dict:
    """Map an image's colours so visible shading steps stay apart.

    Plain nearest-colour can fold two dark bricks into one. Going from dark
    to light, a colour that is clearly lighter than the one before it but
    lands on the same pick moves one step up that pick's ramp instead.
    """
    out: dict = {}
    anchor_l = None  # lightness of the first colour that took prev_dst
    prev_dst = None
    for col in sorted(set(colors), key=lambda c: oklab(c)[0]):
        if col in _PALETTE_SET:
            out[col] = col
            anchor_l, prev_dst = oklab(col)[0], col
            continue
        picks = ranked(col, prefer)
        choice = picks[0]
        src_l = oklab(col)[0]
        if (
            prev_dst is not None
            and choice == prev_dst
            and src_l - anchor_l > 0.025
        ):
            choice = _step_up(prev_dst, prefer) or choice
        out[col] = choice
        if choice != prev_dst:
            anchor_l = src_l
        prev_dst = choice
    return out


def snap_image(im: Image.Image, prefer: str | None = None) -> Image.Image:
    src = im.convert("RGBA")
    out = src.copy()
    px = out.load()
    w, h = out.size
    seen = {px[x, y][:3] for y in range(h) for x in range(w) if px[x, y][3]}
    cache = plan(seen, prefer)
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            px[x, y] = (*cache[(r, g, b)], a)
    return out


def off_palette(path: Path) -> int:
    im = Image.open(path).convert("RGBA")
    return sum(
        1 for r, g, b, a in im.getdata() if a and (r, g, b) not in _PALETTE_SET
    )


ZONE_PREFER = {
    "sandy": "brown",
    "crystal": "blue",
    "hell": "red",
    "dead": "green",
}


def zone_files(zone: str) -> list[Path]:
    base = ROOT / "assets" / "custom" / "dungeon" / zone
    return sorted((base / "tiles").glob("*.png")) + sorted(
        (base / "props").glob("*.png")
    )


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("paths", nargs="*")
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--zones", nargs="*", default=[])
    ap.add_argument("--prefer", choices=sorted(RAMPS))
    ap.add_argument("--out", help="write snapped copies here instead")
    args = ap.parse_args(argv)

    jobs: list[tuple[Path, str | None]] = [
        (Path(p), args.prefer) for p in args.paths
    ]
    for z in args.zones:
        jobs += [(p, ZONE_PREFER.get(z)) for p in zone_files(z)]

    bad = 0
    for path, prefer in jobs:
        if args.check:
            n = off_palette(path)
            if n:
                print(f"{path}: {n} off-palette pixels")
                bad += 1
            continue
        out = snap_image(Image.open(path), prefer)
        dest = Path(args.out) / path.name if args.out else path
        dest.parent.mkdir(parents=True, exist_ok=True)
        out.save(dest, optimize=True)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
