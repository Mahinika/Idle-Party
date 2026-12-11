#!/usr/bin/env python3
"""Build restyled LPC mage frames (prototype, debug-only in the game).

Same pipeline as the LPC warrior (tool/lpc_warrior/prototype): stack ULPC
layers per tier, recolour each layer by material onto Idle Party ramps,
add the warm outline + rim light, snap to one palette.

Only parts that the ULPC sheet definitions offer under OGA-BY 3.0, CC-BY
or CC0 are used, and no part credited to bigbeargames or Napsio. The
classic wizard hat and robe are CC-BY-SA/GPL only and are left out.

    LPC_SPRITESHEETS=tool/lpc_warrior/vendor/ulpc/spritesheets \
        python3 tool/lpc_mage/build.py [--out DIR] [--preview DIR]
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tool/lpc_warrior/prototype"))
import os  # noqa: E402
os.environ.setdefault("LPC_SPRITESHEETS", str(ROOT / "tool/lpc_warrior/vendor/ulpc/spritesheets"))
import lpclib  # noqa: E402
import restyle  # noqa: E402
from lpclib import load, cell_of, ROW  # noqa: E402
sys.path.insert(0, str(ROOT / "tool/lpc_mage"))
from seat_cast_grip import seat_tier_frames  # noqa: E402

DIR = "front"
TIERS = ["none", "low", "high"]

# Mage ramps (dark -> light), picked from assets/custom/char/mage/_src.
MAGE_RAMPS = {
    "robe": [(13, 22, 61), (23, 40, 92), (32, 58, 118), (40, 71, 136), (62, 98, 168), (98, 136, 198)],
    "robe_dark": [(12, 14, 40), (19, 28, 72), (26, 46, 101), (34, 61, 121), (48, 82, 148)],
    "violet": [(25, 4, 47), (48, 18, 84), (72, 34, 116), (100, 51, 146), (134, 86, 184)],
    "gold": [(76, 43, 20), (131, 82, 34), (186, 132, 62), (226, 176, 100), (254, 207, 135)],
    "hair_dark": [(16, 13, 17), (25, 21, 26), (34, 29, 34), (48, 40, 46), (66, 56, 64)],
    "orb": [(40, 90, 170), (80, 150, 230), (150, 210, 255), (225, 245, 255)],
}
restyle.RAMPS.update(MAGE_RAMPS)
restyle.SUB_WARM.update({"gold": "gold"})


def _sheet(*cands):
    for rel in cands:
        if rel and load(rel) is not None:
            return rel
    return None


def items_for(tier: str, anim: str):
    """(z, material, rel_path) for one LPC anim. Missing anims fall back to walk."""
    out = []

    def add(z, mat, *rels):
        rel = _sheet(*rels)
        if rel:
            out.append((z, mat, rel))

    a = anim
    add(10, "skin", f"body/bodies/male/{a}.png")
    add(100, "skin", f"head/heads/human/male/{a}.png")
    if tier == "none":
        add(20, "cloth_dark", f"legs/pants/male/{a}.png")
        add(15, "leather_dark", f"feet/shoes/basic/male/{a}.png")
        add(35, "cloth_light", f"torso/clothes/longsleeve/longsleeve/male/{a}.png")
        add(120, "hair_dark", f"hair/plain/adult/{a}.png")
        return sorted(out)
    # low + high: robe = longsleeve + plain skirt in the mage blue.
    add(15, "leather_dark", f"feet/shoes/basic/male/{a}.png")
    add(20, "robe_dark", f"legs/pants/male/{a}.png")
    add(35, "robe", f"torso/clothes/longsleeve/longsleeve/male/{a}.png")
    add(40, "robe", f"legs/skirts/plain/male/{a}.png")
    add(3, "violet", f"cape/solid/bg/{a}.png")
    add(85, "violet", f"cape/solid/fg/{a}.png")
    # Spellcast's LPC staff lies across the hood. Both halves stay off that
    # clip; seat_cast_grip copies the ready right-hand staff on afterwards.
    if a != "spellcast":
        add(9, "wood" if tier == "low" else "gold",
            f"weapon/magic/simple/background/{a}/simple.png",
            f"weapon/magic/simple/background/walk/simple.png")
        add(140, "wood" if tier == "low" else "gold",
            f"weapon/magic/simple/foreground/{a}/simple.png",
            f"weapon/magic/simple/foreground/walk/simple.png")
    if tier == "low":
        add(70, "leather", f"torso/waist/belt_robe/male/{a}/white.png",
            "torso/waist/belt_robe/male/walk/white.png")
        add(130, "robe", f"hat/cloth/hood/adult/{a}.png")
    else:
        add(70, "gold", f"torso/waist/belt_robe/male/{a}/white.png",
            "torso/waist/belt_robe/male/walk/white.png")
        add(90, "gold", f"cape/trim/{a}.png")
        add(62, "violet", f"shoulders/mantal/male/{a}.png")
        # The celestial wizard hat credits bigbeargames/Napsio, whom the
        # warrior build already excludes; the high mage keeps a violet hood.
        add(130, "violet", f"hat/cloth/hood/adult/{a}.png")
    return sorted(out)


def _frame_of(rel: str, frame: int) -> Image.Image:
    im = load(rel)
    return cell_of(im, 64, ROW[DIR], frame)


def _shift(im, dx, dy):
    o = Image.new("RGBA", im.size, (0, 0, 0, 0))
    o.paste(im, (dx, dy), im)
    return o


ORB_TIP = {}  # (anim, frame) -> staff tip (x, y) on the 128 canvas, found per frame


def _staff_tip(layer: Image.Image):
    bb = layer.getbbox()
    if not bb:
        return None
    px = layer.load()
    y = bb[1]
    xs = [x for x in range(bb[0], bb[2]) if px[x, y][3]]
    return (sum(xs) // len(xs), y) if xs else None


def render(tier: str, spec: dict) -> Image.Image:
    anim, frame = spec["anim"], spec["frame"]
    can = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    tip = None
    for _z, mat, rel in items_for(tier, anim):
        cell = _frame_of(rel, frame)
        cell = restyle.recolor_layer(cell, mat, rel)
        lay = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        lay.alpha_composite(cell, (32, 32))
        if "weapon/magic" in rel:
            t2 = _staff_tip(lay)
            if t2 and (tip is None or t2[1] < tip[1]):
                tip = t2
        can.alpha_composite(lay)
    can = restyle.outline_and_light(can)
    can = quantize(can)
    fx = spec.get("fx")
    if fx == "cast":
        _cast_glow(can, big=tier == "high")
    elif tier == "high" and tip is not None:
        _orb(can, tip, big=fx == "ward")
    if fx == "ward":
        _ward(can)
    if fx == "flash":
        px = can.load()
        for y in range(128):
            for x in range(128):
                p = px[x, y]
                if p[3]:
                    px[x, y] = (min(255, p[0] + 150), min(255, p[1] + 140), min(255, p[2] + 130), 255)
    can = _shift(can, spec.get("dx", 0), spec.get("dy", 0))
    if fx == "ghost":
        g = can.copy()
        g.putalpha(g.getchannel("A").point(lambda v: int(v * 0.35)))
        base = Image.new("RGBA", can.size, (0, 0, 0, 0))
        base.alpha_composite(_shift(g, -spec.get("dx", 0) + spec.get("ghost_dx", 0), 0))
        base.alpha_composite(can)
        can = base
    return can


def _orb(can, tip, big):
    d = ImageDraw.Draw(can)
    x, y = tip
    ramp = MAGE_RAMPS["orb"]
    r = 3 if big else 2
    d.ellipse((x - r, y - r - 1, x + r, y + r - 1), fill=(*ramp[1], 255), outline=(*restyle.OUTLINE, 255))
    d.point((x - 1, y - 2), fill=(*ramp[3], 255))
    if big:
        for dx, dy in ((-5, -1), (5, -1), (0, -6), (-3, -5), (3, -5)):
            d.point((x + dx, y + dy), fill=(*ramp[2], 255))


def _cast_glow(can, big):
    """Spark at each raised hand (outermost pixels of the upper body)."""
    bb = can.getbbox()
    if not bb:
        return
    px = can.load()
    mid = bb[1] + (bb[3] - bb[1]) // 2
    for x in (bb[0], bb[2] - 1):
        ys = [y for y in range(bb[1], mid) if px[x, y][3]]
        if ys:
            _orb(can, (x, min(ys) - 1), big=big)


def _ward(can):
    """Blue shimmer arc in front of the body: the mage's 'block'."""
    bb = can.getbbox()
    if not bb:
        return
    d = ImageDraw.Draw(can)
    cx = (bb[0] + bb[2]) // 2
    top, bot = bb[1] + 10, bb[3] - 4
    col = (*MAGE_RAMPS["orb"][2], 200)
    d.arc((cx - 22, top, cx + 22, bot), 200, 340, fill=col, width=1)
    d.arc((cx - 20, top + 2, cx + 20, bot - 2), 210, 330, fill=(*MAGE_RAMPS["orb"][3], 150), width=1)


