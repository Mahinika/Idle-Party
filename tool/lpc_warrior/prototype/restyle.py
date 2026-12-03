"""Palette / outline restyle of LPC layers toward Idle Party hero art."""
import colorsys
import os
from functools import lru_cache
from pathlib import Path
from PIL import Image
import lpclib

OUTLINE = (32, 22, 18)
RANK = True
RAMPS = {  # dark -> light, sampled from heroes-proto baked warrior none/low/high
    "skin":        [(74, 31, 14), (121, 80, 44), (163, 110, 70), (190, 144, 99), (206, 160, 115), (222, 185, 142)],
    "hair":        [(41, 17, 9), (59, 24, 11), (84, 46, 20), (117, 58, 24), (163, 88, 37)],
    "cloth_light": [(87, 67, 46), (125, 94, 64), (158, 119, 80), (178, 141, 107), (199, 166, 129), (222, 185, 142)],
    "cloth_dark":  [(43, 26, 13), (57, 31, 14), (75, 39, 18), (93, 51, 23), (118, 67, 30)],
    "leather":     [(47, 23, 10), (67, 36, 16), (93, 51, 23), (118, 67, 30), (163, 88, 37), (185, 117, 65)],
    "leather_dark":[(41, 21, 8), (51, 28, 13), (63, 32, 14), (80, 52, 30), (104, 69, 40)],
    "metal":       [(73, 67, 63), (91, 82, 74), (111, 94, 80), (141, 120, 102), (168, 135, 101), (201, 168, 136)],
    "metal_dull":  [(67, 60, 42), (81, 71, 63), (99, 89, 80), (117, 102, 89), (141, 120, 102), (165, 128, 96)],
    "blade":       [(42, 44, 46), (73, 67, 63), (111, 94, 80), (141, 120, 102), (183, 149, 116), (201, 168, 136)],
    "wood":        [(43, 26, 13), (63, 32, 14), (84, 46, 20), (107, 60, 27), (141, 100, 63)],
    "shield_paint":[(42, 44, 46), (54, 54, 55), (64, 64, 64), (81, 76, 70)],
    "shield_mark": [(93, 51, 23), (131, 72, 30), (167, 107, 56)],
    "gold":        [(76, 43, 20), (131, 72, 30), (167, 107, 56), (199, 129, 68), (222, 185, 142)],
}
# warm accent for hilts / straps found inside metal layers
SUB_WARM = {"blade": "leather", "metal": "leather", "metal_dull": "leather", "gold": "gold"}

def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]

def sat(c):
    return colorsys.rgb_to_hsv(*[x / 255 for x in c])[1]

@lru_cache(maxsize=None)
def sheet_map(rel, mat):
    """Build a color->color map for one LPC sheet (stable across its frames)."""
    im = lpclib.load(rel)
    cols = {p[:3] for p in im.get_flattened_data() if p[3] > 0}
    m = {}
    main, warm = [], []
    for c in cols:
        (warm if (mat in SUB_WARM and sat(c) > 0.35 and lum(c) > 40) else main).append(c)
    darkest = min(cols, key=lum) if cols else None
    if darkest is not None and lum(darkest) < 100 and mat not in ("shield_mark",):
        m[darkest] = OUTLINE
        main = [c for c in main if c != darkest]
        warm = [c for c in warm if c != darkest]
    if mat == "shield_mark" and darkest is not None:
        m[darkest] = RAMPS["shield_paint"][0]
        main = [c for c in main if c != darkest]
    for group, ramp_name in ((main, mat), (warm, SUB_WARM.get(mat, mat))):
        if not group:
            continue
        ramp = RAMPS[ramp_name]
        ls = sorted({lum(c) for c in group})
        lo, hi = ls[0], ls[-1]
        for c in group:
            if lum(c) < 28:  # LPC outline / darkest line
                m[c] = OUTLINE
                continue
            # rank-based mapping keeps every LPC tone distinct
            if RANK:
                t = 0.0 if len(ls) == 1 else ls.index(lum(c)) / (len(ls) - 1)
            else:
                t = 0.0 if hi == lo else (lum(c) - lo) / (hi - lo)
            idx = min(len(ramp) - 1, int(round(t * (len(ramp) - 1))))
            m[c] = ramp[idx]
    return m

