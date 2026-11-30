#!/usr/bin/env python3
"""Bake clean whole sprites for every warrior pose × tier.

Idle low/high use the aligned source concepts (already complete). Other
poses are dressed by recoloring the posed undertunic to mail/plate and
stamping cleaned helm, pauldrons, cloak, sword and shield — no warped
idle chest pasted onto a different stance. Attack/block start from the
authored source (already a complete figure with sword and shield).
"""

from __future__ import annotations

import json
import math
import sys
from collections import Counter, deque
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
from hero_warrior_art import (
    CELL_H,
    CELL_W,
    INK,
    INK_RGB,
    SHEET_BG,
    SHEET_DIM,
    SHEET_LABEL,
    color_count,
    content_bbox,
    ink_outline,
    is_gold,
    is_skin,
    is_steel,
    is_wood,
    load_rgba,
    luma,
    nn,
    repo_root,
    sat,
    try_font,
)
from hero_warrior_v2_art import (
    ART_SRC,
    ASSETS,
    CANONICAL_BODY,
    INNKEEPER_IDLE,
    align_to_body,
    is_tunic,
    process_concepts,
    shear_boots,
)


ROOT = repo_root()
OUT3 = ROOT / "out3"
SRC_CACHE = Path("/tmp/artfix/src")

POSES = (
    "idle",
    "walk_0",
    "walk_1",
    "walk_2",
    "walk_3",
    "attack",
    "block",
    "dodge",
    "parry",
    "hit",
    "death",
    "victory",
)


def save_png(im: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, format="PNG", optimize=True, compress_level=9)


def empty() -> Image.Image:
    return Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))


# ---------------------------------------------------------------------------
# Colour classes on the undertunic body
# ---------------------------------------------------------------------------

def is_enamel(c: tuple[int, int, int]) -> bool:
    r, g, b = c
    return b > r + 8 and b > g and b >= 48


def is_flesh(c: tuple[int, int, int]) -> bool:
    """Orange skin / face / hands — not the tan undertunic.

    The innkeeper-snapped tunic is warm enough that the generic is_skin()
    gate treats it as flesh, so shirt recolor never fired. Skin is more
    orange (higher sat, lower g/r); tunic is yellower and flatter.
    """
    if c == INK_RGB:
        return False
    r, g, b = c
    if r < 80 or g > r or b > g + 8:
        return False
    y = luma(c)
    gr = g / max(r, 1)
    br = b / max(r, 1)
    s = sat(c)
    # Typical face/hand: sat >= 0.58, g/r <= 0.70.
    if s >= 0.58 and gr <= 0.70 and (r - g) >= 36 and y >= 70:
        return True
    # Pale highlight (forehead, nose, knuckles).
    if s >= 0.50 and (r - g) >= 56 and gr <= 0.73 and br <= 0.48 and y >= 90:
        return True
    return False


def is_hair(c: tuple[int, int, int]) -> bool:
    """Dark brown hair / beard. Tight luma so shirt shadows don't match."""
    if c == INK_RGB or is_flesh(c):
        return False
    r, g, b = c
    y = luma(c)
    gr = g / max(r, 1)
    return r > g >= b - 2 and 15 <= y <= 58 and (r - b) >= 12 and sat(c) >= 0.40 and gr <= 0.62


def is_shirt(c: tuple[int, int, int]) -> bool:
    """Cream / tan undertunic, not flesh or ink.

    Do not veto on is_gold / is_steel / is_wood — those gates also match
    mid tunic tans after the innkeeper palette snap.
    """
    if c == INK_RGB or is_flesh(c):
        return False
    r, g, b = c
    y = luma(c)
    if y < 58:
        return False
    gr = g / max(r, 1)
    # Tan: warm, g closer to r than flesh, sat usually flatter than skin.
    return r >= g >= b - 8 and (r - b) >= 18 and gr >= 0.64 and sat(c) <= 0.66


def is_shirt_pixel(x: int, y: int, c: tuple[int, int, int]) -> bool:
    """Shirt classifier that leaves the head alone (raised sleeves ok)."""
    if not is_shirt(c):
        return False
    # Head column — face / hair / beard must not become mail.
    if y < 22 and 36 <= x <= 66:
        return False
    return True


def is_trouser(c: tuple[int, int, int]) -> bool:
    if c == INK_RGB or is_flesh(c) or is_shirt(c) or is_steel(c) or is_gold(c):
        return False
    r, g, b = c
    y = luma(c)
    return r > g >= b - 2 and 20 <= y <= 110 and (r - b) >= 16 and sat(c) >= 0.25


def palette_of(im: Image.Image, pred=None) -> list[tuple[int, int, int]]:
    px = im.load()
    pal: list[tuple[int, int, int]] = []
    seen: set[tuple[int, int, int]] = set()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 128 or (r, g, b) == INK_RGB:
                continue
            if pred and not pred((r, g, b)):
                continue
            if (r, g, b) not in seen:
                seen.add((r, g, b))
                pal.append((r, g, b))
    pal.sort(key=luma)
    return pal


def map_luma(c: tuple[int, int, int], pal: list[tuple[int, int, int]], scale: float = 1.0) -> tuple[int, int, int]:
    if not pal:
        return c
    y = luma(c) * scale
    return min(pal, key=lambda p: abs(luma(p) - y))


