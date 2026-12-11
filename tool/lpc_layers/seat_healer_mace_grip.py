#!/usr/bin/env python3
"""Seat the healer mace into the raised fist on the heal cast.

The healer cast clip is the shipped 7-frame spellcast. Those frames stay.
The mace sheet has no spellcast pose, so the export pastes the ready mace
on the hip while the hands go up empty. This slides that same mace so the
handle sits in the image-right fist. Idle, walk, and the melee swing are
not moved. Staff layers are not read. No new frames are drawn.

Idempotent: a second run sees the handle already on the fist and writes
nothing.
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

# Handle pixel on the idle mace (128 canvas). Bottom of the grip, inside
# the mass, not the head that sticks past the fingers.
_GRIP = (64, 86)
# Healer body ramp, opaque skin only. Outline and the robe are not a fist.
_SKIN = {(206, 160, 115), (163, 110, 70), (222, 185, 142), (121, 80, 44)}


def _is_skin(c) -> bool:
    return c[3] > 180 and c[:3] in _SKIN


def _palm(body: Image.Image) -> tuple[int, int]:
    """Image-right fist, a few pixels in from the fingernail."""
    px = body.load()
    pts = [
        (x, y)
        for y in range(52, 82)
        for x in range(64, 120)
        if _is_skin(px[x, y]) and not (y < 66 and x < 78)
    ]
    if not pts:
        raise RuntimeError("healer cast frame has no image-right hand")
    rx = max(x for x, y in pts)
    tip = [(x, y) for x, y in pts if x >= rx - 1]
    ty = sum(y for _x, y in tip) // len(tip)
    return (rx - 3, ty + 1)


def _canvas(part: dict, strip: Image.Image, fi: int) -> Image.Image:
    w, h = part["w"], part["h"]
    cell = strip.crop((fi * w, 0, (fi + 1) * w, h))
    can = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    if part["present"][fi]:
        can.alpha_composite(cell, (part["x"], part["y"]))
    return can


def _shift(im: Image.Image, dx: int, dy: int) -> Image.Image:
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    if dx or dy:
        out.paste(im, (dx, dy), im)
        return out
    return im


def seat_shipped(root) -> int:
    """Patch healer mace strips in place. Returns files written."""
    root = Path(root)
    manifest_path = root / "layers.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    by_id = {p["id"]: p for p in manifest["parts"]}
    cast = manifest["stems"]["cast"]
    # Grip is checked on the ready mace, which this script never moves.
    idle_part = by_id["mace_gold.1"]
    idle_strip = Image.open(root / idle_part["file"]).convert("RGBA")
    idle = _canvas(idle_part, idle_strip, 0)
    gx, gy = _GRIP
    if idle.load()[gx, gy][3] < 200:
        raise RuntimeError(f"idle mace has no handle at {_GRIP}")
    idle_box = idle.getbbox()

    # Same shift for iron and gold: they are one shape.
    shifts = {}
    for fi in cast:
        palm = _palm(_canvas(by_id["body.0"], Image.open(root / "body_0.png").convert("RGBA"), fi))
        # Where the idle handle sits on this frame today (bbox tracks a pure slide).
        cur = _canvas(idle_part, idle_strip, fi).getbbox()
        have = (cur[0] - idle_box[0], cur[1] - idle_box[1])
        want = (palm[0] - gx, palm[1] - gy)
        shifts[fi] = (want[0] - have[0], want[1] - have[1])
    if all(dx == 0 and dy == 0 for dx, dy in shifts.values()):
        return 0

    written = 0
    for vid in ("mace_gold", "mace_iron"):
        part = by_id[f"{vid}.1"]
        if part["z"] < 50:
            raise RuntimeError(f"{part['id']} is not the front mace")
        strip = Image.open(root / part["file"]).convert("RGBA")
        frames = []
        for fi in range(len(part["present"])):
            can = _canvas(part, strip, fi)
            if fi in shifts:
                dx, dy = shifts[fi]
                can = _shift(can, dx, dy)
            frames.append(can)
        boxes = [im.getbbox() for im in frames if im.getbbox()]
        x0 = min(b[0] for b in boxes)
        y0 = min(b[1] for b in boxes)
        x1 = max(b[2] for b in boxes)
        y1 = max(b[3] for b in boxes)
        w, h = x1 - x0, y1 - y0
        out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
        for fi, im in enumerate(frames):
            if not im.getbbox():
                continue
            out.alpha_composite(im.crop((x0, y0, x1, y1)), (fi * w, 0))
        out.save(root / part["file"], optimize=True)
        part["x"], part["y"], part["w"], part["h"] = x0, y0, w, h
        written += 1
    manifest_path.write_text(
        json.dumps(manifest, separators=(",", ":")),
        encoding="utf-8",
    )
    # The handle has to cross the outstretched fist (cast frame 4).
    seated = _canvas(by_id["mace_gold.1"], Image.open(root / by_id["mace_gold.1"]["file"]).convert("RGBA"), cast[4])
    hand = _canvas(by_id["body.0"], Image.open(root / "body_0.png").convert("RGBA"), cast[4])
    sp, hp = seated.load(), hand.load()
    near = 0
    for y in range(128):
        for x in range(128):
            if sp[x, y][3] < 200:
                continue
            for ox in range(-1, 2):
                for oy in range(-1, 2):
                    nx, ny = x + ox, y + oy
                    if 0 <= nx < 128 and 0 <= ny < 128 and _is_skin(hp[nx, ny]) and nx > 78:
                        near += 1
                        break
    if near < 40:
        raise RuntimeError(f"mace does not cross the raised fist ({near} px)")
    return written


if __name__ == "__main__":
    here = Path(__file__).resolve()
    layers = here.parents[2] / "assets/custom/char/healer/lpc/layers"
    n = seat_shipped(layers)
    print(f"seated healer mace on {n} strips in {layers}")