def recolor_layer(im, mat, rel):
    m = sheet_map(rel, mat)
    px = im.load()
    out = im.copy()
    po = out.load()
    for y in range(im.height):
        for x in range(im.width):
            p = px[x, y]
            if p[3] == 0:
                continue
            c = m.get(p[:3], p[:3])
            po[x, y] = (*c, 255 if p[3] > 0 else 0)
    return out

N4 = ((1, 0), (-1, 0), (0, 1), (0, -1))

def outline_and_light(im):
    """Idle Party treatment: one warm-dark silhouette outline, warm top-left rim light,
    slight darkening toward the feet."""
    w, h = im.size
    src = im.load()
    out = im.copy()
    po = out.load()
    bb = im.getbbox()
    if not bb:
        return out
    y0, y1 = bb[1], bb[3]
    for y in range(h):
        for x in range(w):
            p = src[x, y]
            if p[3] == 0:
                continue
            edge = any(not (0 <= x + dx < w and 0 <= y + dy < h) or src[x + dx, y + dy][3] == 0 for dx, dy in N4)
            if edge:
                po[x, y] = (*OUTLINE, 255)
                continue
            r, g, b = p[:3]
            if (r, g, b) == OUTLINE:
                # interior line: softer warm dark (selective outline, like the baked heroes)
                q = [src[x + dx, y + dy] for dx, dy in N4]
                lit = [c for c in q if c[3] and c[:3] != OUTLINE]
                if len(lit) >= 2:
                    avg = tuple(sum(c[i] for c in lit) // len(lit) for i in range(3))
                    r, g, b = (int(avg[0] * 0.45 + 32 * 0.55), int(avg[1] * 0.45 + 22 * 0.55), int(avg[2] * 0.45 + 18 * 0.55))
            # rim light: pixel whose up or left neighbour is a silhouette edge
            up = src[x, y - 1] if y > 0 else (0, 0, 0, 0)
            lf = src[x - 1, y] if x > 0 else (0, 0, 0, 0)
            def is_edge(xx, yy):
                q = src[xx, yy]
                if q[3] == 0:
                    return False
                return any(not (0 <= xx + dx < w and 0 <= yy + dy < h) or src[xx + dx, yy + dy][3] == 0 for dx, dy in N4)
            if (y > 0 and is_edge(x, y - 1)) or (x > 0 and is_edge(x - 1, y) and y < y0 + (y1 - y0) * 0.6):
                k = 0.22
                r, g, b = (int(r + (222 - r) * k), int(g + (185 - g) * k), int(b + (142 - b) * k))
            # vertical falloff (darker toward feet), warm shadow tint
            t = (y - y0) / max(1, (y1 - y0))
            if t > 0.55:
                k = (t - 0.55) * 0.25
                r, g, b = (int(r + (32 - r) * k), int(g + (22 - g) * k), int(b + (18 - b) * k))
            po[x, y] = (r, g, b, 255)
    return out

@lru_cache(maxsize=1)
def game_palette():
    cols = set()
    baked = Path(
        os.environ.get(
            "HERO_PROTO_BAKED",
            "/workspace/idleparty/heroes-proto/assets/custom/hero_proto/warrior/baked",
        )
    )
    if baked.is_dir():
        for f in baked.glob("*/*.png"):
            for p in Image.open(f).convert("RGBA").get_flattened_data():
                if p[3]:
                    cols.add(p[:3])
    if not cols:
        for ramp in RAMPS.values():
            for c in ramp:
                cols.add(c)
        cols.add(OUTLINE)
    return sorted(cols)

def quantize_to_game(im):
    pal = game_palette()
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
                cache[c] = min(pal, key=lambda q: 2 * (q[0] - c[0]) ** 2 + 4 * (q[1] - c[1]) ** 2 + 3 * (q[2] - c[2]) ** 2)
            po[x, y] = (*cache[c], 255)
    return out