def recolor_where(
    im: Image.Image,
    pal: list[tuple[int, int, int]],
    pred,
    scale: float = 1.0,
) -> Image.Image:
    out = im.copy()
    op = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = op[x, y]
            if a < 128 or (r, g, b) == INK_RGB:
                continue
            if pred(x, y, (r, g, b)):
                op[x, y] = (*map_luma((r, g, b), pal, scale=scale), a)
    return out


# ---------------------------------------------------------------------------
# Visor polish on the high idle helm
# ---------------------------------------------------------------------------

def close_high_visor(im: Image.Image) -> Image.Image:
    """Turn the wide face opening into a readable great-helm eye slit.

    The source helm is a skull-cap + gold brow with the whole face showing.
    We add a steel visor plate below the brow, keep a 2 px dark slit, and
    leave the beard at the chin.
    """
    out = im.copy()
    op = out.load()
    # Sample steel / gold / dark from the existing dome.
    steels, golds, darks = [], [], []
    for y in range(0, 16):
        for x in range(34, 66):
            r, g, b, a = op[x, y]
            if a < 128 or (r, g, b) == INK_RGB:
                continue
            c = (r, g, b)
            if is_gold(c):
                golds.append(c)
            elif is_steel(c) or luma(c) >= 80:
                steels.append(c)
            else:
                darks.append(c)
    steels = sorted(set(steels), key=luma) or [(120, 110, 100)]
    golds = sorted(set(golds), key=luma) or [(180, 120, 50)]
    mid_steel = steels[len(steels) // 2]
    dark_steel = steels[0] if steels else (60, 50, 42)
    slit = (28, 20, 16)
    # Visor plate covers the face opening: approx x=40..61, y=14..23
    # Eye slit: y=16..17, x=44..58
    for y in range(13, 24):
        for x in range(39, 63):
            r, g, b, a = op[x, y]
            if a < 128:
                continue
            c = (r, g, b)
            if c == INK_RGB:
                continue
            # Don't overwrite the gold brow (top of visor).
            if is_gold(c) and y <= 15:
                continue
            # Leave lower beard below the visor edge.
            if y >= 23 and is_skin(c):
                continue
            if 16 <= y <= 17 and 44 <= x <= 57:
                op[x, y] = (*slit, 255)
                continue
            # Cheek / visor plate: only replace skin / beard / soft face, not
            # steel already on the helmet sides.
            if is_skin(c) or (luma(c) >= 70 and sat(c) >= 0.25 and r > b + 20):
                # Shade: darker at edges, mid in the centre.
                edge = min(x - 39, 62 - x, y - 13, 23 - y)
                col = dark_steel if edge <= 1 else mid_steel
                op[x, y] = (*col, 255)
    return ink_outline(out)


# ---------------------------------------------------------------------------
# Stamp helpers
# ---------------------------------------------------------------------------

def shift(im: Image.Image, dx: int, dy: int) -> Image.Image:
    out = empty()
    out.alpha_composite(im, (dx, dy))
    return out


def rotate_about(im: Image.Image, cx: float, cy: float, angle_deg: float) -> Image.Image:
    if abs(angle_deg) < 1:
        return im
    # Rotate around (cx, cy) with nearest-neighbour, stay on the 96×112 cell.
    padded = Image.new("RGBA", (CELL_W * 3, CELL_H * 3), (0, 0, 0, 0))
    padded.alpha_composite(im, (CELL_W, CELL_H))
    rot = padded.rotate(
        angle_deg,
        resample=Image.Resampling.NEAREST,
        center=(CELL_W + cx, CELL_H + cy),
        fillcolor=(0, 0, 0, 0),
    )
    return rot.crop((CELL_W, CELL_H, CELL_W * 2, CELL_H * 2))


def head_center(im: Image.Image, y1: int = 32) -> tuple[int, int]:
    """Centroid of hair + face, ignoring a raised sword or floating gear."""
    px = im.load()
    pts: list[tuple[int, int]] = []
    for y in range(0, min(y1, im.height)):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a < 128:
                continue
            c = (r, g, b)
            if is_flesh(c) or is_hair(c):
                pts.append((x, y))
    if not pts:
        return 48, 14
    return sum(p[0] for p in pts) // len(pts), sum(p[1] for p in pts) // len(pts)


def hair_top_x(im: Image.Image, y1: int = 32) -> tuple[int, int]:
    """(head_cx, hair_top_y) for seating a helm on the skull, not on a blade."""
    px = im.load()
    hair: list[tuple[int, int]] = []
    flesh: list[tuple[int, int]] = []
    for y in range(0, min(y1, im.height)):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a < 128:
                continue
            c = (r, g, b)
            if is_hair(c):
                hair.append((x, y))
            elif is_flesh(c):
                flesh.append((x, y))
    pts = hair or flesh
    if not pts:
        cx, cy = head_center(im, y1)
        return cx, max(0, cy - 8)
    cx = sum(p[0] for p in pts) // len(pts)
    top = min(p[1] for p in (hair or pts))
    return cx, top


def find_shoulder(im: Image.Image, side: str) -> tuple[int, int]:
    """Shoulder joint near the chest, not a raised fist.

    Search is clamped to a band beside the chest so a high-extended
    hand cannot be mistaken for the deltoid.
    """
    px = im.load()
    # Chest centre from mid-torso shirt / flesh.
    sx = n = 0
    for y in range(32, 56):
        for x in range(28, 68):
            r, g, b, a = px[x, y]
            if a < 128:
                continue
            if is_shirt((r, g, b)) or is_flesh((r, g, b)):
                sx += x
                n += 1
    cx = sx // n if n else 48
    # Shoulder y-band: a little below the neck, above the mid-chest.
    if side == "L":
        xs = range(max(0, cx - 22), cx - 1)
    else:
        xs = range(cx + 2, min(im.width, cx + 22))
    for y in range(22, 44):
        cols = []
        for x in xs:
            r, g, b, a = px[x, y]
            if a < 128 or (r, g, b) == INK_RGB:
                continue
            c = (r, g, b)
            if is_shirt(c) or is_flesh(c) or is_steel(c):
                cols.append(x)
        if len(cols) >= 2:
            x = min(cols) if side == "L" else max(cols)
            return x, y
    return (cx - 14, 28) if side == "L" else (cx + 14, 28)



def torso_center(im: Image.Image) -> tuple[int, int]:
    px = im.load()
    sx = sy = n = 0
    for y in range(28, 64):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a >= 128 and (is_shirt((r, g, b)) or is_trouser((r, g, b))):
                sx += x
                sy += y
                n += 1
    if n == 0:
        return 48, 46
    return sx // n, sy // n


def crop_layer(im: Image.Image, box: tuple[int, int, int, int], pred=None) -> Image.Image:
    x0, y0, x1, y1 = box
    out = empty()
    op = out.load()
    px = im.load()
    for y in range(max(0, y0), min(im.height, y1)):
        for x in range(max(0, x0), min(im.width, x1)):
            r, g, b, a = px[x, y]
            if a < 128:
                continue
            if pred and not pred((r, g, b)):
                continue
            op[x, y] = (r, g, b, a)
    return out


def metal_or_ink(c: tuple[int, int, int]) -> bool:
    return c == INK_RGB or is_steel(c) or is_gold(c) or luma(c) >= 130


# ---------------------------------------------------------------------------
# Clean idle accessory stamps from the aligned source
# ---------------------------------------------------------------------------


def diff_layer(geared: Image.Image, body: Image.Image, box: tuple[int, int, int, int]) -> Image.Image:
    """Pixels in `geared` that are new or recast vs the undertunic body."""
    x0, y0, x1, y1 = box
    out = empty()
    op = out.load()
    gp = geared.load()
    bp = body.load()
    for y in range(max(0, y0), min(geared.height, y1)):
        for x in range(max(0, x0), min(geared.width, x1)):
            gr, gg, gb, ga = gp[x, y]
            if ga < 128:
                continue
            br, bg, bb, ba = bp[x, y]
            if ba < 128:
                op[x, y] = (gr, gg, gb, ga)
                continue
            if abs(gr - br) + abs(gg - bg) + abs(gb - bb) >= 28:
                op[x, y] = (gr, gg, gb, ga)
    return _keep_adjacent_ink(out)


def extract_stamps(idle_low: Image.Image, idle_high: Image.Image, body: Image.Image) -> dict[str, Image.Image]:
    """Tight cuts by differencing the aligned source against the undertunic."""
    stamps: dict[str, Image.Image] = {}
    stamps["low_helm"] = diff_layer(idle_low, body, (38, 0, 64, 21))
    stamps["high_helm"] = diff_layer(idle_high, body, (36, 0, 66, 26))
    stamps["low_pauldron_l"] = diff_layer(idle_low, body, (26, 22, 44, 38))
    stamps["low_pauldron_r"] = diff_layer(idle_low, body, (60, 22, 78, 40))
    stamps["high_pauldron_l"] = diff_layer(idle_high, body, (20, 20, 42, 38))
    stamps["high_pauldron_r"] = diff_layer(idle_high, body, (62, 20, 82, 40))
    stamps["low_sword"] = diff_layer(idle_low, body, (64, 54, 92, 98))
    stamps["high_sword"] = diff_layer(idle_high, body, (66, 56, 94, 108))
    # Shield: difference, then clip low to a disc so the hip stays off.
    stamps["low_shield"] = _clip_disc_at(
        # Rebuild from the geared sprite itself inside the disc, not a colour gate.
        _shield_from(idle_low, (14, 36, 50, 74), 31.5, 55.5, 18.7, body),
        cx=31.5, cy=55.5, rad=18.7, box=(14, 36, 50, 74),
    )
    stamps["high_shield"] = _shield_from(idle_high, (14, 32, 50, 84), 32.0, 56.0, 24.0, body)
    stamps["high_cloak"] = diff_layer(idle_high, body, (6, 22, 28, 104))
    return stamps


def _crop_xy(im: Image.Image, box, pred) -> Image.Image:
    """Like crop_layer but the predicate also receives (x, y)."""
    x0, y0, x1, y1 = box
    out = empty()
    op = out.load()
    px = im.load()
    for y in range(max(0, y0), min(im.height, y1)):
        for x in range(max(0, x0), min(im.width, x1)):
            r, g, b, a = px[x, y]
            if a < 128:
                continue
            if pred and not pred((r, g, b), x, y):
                continue
            op[x, y] = (r, g, b, a)
    return _keep_adjacent_ink(out)


def _shield_from(im: Image.Image, box, cx: float, cy: float, rad: float, body: Image.Image | None = None) -> Image.Image:
    """Full disc / kite. Keep the wooden / enamel field; drop only hip-plate lumps
    that sit clearly outside the rim.
    """
    x0, y0, x1, y1 = box
    out = empty()
    op = out.load()
    px = im.load()
    r2 = rad * rad
    for y in range(max(0, y0), min(im.height, y1)):
        for x in range(max(0, x0), min(im.width, x1)):
            r, g, b, a = px[x, y]
            if a < 128:
                continue
            if rad < 22 and (x - cx) ** 2 + (y - cy) ** 2 > r2:
                continue
            if is_flesh((r, g, b)):
                continue
            # Mail / plate lump to the right of the rim (not the shield field).
            if x >= 46 and not (
                is_wood((r, g, b)) or is_steel((r, g, b)) or is_gold((r, g, b))
                or is_enamel((r, g, b)) or (r, g, b) == INK_RGB
            ):
                continue
            if rad >= 22 and x >= 50:
                continue
            op[x, y] = (r, g, b, a)
    return _keep_adjacent_ink(out)


def _clip_disc_at(im: Image.Image, cx: float, cy: float, rad: float, box) -> Image.Image:
    # Already clipped by _shield_from; keep as a safety disc.
    x0, y0, x1, y1 = box
    out = empty()
    op = out.load()
    px = im.load()
    r2 = rad * rad
    for y in range(max(0, y0), min(im.height, y1)):
        for x in range(max(0, x0), min(im.width, x1)):
            r, g, b, a = px[x, y]
            if a < 128:
                continue
            if (x - cx) ** 2 + (y - cy) ** 2 > r2:
                continue
            op[x, y] = (r, g, b, a)
    return _keep_adjacent_ink(out)


def r_is_cloak(c: tuple[int, int, int]) -> bool:
    if c == INK_RGB:
        return False
    r, g, b = c
    y = luma(c)
    return r > g >= b - 4 and 28 <= y <= 120 and (r - b) >= 18 and sat(c) >= 0.18


def _keep_adjacent_ink(im: Image.Image) -> Image.Image:
    """Drop ink that does not touch a non-ink gear pixel."""
    out = im.copy()
    op = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = op[x, y]
            if a < 128 or (r, g, b) != INK_RGB:
                continue
            ok = False
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h:
                    cr, cg, cb, ca = op[nx, ny]
                    if ca >= 128 and (cr, cg, cb) != INK_RGB:
                        ok = True
                        break
            if not ok:
                op[x, y] = (0, 0, 0, 0)
    return out


def _clip_disc(im: Image.Image, max_r: float = 22) -> Image.Image:
    px = im.load()
    pts = [(x, y) for y in range(im.height) for x in range(im.width) if px[x, y][3] >= 128]
    if not pts:
        return im
    # Centre on steel boss if present, else centroid.
    steel = [(x, y) for x, y in pts if is_steel(px[x, y][:3]) or is_gold(px[x, y][:3])]
    use = steel or pts
    cx = sum(p[0] for p in use) / len(use)
    cy = sum(p[1] for p in use) / len(use)
    r = min(max_r, max(math.hypot(x - cx, y - cy) for x, y in pts) + 1)
    out = empty()
    op = out.load()
    r2 = r * r
    for x, y in pts:
        if (x - cx) ** 2 + (y - cy) ** 2 <= r2:
            c = px[x, y][:3]
            if is_shirt(c) or is_skin(c):
                continue
            op[x, y] = px[x, y]
    return out


def stamp_center(im: Image.Image) -> tuple[int, int]:
    px = im.load()
    sx = sy = n = 0
    for y in range(im.height):
        for x in range(im.width):
            if px[x, y][3] >= 128:
                sx += x
                sy += y
                n += 1
    if n == 0:
        return 48, 14
    return sx // n, sy // n


def blit(dst: Image.Image, src: Image.Image) -> None:
    dst.alpha_composite(src)


def place_at(dst: Image.Image, stamp: Image.Image, src_ref: tuple[int, int], dst_ref: tuple[int, int]) -> None:
    dx = dst_ref[0] - src_ref[0]
    dy = dst_ref[1] - src_ref[1]
    dst.alpha_composite(shift(stamp, dx, dy))


# ---------------------------------------------------------------------------
# Reconstruct unequipped attack / block from the source (with weapons)
# ---------------------------------------------------------------------------

def strip_weapons_to_body(src: Image.Image, kind: str) -> Image.Image:
    """Remove sword and shield geometrically, then fill only body bites."""
    out = src.copy()
    op = out.load()
    w, h = out.size

    if kind == "attack":
        # Round shield at the left hip; raised blade above the head.
        scx, scy, srad = 28.0, 54.0, 19.0

        def in_blade_region(x, y):
            # Blade rides above the hair; guard sits by the raised fist.
            # The head itself (x<=66, y>=18) is not blade.
            if x >= 68 and 12 <= y <= 30:
                return True
            if x >= 48 and y <= 18:
                return True
            return False

        def attack_left_edge(y: int) -> float:
            # Sleeve at ~36,40 tapering into the left hip at ~40,64.
            if y < 36:
                return 36.0
            if y < 68:
                return 36.0 + (40.0 - 36.0) * (y - 36) / 32.0
            return 40.0

        def in_torso_bite(x, y):
            return 36 <= y <= 68 and x >= attack_left_edge(y) and x <= 48

        def torso_left_ok(x, y):
            return x >= attack_left_edge(y)
    else:
        # Block: larger disc over the left chest.
        scx, scy, srad = 32.0, 50.0, 20.5

        def in_blade_region(x, y):
            return x >= 60 and y >= 58

        def block_left_edge(y: int) -> float:
            # Left silhouette under the shield: shoulder → tucked sleeve → waist.
            if y < 28:
                return 22.0
            if y < 36:
                return 22.0 + (20.0 - 22.0) * (y - 28) / 8.0
            if y < 52:
                return 20.0 + (26.0 - 20.0) * (y - 36) / 16.0
            if y < 68:
                return 26.0 + (30.0 - 26.0) * (y - 52) / 16.0
            return 30.0

        def in_torso_bite(x, y):
            return 28 <= y <= 66 and x >= block_left_edge(y) and x <= 52

        def torso_left_ok(x, y):
            return x >= block_left_edge(y)

    def is_blade(x, y, c):
        if not in_blade_region(x, y):
            return False
        # Keep the fist; everything else in the corridor (steel, cream
        # highlight, ink, guard) goes.
        return not is_flesh(c)

    s2 = srad * srad
    removed = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            r, g, b, a = op[x, y]
            if a < 128:
                continue
            c = (r, g, b)
            if is_flesh(c):
                continue
            in_disc = (x - scx) ** 2 + (y - scy) ** 2 <= s2
            if in_disc or is_blade(x, y, c):
                # Keep the visible left sleeve above the block shield.
                if in_disc and is_shirt(c) and y <= 36 and kind == "block" and x <= 40:
                    continue
                removed[y][x] = True
                op[x, y] = (0, 0, 0, 0)

    # Sample a tunic fill colour from surviving chest.
    tunic = (197, 149, 101, 255)
    for y in range(32, 60):
        for x in range(44, 66):
            r, g, b, a = op[x, y]
            if a >= 200 and is_shirt((r, g, b)):
                tunic = (r, g, b, 255)
                break
        else:
            continue
        break

    # Fill bites that sit inside the original silhouette AND the torso.
    # Neighbour-smear first (short rim), then hard-fill remaining torso bites
    # with tunic so the chest is a solid volume, not a hole.
    dist = [[None] * w for _ in range(h)]
    color = [[None] * w for _ in range(h)]
    q = deque()
    for y in range(h):
        for x in range(w):
            r, g, b, a = op[x, y]
            if a >= 200 and (r, g, b) != INK_RGB:
                dist[y][x] = 0
                color[y][x] = (r, g, b, 255)
                q.append((x, y))
    while q:
        x, y = q.popleft()
        d = dist[y][x]
        if d >= 6:
            continue
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = x + dx, y + dy
            if not (0 <= nx < w and 0 <= ny < h) or dist[ny][nx] is not None:
                continue
            if src.getpixel((nx, ny))[3] < 128:  # type: ignore
                continue
            if removed[ny][nx] and d + 1 > 6:
                continue
            dist[ny][nx] = d + 1
            color[ny][nx] = color[y][x]
            q.append((nx, ny))
    for y in range(h):
        for x in range(w):
            if op[x, y][3] >= 128:
                continue
            if in_blade_region(x, y):
                continue  # never reconstruct the sword
            if not torso_left_ok(x, y):
                continue  # never fill the exterior shield disc
            if not removed[y][x] or src.getpixel((x, y))[3] < 128:
                continue
            if not in_torso_bite(x, y) and not (color[y][x] is not None and dist[y][x] is not None and dist[y][x] <= 6):
                continue
            col = color[y][x] if color[y][x] is not None else tunic
            # Darken slightly toward the new left silhouette so the fill
            # is not a flat cardboard patch.
            if kind == "block":
                edge = x - block_left_edge(y)
            else:
                edge = x - attack_left_edge(y)
            if edge <= 2:
                col = (max(0, col[0] - 36), max(0, col[1] - 28), max(0, col[2] - 20), 255)
            elif edge <= 5:
                col = (max(0, col[0] - 16), max(0, col[1] - 12), max(0, col[2] - 8), 255)
            op[x, y] = col

    # Close remaining horizontal torso gaps (waist / hip).
    for y in range(28, 74):
        xs = [x for x in range(w) if op[x, y][3] >= 128]
        if len(xs) < 2:
            continue
        xs.sort()
        for a, b in zip(xs, xs[1:]):
            gap = b - a - 1
            if not (0 < gap <= 28):
                continue
            for x in range(a + 1, b):
                if src.getpixel((x, y))[3] < 128:  # type: ignore
                    continue
                if op[x, y][3] >= 128:
                    continue
                # Don't bridge a real silhouette hole (arm vs hip) unless
                # this column was under the shield / a known torso bite.
                if not (removed[y][x] and in_torso_bite(x, y)):
                    continue
                left = op[a, y]
                right = op[b, y]
                src_col = right if (left[0], left[1], left[2]) == INK_RGB else left
                if (right[0], right[1], right[2]) != INK_RGB and (x - a) > gap / 2:
                    src_col = right
                op[x, y] = src_col

    # Drop tiny leftover fragments (floating blade crumbs).
    seen = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if seen[y][x] or op[x, y][3] < 128:
                continue
            q = deque([(x, y)])
            seen[y][x] = True
            cells = [(x, y)]
            while q:
                cx, cy = q.popleft()
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and op[nx, ny][3] >= 128:
                        seen[ny][nx] = True
                        q.append((nx, ny))
                        cells.append((nx, ny))
            if len(cells) < 50:
                for cx, cy in cells:
                    op[cx, cy] = (0, 0, 0, 0)

    return ink_outline(out)


def dress(
    body: Image.Image,
    tier: str,
    stamps: dict[str, Image.Image],
    palettes: dict[str, list[tuple[int, int, int]]],
    *,
    keep_weapons: bool = False,
    source_geared: Image.Image | None = None,
    pose: str = "",
) -> Image.Image:
    """Return a complete dressed sprite."""
    # Start from the posed body (or the source figure that already has weapons).
    base = (source_geared if keep_weapons and source_geared is not None else body).copy()

    # 1) Recolor shirt → mail / plate. If we started from source_geared, the
    #    shirt is still cream (attack/block). If already idle-dressed, skip.
    if pose != "idle":
        if tier == "low":
            base = recolor_where(
                base, palettes["mail"],
                lambda x, y, c: is_shirt_pixel(x, y, c),
            )
        else:
            steel_pal = palettes.get("plate_steel") or palettes["plate"]
            base = recolor_where(
                base, steel_pal,
                lambda x, y, c: is_shirt_pixel(x, y, c),
                scale=0.72,
            )
            # Greaves on the trousers, stopping above the boots (lowest
            # 12 px of the figure bbox).
            bb = content_bbox(base)
            boot_y = (bb[3] - 12) if bb else 96
            base = recolor_where(
                base, palettes["greaves"],
                lambda x, y, c, boot_y=boot_y: is_trouser(c) and y < boot_y,
            )

    # 2) Build the stack: cloak, body, pauldrons, helm, (shield, weapon).
    out = empty()
    y1 = 70 if pose == "death" else 36
    hc = head_center(body, y1=y1)
    hx, hair_y = hair_top_x(body, y1=y1)
    tc = torso_center(body)
    idle_torso = palettes.get("idle_torso", (47, 46))
    idle_ls = palettes.get("idle_ls", (32, 26))
    idle_rs = palettes.get("idle_rs", (68, 26))
    ls = find_shoulder(body, "L")
    rs = find_shoulder(body, "R")

    if tier == "high":
        cloak = stamps["high_cloak"]
        dx = ls[0] - idle_ls[0]
        dy = ls[1] - idle_ls[1]
        placed = shift(cloak, dx, dy)
        out.alpha_composite(_clip_to_body_nearby(placed, body, margin=20))

    out.alpha_composite(base)

    # Pauldrons follow each shoulder rather than a single torso offset.
    pl = stamps[f"{tier}_pauldron_l"]
    pr = stamps[f"{tier}_pauldron_r"]
    out.alpha_composite(shift(pl, ls[0] - idle_ls[0], ls[1] - idle_ls[1]))
    out.alpha_composite(shift(pr, rs[0] - idle_rs[0], rs[1] - idle_rs[1]))

    # Seat the helm on the hairline (top of cap at hair_top - 1), not on a
    # raised blade. Mild rotation only when the head itself is tilted.
    helm = stamps[f"{tier}_helm"]
    hb = content_bbox(helm)
    if hb is None:
        helm_cx, helm_top = 50, 2
        helm_ref = stamp_center(helm)
    else:
        helm_cx = (hb[0] + hb[2]) // 2
        helm_top = hb[1]
        helm_ref = (helm_cx, helm_top)
    rot = 0.0
    if pose == "death":
        rot = -28
    elif pose == "hit":
        rot = -12
    helm_r = rotate_about(helm, helm_cx, (hb[1] + hb[3]) // 2 if hb else 12, rot)
    # After rotation, re-measure the cap top.
    hb2 = content_bbox(helm_r) or hb
    if hb2:
        helm_ref = ((hb2[0] + hb2[2]) // 2, hb2[1])
    place_at(out, helm_r, helm_ref, (hx, max(0, hair_y - 1)))

    if not keep_weapons:
        # Shield then sword, complete stamps (not shredded leftover layers).
        shield = stamps[f"{tier}_shield"]
        sword = stamps[f"{tier}_sword"]
        # Boss / grip, not the silhouette centroid (mid-blade floats).
        sh_ref = palettes.get(f"{tier}_shield_boss", (32, 56))
        sw_ref = palettes.get(f"{tier}_sword_grip", (68, 62))
        # Hand picks: off-hand left, main-hand right, from the body.
        off, main = _hand_picks(body, pose)
        # Victory: sword raised in the right fist; shield stays at the left hip
        # rather than flying up with the left fist.
        if pose == "victory":
            # Use a raised sword: rotate idle sword up around the grip,
            # or place it so the blade goes up from the right fist.
            sword_up = rotate_about(sword, sw_ref[0], sw_ref[1], 120)
            place_at(out, shield, sh_ref, (off[0], min(off[1] + 20, 70)))
            place_at(out, sword_up, sw_ref, main)
        elif pose == "parry":
            # Sword forward in the right hand, shield on the left.
            sword_fwd = rotate_about(sword, sw_ref[0], sw_ref[1], 50)
            place_at(out, shield, sh_ref, off)
            place_at(out, sword_fwd, sw_ref, main)
        elif pose == "death":
            # Sword and shield rest low, as if slipping from the hands.
            place_at(out, shield, sh_ref, (off[0], off[1] + 8))
            place_at(out, sword, sw_ref, (main[0], main[1] + 10))
        else:
            place_at(out, shield, sh_ref, off)
            place_at(out, sword, sw_ref, main)
    else:
        # Attack / block high: recolor the already-authored sword and shield.
        if tier == "high" and source_geared is not None:
            out = _recolor_weapons_on_sprite(out, palettes)

    return ink_outline(out)


def _hand_picks(body: Image.Image, pose: str) -> tuple[tuple[int, int], tuple[int, int]]:
    """(off_hand, main_hand) pixel refs for placing shield / sword."""
    # Defaults from earlier hand-tuned anchors, with a pose override table.
    table = {
        "idle": ((28, 64), (66, 70)),
        "walk_0": ((28, 62), (64, 66)),
        "walk_1": ((28, 62), (64, 66)),
        "walk_2": ((28, 62), (64, 66)),
        "walk_3": ((28, 62), (64, 66)),
        "dodge": ((26, 62), (70, 58)),
        "parry": ((36, 44), (70, 44)),
        "hit": ((30, 58), (64, 62)),
        "death": ((32, 88), (70, 88)),
        "victory": ((28, 22), (70, 28)),
        "attack": ((22, 54), (72, 26)),
        "block": ((28, 50), (62, 64)),
    }
    return table.get(pose, ((28, 64), (66, 70)))


def _clip_to_body_nearby(layer: Image.Image, body: Image.Image, margin: int = 16) -> Image.Image:
    """Keep cloak pixels that stay close to the figure, drop floating scraps."""
    w, h = body.size
    bp = body.load()
    # Distance to body.
    from collections import deque
    dist = [[99] * w for _ in range(h)]
    q = deque()
    for y in range(h):
        for x in range(w):
            if bp[x, y][3] >= 128:
                dist[y][x] = 0
                q.append((x, y))
    while q:
        x, y = q.popleft()
        d = dist[y][x]
        if d >= margin:
            continue
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and dist[ny][nx] > d + 1:
                dist[ny][nx] = d + 1
                q.append((nx, ny))
    out = layer.copy()
    op = out.load()
    for y in range(h):
        for x in range(w):
            if op[x, y][3] >= 128 and dist[y][x] > margin:
                op[x, y] = (0, 0, 0, 0)
    return out


def _recolor_weapons_on_sprite(im: Image.Image, palettes: dict) -> Image.Image:
    """Map wooden shield field → enamel, steel blade → high steel/gold."""
    out = im.copy()
    op = out.load()
    enamel = palettes.get("enamel") or [(40, 60, 90)]
    gold = palettes.get("gold") or [(180, 120, 50)]
    high_steel = palettes.get("plate") or palettes.get("high_steel") or []
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = op[x, y]
            if a < 128 or (r, g, b) == INK_RGB:
                continue
            c = (r, g, b)
            if is_wood(c) and not is_shirt(c) and not is_trouser(c):
                # Shield field (left half of the cell, mid height) or grip.
                if x < 50 and 20 <= y <= 90:
                    op[x, y] = (*map_luma(c, enamel if luma(c) < 90 else gold), a)
                continue
            if is_steel(c) and high_steel:
                # Don't recolor mail we already painted (torso). Only the
                # blade on the right, or the shield rim on the left, is ok
                # because mail is already plate. Skip.
                pass
    return out


# ---------------------------------------------------------------------------
# Sheets
# ---------------------------------------------------------------------------

SCALE = 5  # large enough to judge on a phone (~480 px tall figures)


def write_pose_sheet(pose: str, body: Image.Image, low: Image.Image, high: Image.Image) -> None:
    font = try_font(22)
    font_sm = try_font(18)
    cards = []
    for sprite, cap in ((body, "body"), (low, "low"), (high, "high")):
        sp = nn(sprite, SCALE)
        footer = 40
        w = sp.width + 24
        h = sp.height + footer + 16
        card = Image.new("RGBA", (w, h), (28, 22, 18, 255))
        card.alpha_composite(sp, ((w - sp.width) // 2, 10))
        d = ImageDraw.Draw(card)
        tw = d.textlength(f"{pose}  ·  {cap}", font=font_sm)
        d.text(((w - tw) // 2, sp.height + 16), f"{pose}  ·  {cap}", font=font_sm, fill=SHEET_LABEL)
        cards.append(card)
    gap = 16
    width = 24 + sum(c.width + gap for c in cards) - gap + 24
    height = 72 + cards[0].height + 24
    # Phone-wide if possible, but three 5x cells are ~3*504+gaps ≈ 1600.
    sheet = Image.new("RGBA", (width, height), SHEET_BG)
    d = ImageDraw.Draw(sheet)
    d.text((24, 18), f"Warrior  —  {pose}", font=font, fill=SHEET_LABEL)
    x = 24
    for card in cards:
        sheet.alpha_composite(card, (x, 60))
        x += card.width + gap
    save_png(sheet, OUT3 / f"warrior_{pose}.png")


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def main() -> None:
    OUT3.mkdir(parents=True, exist_ok=True)
    canonical = load_rgba(CANONICAL_BODY)

    # Load fitted concepts (from cache if present).
    if (SRC_CACHE / "idle_low.png").exists():
        cells = {p.stem: load_rgba(p) for p in SRC_CACHE.glob("*.png") if not p.stem.endswith("_6x") and "aligned" not in p.stem and "helm" not in p.stem and "grid" not in p.stem}
        print("loaded cache", sorted(cells))
    else:
        cells = process_concepts(canonical, load_rgba(INNKEEPER_IDLE))

    idle_low_src = align_to_body(cells["idle_low"], canonical)
    idle_high_src = align_to_body(close_high_visor(cells["idle_high"]), canonical)
    # Visor was closed on the unaligned cell; align after, or close after align.
    idle_high_src = close_high_visor(align_to_body(cells["idle_high"], canonical))

    stamps = extract_stamps(idle_low_src, idle_high_src, canonical)
    def pal_box(im, box, pred):
        x0, y0, x1, y1 = box
        cropped = empty()
        op = cropped.load()
        px = im.load()
        for y in range(y0, y1):
            for x in range(x0, x1):
                r, g, b, a = px[x, y]
                if a < 128 or (r, g, b) == INK_RGB:
                    continue
                if pred((r, g, b)):
                    op[x, y] = (r, g, b, a)
        return palette_of(cropped)

    palettes = {
        "mail": pal_box(idle_low_src, (36, 24, 66, 58),
                        lambda c: is_steel(c) or (sat(c) <= 0.35 and 28 <= luma(c) <= 110)),
        "plate": pal_box(idle_high_src, (36, 22, 64, 52),
                         lambda c: (is_steel(c) or is_gold(c)) and not is_enamel(c)),
        "plate_steel": pal_box(idle_high_src, (36, 22, 64, 52),
                               lambda c: is_steel(c) and not is_enamel(c) and sat(c) <= 0.40),
        "greaves": pal_box(idle_high_src, (40, 68, 68, 94),
                           lambda c: (is_steel(c) or is_gold(c)) and not is_enamel(c)),
        "enamel": pal_box(idle_high_src, (16, 40, 48, 76), is_enamel),
        "gold": palette_of(idle_high_src, is_gold),
        "idle_head": head_center(canonical),
        "idle_torso": torso_center(canonical),
        "idle_ls": find_shoulder(canonical, "L"),
        "idle_rs": find_shoulder(canonical, "R"),
        "low_shield_boss": (32, 56),
        "high_shield_boss": (32, 56),
        "low_sword_grip": (68, 62),
        "high_sword_grip": (70, 64),
    }
    print("palettes", {k: len(v) if isinstance(v, list) else v for k, v in palettes.items()})
    for name, im in stamps.items():
        n = sum(1 for p in im.getdata() if p[3] >= 128)
        print(f"  stamp {name:16} opaque={n}")

    # Bodies: keep the canonical idle; walk/dodge/parry/hit/death/victory
    # from the authored set; reconstruct attack / block from source.
    bodies: dict[str, Image.Image] = {"idle": canonical}
    for pose in ("walk_0", "walk_1", "walk_2", "walk_3", "dodge", "parry", "hit", "death", "victory"):
        bodies[pose] = load_rgba(ASSETS / "body" / f"m_{pose}.png")
    bodies["attack"] = strip_weapons_to_body(cells["attack"], "attack")
    bodies["block"] = strip_weapons_to_body(cells["block"], "block")

    # Baked dressed frames.
    baked: dict[str, dict[str, Image.Image]] = {"low": {}, "high": {}}
    baked["low"]["idle"] = idle_low_src
    baked["high"]["idle"] = idle_high_src

    for pose in POSES:
        if pose == "idle":
            continue
        keep = pose in ("attack", "block")
        src = cells[pose] if keep else None
        for tier in ("low", "high"):
            baked[tier][pose] = dress(
                bodies[pose],
                tier,
                stamps,
                palettes,
                keep_weapons=keep,
                source_geared=src,
                pose=pose,
            )
            print(f"  baked {pose:8} {tier:4} colors={color_count(baked[tier][pose])} bbox={content_bbox(baked[tier][pose])}")

    # Write assets (bodies + dressed frames).
    for pose, im in bodies.items():
        save_png(im, ASSETS / "body" / f"m_{pose}.png")
        save_png(im, ART_SRC / "body" / f"m_{pose}.png")
        if pose == "idle":
            save_png(im, ASSETS / "frames" / "m_idle_none.png")
            save_png(im, ART_SRC / "frames" / "m_idle_none.png")
    for tier in ("low", "high"):
        for pose, im in baked[tier].items():
            save_png(im, ASSETS / "frames" / f"m_{pose}_{tier}.png")
            save_png(im, ART_SRC / "frames" / f"m_{pose}_{tier}.png")

    # Per-pose review sheets.
    for pose in POSES:
        write_pose_sheet(pose, bodies[pose], baked["low"][pose], baked["high"][pose])
        print("sheet", pose)

    print("done")


if __name__ == "__main__":
    main()
