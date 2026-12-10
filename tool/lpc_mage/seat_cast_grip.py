#!/usr/bin/env python3
"""Seat the mage ready-pose staff into the Ball cast.

LPC spellcast lays the staff across the hood. The ready pose already holds
it in the right hand (image right, vertical). This copies that staff onto
the spellcast frames and puts the grip in the raised right hand, beside the
hood, when that hand is out. Otherwise the staff stays on the ready grip.

Idle, walk, dodge, hurt, and death are not touched. The none tier has no
staff. Healer, rogue, and warrior frames are not read.
"""
from __future__ import annotations

from PIL import Image

# Cast sparks painted at the outstretched hands. The staff tip brings its own.
_ORB = {(0xE1, 0xF5, 0xFF), (0x50, 0x96, 0xE6), (0x96, 0xD2, 0xFF)}
_OUTLINE = (0x20, 0x16, 0x12)
_SPELLCAST_STEMS = ("attack", "block", "parry")


def _rgb(p):
    return p[:3]


def _warm(p) -> bool:
    r, g, b, a = p
    return a > 180 and r > 80 and r > b + 30 and b < 160 and r + 20 > g


def _dark_wood(p) -> bool:
    r, g, b, a = p
    return a > 180 and r > 25 and r > g and r > b + 8 and b < 40 and g < 90


def _skin(p) -> bool:
    r, g, b, a = p
    # Face and hands: lighter than the wood shaft, not the gold highlight.
    return (
        a > 180
        and r > 140
        and g > 80
        and b > 50
        and r > b
        and r - b < 120
        and g > b
    )


def _staff_layer(idle: Image.Image) -> tuple[Image.Image, tuple[int, int]]:
    """Ready staff, and the pixel on the shaft the right hand closes on."""
    im = idle.convert("RGBA")
    px = im.load()
    w, h = im.size
    counts: dict[int, int] = {}
    for y in range(50, h - 2):
        for x in range(70, w):
            if _warm(px[x, y]):
                counts[x] = counts.get(x, 0) + 1
    if not counts:
        raise RuntimeError("mage idle has no right-hand staff")
    shaft = max(counts, key=counts.get)
    ys = [
        y
        for y in range(50, h)
        for x in range(shaft - 1, shaft + 2)
        if 0 <= x < w and _warm(px[x, y])
    ]
    top, bot = min(ys), max(ys)
    pts: set[tuple[int, int]] = set()
    for y in range(top, bot + 1):
        x0 = shaft - 4 if y < top + 5 else shaft - 2
        x1 = shaft + 4 if y < top + 5 else shaft + 2
        for x in range(x0, x1 + 1):
            if 0 <= x < w and (_warm(px[x, y]) or _dark_wood(px[x, y])):
                pts.add((x, y))
    for y in range(max(0, top - 8), top + 5):
        for x in range(shaft - 6, shaft + 5):
            if 0 <= x < w and 0 <= y < h and px[x, y][3] and _rgb(px[x, y]) in _ORB:
                pts.add((x, y))
    extra: set[tuple[int, int]] = set()
    for x, y in pts:
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                nx, ny = x + dx, y + dy
                if (nx, ny) in pts or not (0 <= nx < w and 0 <= ny < h):
                    continue
                if px[nx, ny][3] and _rgb(px[nx, ny]) == _OUTLINE:
                    extra.add((nx, ny))
    pts |= extra
    staff = Image.new("RGBA", im.size, (0, 0, 0, 0))
    sp = staff.load()
    for x, y in pts:
        sp[x, y] = px[x, y]
    # The fist closes a few pixels below the head of the staff.
    grip = (shaft, min(bot, top + 6))
    return staff, grip


def _raised_right_hand(frame: Image.Image) -> tuple[int, int] | None:
    """Fingertip of the image-right hand once it leaves the sleeve."""
    px = frame.load()
    w, h = frame.size
    best: tuple[int, int] | None = None
    for y in range(44, 78):
        for x in range(78, w):
            if px[x, y][3] and _skin(px[x, y]):
                if best is None or x > best[0] or (x == best[0] and y < best[1]):
                    best = (x, y)
    return best


def _strip_hand_sparks(frame: Image.Image) -> Image.Image:
    """Drop the sparks on the outstretched hands. The staff tip keeps its own."""
    im = frame.convert("RGBA").copy()
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            if px[x, y][3] and _rgb(px[x, y]) in _ORB and (x < 52 or x > 78):
                px[x, y] = (0, 0, 0, 0)
    for y in range(h):
        for x in range(w):
            if not (px[x, y][3] and _rgb(px[x, y]) == _OUTLINE):
                continue
            held = False
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    nx, ny = x + dx, y + dy
                    if not (0 <= nx < w and 0 <= ny < h):
                        continue
                    if px[nx, ny][3] and _rgb(px[nx, ny]) != _OUTLINE:
                        held = True
            if not held:
                px[x, y] = (0, 0, 0, 0)
    return im


def seat_spellcast(frame: Image.Image, idle: Image.Image) -> Image.Image:
    """One spellcast frame with the ready staff in the right hand."""
    staff, grip = _staff_layer(idle)
    base = _strip_hand_sparks(frame)
    hand = _raised_right_hand(base)
    if hand is None:
        dx = dy = 0
    else:
        # Overlap the shaft with the fingers so the hand reads as the grip.
        dx = (hand[0] - 2) - grip[0]
        dy = hand[1] - grip[1]
    out = base.copy()
    out.alpha_composite(staff, (dx, dy))
    return out


def seat_shipped(root) -> int:
    """Patch shipped low/high spellcast PNGs in place. Returns files written."""
    from pathlib import Path

    root = Path(root)
    written = 0
    for tier in ("low", "high"):
        idle = Image.open(root / f"{tier}_idle_0.png")
        for stem in _SPELLCAST_STEMS:
            paths = sorted(root.glob(f"{tier}_{stem}_*.png"))
            frames = [Image.open(p) for p in paths]
            seated = [seat_spellcast(im, idle) for im in frames]
            for path, im in zip(paths, seated):
                im.save(path)
                written += 1
    return written


def seat_tier_frames(frames: dict[str, list[Image.Image]]) -> None:
    """Replace attack/block/parry in [frames] using that tier's idle staff."""
    idle = frames["idle"][0]
    _staff_layer(idle)  # fail loud if this tier has no staff
    for stem in _SPELLCAST_STEMS:
        frames[stem] = [seat_spellcast(im, idle) for im in frames[stem]]


if __name__ == "__main__":
    from pathlib import Path

    here = Path(__file__).resolve()
    frames = here.parents[2] / "assets/custom/char/mage/lpc/frames"
    n = seat_shipped(frames)
    print(f"seated {n} mage spellcast frames in {frames}")