_PAL = None


def quantize(im):
    global _PAL
    if _PAL is None:
        cols = {restyle.OUTLINE}
        for ramp in restyle.RAMPS.values():
            cols.update(ramp)
        _PAL = sorted(cols)
    cache = {}
    out = im.copy()
    po = out.load()
    for y in range(im.height):
        for x in range(im.width):
            p = po[x, y]
            if p[3] == 0:
                continue
            c = p[:3]
            if c not in cache:
                cache[c] = min(_PAL, key=lambda q: 2 * (q[0] - c[0]) ** 2 + 4 * (q[1] - c[1]) ** 2 + 3 * (q[2] - c[2]) ** 2)
            po[x, y] = (*cache[c], 255)
    return out


def S(anim, frame, **kw):
    return dict(anim=anim, frame=frame, **kw)


def anims():
    """Mage clips. Same stems as the warrior so the painter can share code."""
    A = {}
    A["idle"] = [S("idle", 0), S("idle", 1)]
    A["walk"] = [S("walk", f) for f in range(1, 9)]
    A["attack"] = [S("spellcast", f, fx="cast" if f in (4, 5) else None) for f in range(7)]
    A["block"] = [S("spellcast", 1), S("spellcast", 2, fx="ward"), S("spellcast", 3, fx="ward"),
                  S("spellcast", 2, fx="ward"), S("idle", 0)]
    A["parry"] = A["block"]
    A["dodge"] = [S("walk", 2, dx=-3, fx="ghost"), S("walk", 3, dx=-7, fx="ghost"), S("walk", 4, dx=-9),
                  S("walk", 6, dx=-5), S("walk", 8, dx=-2), S("idle", 0)]
    A["hurt"] = [S("hurt", 0, fx="flash"), S("hurt", 1, dx=1), S("hurt", 0), S("idle", 0)]
    A["death"] = [S("hurt", f) for f in range(6)] + [S("hurt", 5)]
    return A


def contact_sheet(frames: dict, path: Path, scale=4):
    order = ["idle", "walk", "attack", "block", "dodge", "hurt", "death"]
    cols = max(len(frames[(t, a)]) for t in TIERS for a in order)
    w, h = 128 * scale, 128 * scale
    sheet = Image.new("RGBA", (cols * w, len(order) * len(TIERS) * h), (58, 48, 40, 255))
    r = 0
    for t in TIERS:
        for a in order:
            for i, im in enumerate(frames[(t, a)]):
                sheet.alpha_composite(im.resize((w, h), Image.NEAREST), (i * w, r * h))
            r += 1
    sheet.save(path)


def main():
    if not lpclib.SS.is_dir():
        raise SystemExit(f"Missing ULPC spritesheets at {lpclib.SS} (set LPC_SPRITESHEETS)")
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(ROOT / "assets/custom/char/mage/lpc/frames"))
    ap.add_argument("--preview", default=None)
    args = ap.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    frames = {}
    for t in TIERS:
        for a, seq in anims().items():
            frames[(t, a)] = [render(t, s) for s in seq]
            for i, im in enumerate(frames[(t, a)]):
                im.save(out / f"{t}_{a}_{i}.png")
        if t != "none":
            tier_frames = {a: frames[(t, a)] for a in anims()}
            seat_tier_frames(tier_frames)
            for a, seq in tier_frames.items():
                frames[(t, a)] = seq
                for i, im in enumerate(seq):
                    im.save(out / f"{t}_{a}_{i}.png")
    print(f"wrote {sum(len(v) for v in frames.values())} frames to {out}")
    if args.preview:
        p = Path(args.preview)
        p.mkdir(parents=True, exist_ok=True)
        contact_sheet(frames, p / "mage_all_frames.png", scale=2)


if __name__ == "__main__":
    main()
