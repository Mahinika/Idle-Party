"""Cozy cobble street, spur and kerbs for the town (deterministic, no RNG).

Hand-tuned Voronoi cobbles on a wrapped jittered grid, so a tile repeats
without a seam. Key light is upper left like every town sprite: each stone
gets a lit upper-left rim, a shaded lower-right rim and a dark 1 px joint.
Kerb stones run along both edges; moss and grit sit in a few joints.

Palette follows the authored guild and well stones (warm greys), with a
sandy and a cool stone mixed in so the street is not one flat grey.
"""

from __future__ import annotations

from PIL import Image

WARM = [(46, 38, 35), (66, 55, 50), (88, 72, 65), (112, 93, 84), (138, 117, 105), (162, 140, 125), (186, 164, 148)]
SANDY = [(58, 46, 34), (84, 68, 50), (112, 92, 70), (140, 117, 90), (166, 142, 110), (188, 164, 130), (208, 186, 152)]
COOL = [(44, 44, 50), (62, 62, 70), (84, 83, 90), (108, 106, 112), (134, 130, 134), (156, 152, 154), (178, 174, 174)]
KERB = [(52, 44, 40), (78, 66, 60), (104, 88, 80), (132, 114, 104), (160, 140, 126), (184, 166, 150)]
JOINT = (34, 27, 24)
JOINT_DEEP = (24, 19, 17)
MOSS = [(48, 66, 34), (66, 90, 44), (88, 114, 56)]
GRIT = (92, 74, 54)


def _h(*v: int) -> float:
    """Stable hash in [0, 1)."""
    x = 2166136261
    for n in v:
        x = ((x ^ (n & 0xFFFFFFFF)) * 16777619) & 0xFFFFFFFF
    x ^= x >> 13
    x = (x * 1274126177) & 0xFFFFFFFF
    x ^= x >> 16
    return x / 2**32


def _cobbles(length: int, across: int, seed: int, variant_range: tuple[int, int] | None, variant_seed: int):
    """Labels and per-stone palettes in street space (u along, v across)."""
    pu, pv = 9, 6
    seeds = []
    rows = across // pv + 2
    cols = length // pu
    for r in range(-1, rows):
        for c in range(cols):
            off = (pu // 2) if r % 2 else 0
            u = c * pu + off + int((_h(seed, r, c, 1) - 0.5) * 4)
            v = r * pv + 3 + int((_h(seed, r, c, 2) - 0.5) * 3)
            idx = len(seeds)
            s = seed
            if variant_range and variant_range[0] <= u % length <= variant_range[1]:
                s = variant_seed
            pick = _h(s, r, c, 3)
            pal = WARM if pick < 0.68 else (SANDY if pick < 0.9 else COOL)
            bright = 1 if _h(s, r, c, 4) > 0.7 else (-1 if _h(s, r, c, 4) < 0.2 else 0)
            seeds.append((u % length, v, pal, bright, idx))
    label = [[0] * length for _ in range(across)]
    for v in range(across):
        for u in range(length):
            best, bi = 1e9, 0
            for su, sv, _p, _b, i in seeds:
                if abs(sv - v) > 9:
                    continue
                du = min(abs(su - u), length - abs(su - u))
                d = du * du + (sv - v) * (sv - v) * 1.9
                if d < best:
                    best, bi = d, i
            label[v][u] = bi
    return label, {i: (p, b) for _u, _v, p, b, i in seeds}


def _street(length: int, across: int, along_x: bool, seed: int, variant_range=None, variant_seed: int = 0) -> Image.Image:
    kerb = 4
    inner = across - 2 * (kerb + 2)
    label, stones = _cobbles(length, inner, seed, variant_range, variant_seed)
    w, h = (length, across) if along_x else (across, length)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()

    def put(u: int, v: int, c) -> None:
        x, y = (u, v) if along_x else (v, u)
        px[x, y] = (*c, 255) if len(c) == 3 else c

    # Image-space neighbour of street-space (u, v): up/left in the picture.
    def lab(u: int, v: int) -> int | None:
        if v < 0 or v >= inner:
            return None
        return label[v][u % length]

    def img_neighbors(u: int, v: int):
        # returns (up, left, down, right) labels in image space
        if along_x:
            return lab(u, v - 1), lab(u - 1, v), lab(u, v + 1), lab(u + 1, v)
        return lab(u - 1, v), lab(u, v - 1), lab(u + 1, v), lab(u, v + 1)

    off = kerb + 2
    for v in range(inner):
        for u in range(length):
            me = label[v][u]
            up, left, down, right = img_neighbors(u, v)
            # u == 0 and the last u are both joint, so the tile edges match
            # the repo's seam check and a repeat reads as one wider joint.
            if u == 0 or u == length - 1 or (down is not None and down != me) or (right is not None and right != me):
                joint = JOINT_DEEP if (_h(seed, u, v, 9) < 0.3) else JOINT
                r = _h(seed, u, v, 10)
                edge = min(v, inner - 1 - v)
                if r < 0.07 + (0.08 if edge < 3 else 0):
                    joint = MOSS[int(_h(seed, u, v, 11) * 3)]
                elif r < 0.12:
                    joint = GRIT
                put(u, v + off, joint)
                continue
            pal, bright = stones[me]
            t = 3 + bright
            lit = (up is not None and up != me) or (left is not None and left != me)
            shade = False
            # two px in from the lower-right joint is the shaded side
            if along_x:
                d2, r2 = lab(u, v + 2), lab(u + 2, v)
            else:
                d2, r2 = lab(u + 2, v), lab(u, v + 2)
            if (d2 is not None and d2 != me) or (r2 is not None and r2 != me):
                shade = True
            if lit:
                t += 2
            elif shade:
                t -= 1
            n = _h(seed, u, v, 12)
            if n < 0.07:
                t -= 1
            elif n > 0.95:
                t += 1
            # worn middle of the street reads a touch lighter
            mid = abs(v - inner / 2) / (inner / 2)
            if mid < 0.35 and _h(seed, u, v, 13) < 0.35:
                t += 1
            # occlusion against the kerbs
            if v < 2 or v > inner - 3:
                t -= 1
            put(u, v + off, pal[max(0, min(len(pal) - 1, t))])
    # gutters between kerb and cobbles
    for u in range(length):
        for v in (kerb, kerb + 1, across - kerb - 2, across - kerb - 1):
            deep = v in (kerb + 1, across - kerb - 2)
            c = JOINT_DEEP if deep else JOINT
            if _h(seed, u, v, 20) < 0.12:
                c = MOSS[int(_h(seed, u, v, 21) * 2)]
            put(u, v, c)
    # kerb stones, both edges, wrapped
    for side, (v0, v1) in enumerate(((0, kerb), (across - kerb, across))):
        u = 0
        k = 0
        lengths = []
        while u < length:
            L = 10 + int(_h(seed, side, k, 30) * 7)
            if length - u - L < 8:
                L = length - u
            lengths.append((u, L, k))
            u += L
            k += 1
        for u0, L, k in lengths:
            b = 1 if _h(seed, side, k, 31) > 0.6 else 0
            for du in range(L):
                for v in range(v0, v1):
                    uu = (u0 + du) % length
                    if du == L - 1 or uu == 0:
                        put(uu, v, JOINT)
                        continue
                    row = v - v0
                    t = 3 + b
                    if row == 0:
                        t += 1 if du > 0 else 0
                    if row == kerb - 1:
                        t -= 2
                    if du == 0:
                        t += 1
                    if _h(seed, uu, v, 32) < 0.08:
                        t -= 1
                    put(uu, v, KERB[max(0, min(len(KERB) - 1, t))])
    return img


def cozy_path() -> Image.Image:
    return _street(360, 36, True, seed=7)


def cozy_path_alt() -> Image.Image:
    """Same geometry as [cozy_path]; stones seeded in 194..346 get other tints,
    so the viewport's joint column (178) and the outer columns stay equal."""
    return _street(360, 36, True, seed=7, variant_range=(194, 346), variant_seed=23)


def cozy_approach() -> Image.Image:
    return _street(192, 36, False, seed=11)


INK = (38, 26, 24)
TIMBER = [(52, 34, 22), (82, 54, 32), (114, 78, 46), (146, 104, 62), (176, 132, 84)]
LINEN = [(150, 128, 104), (190, 170, 142), (222, 206, 180), (240, 230, 210), (252, 248, 236)]
ROSE_CLOTH = [(118, 50, 66), (158, 70, 90), (192, 104, 120), (218, 142, 152), (238, 180, 184)]
BLUE_CLOTH = [(40, 58, 104), (58, 84, 140), (82, 114, 172), (116, 146, 196), (156, 182, 216)]
OCHRE_CLOTH = [(112, 76, 30), (152, 106, 42), (190, 142, 62), (216, 176, 92), (234, 206, 132)]
ROPE = (214, 196, 160)
ROPE_SHADE = (150, 128, 100)


def clothesline() -> Image.Image:
    """Laundry line, 56x26, drawn 1:1 like the cozy props.

    Two shaded posts with a cross bar, a sagging rope, and four pieces of
    washing with folds, pegs and a 1 px ink contour. Light from upper left.
    """
    w, h = 56, 26
    cloth = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    cp = cloth.load()

    def rope_y(x: float) -> int:
        t = (x - 27.5) / 23.5
        return 4 + round(3.2 * (1 - t * t))

    def garment(x0: int, x1: int, depth: int, pal, sleeves: int = 0, hem: int = 0) -> None:
        for x in range(x0, x1 + 1):
            top = rope_y(x) + 1
            dd = depth
            if sleeves and (x - x0 < sleeves or x1 - x < sleeves):
                dd = depth // 2
            # slightly ragged hem
            if hem and (x * 7) % 5 == 0:
                dd -= 1
            for y in range(top, min(h - 3, top + dd)):
                t = 2
                if x == x0 or (sleeves and x - x0 == sleeves and y - top >= depth // 2):
                    t = 3
                if x == x1 or (sleeves and x1 - x == sleeves and y - top >= depth // 2):
                    t = 1
                if y == top:
                    t += 1
                if y == top + dd - 1:
                    t -= 1
                # folds every 3 px; light side then shade side
                k = (x - x0) % 4
                if 0 < x - x0 < x1 - x0 and k == 1:
                    t -= 1
                elif 0 < x - x0 < x1 - x0 and k == 0 and y - top > 1:
                    t += 1
                cp[x, y] = (*pal[max(0, min(4, t))], 255)

    garment(7, 16, 12, LINEN, hem=1)            # sheet
    garment(19, 29, 10, ROSE_CLOTH, sleeves=3)  # shirt
    garment(32, 38, 8, BLUE_CLOTH)              # towel
    garment(41, 43, 5, OCHRE_CLOTH)             # stocking
    garment(45, 47, 6, OCHRE_CLOTH)             # stocking

    # stripe on the towel, collar on the shirt
    for x in range(32, 39):
        y = rope_y(x) + 6
        if cp[x, y][3]:
            cp[x, y] = (*LINEN[3], 255)
    for x in (23, 24, 25):
        cp[x, rope_y(x) + 1] = (*ROSE_CLOTH[0], 255)

    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()

    # posts with a T bar
    for x0 in (1, 52):
        for y in range(3, h - 1):
            px[x0, y] = (*TIMBER[3], 255)
            px[x0 + 1, y] = (*TIMBER[2], 255)
            px[x0 + 2, y] = (*TIMBER[1], 255)
        for x in range(x0 - 1, x0 + 4):
            if 0 <= x < w:
                px[x, 2] = (*TIMBER[4 if x <= x0 else 2], 255)
                px[x, 3] = (*TIMBER[1], 255)
        # grain knot
        px[x0 + 1, 11] = (*TIMBER[0], 255)
        px[x0 + 1, 17] = (*TIMBER[1], 255)

    # rope
    for x in range(4, 52):
        y = rope_y(x)
        px[x, y] = (*ROPE, 255)
    # ink contour around posts first (rope stays thin)
    _contour(img, skip=lambda x, y: False)
    # rope shade only where nothing hangs
    for x in range(4, 52):
        y = rope_y(x)
        if not cloth.load()[x, y + 1][3] and px[x, y + 1][3] == 0:
            px[x, y + 1] = (*ROPE_SHADE, 140)
    # cloth with its own contour
    _contour(cloth, skip=lambda x, y: y <= rope_y(x))
    img.alpha_composite(cloth)
    # pegs at each garment's top corners
    for x in (7, 16, 19, 29, 32, 38, 42, 46):
        y = rope_y(x)
        px[x, y] = (*TIMBER[1], 255)
        px[x, y - 1] = (*TIMBER[3], 255)
    # contact shadow at each post foot
    for x0 in (1, 52):
        for x in range(x0 - 1, min(w, x0 + 6)):
            for y in (h - 2, h - 1):
                if px[x, y][3] == 0:
                    px[x, y] = (*INK, 90 if y == h - 1 else 60)
    return img


def _contour(img: Image.Image, skip) -> None:
    px = img.load()
    w, h = img.size
    solid = {(x, y) for y in range(h) for x in range(w) if px[x, y][3] == 255}
    for y in range(h):
        for x in range(w):
            if (x, y) in solid or skip(x, y):
                continue
            if any((x + dx, y + dy) in solid for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px[x, y] = (*INK, 255)


def doorstep() -> Image.Image:
    """Worn cobbles at a front door, 72x28. Same stones as [cozy_path], but
    whole stones drop out toward the edge so the patch melts into the lawn
    instead of ending on a straight frame."""
    w, h = 72, 28
    label, stones = _cobbles(72, h, 5, None, 0)
    # cell centres
    acc: dict[int, list[int]] = {}
    for y in range(h):
        for x in range(w):
            a = acc.setdefault(label[y][x], [0, 0, 0])
            a[0] += x
            a[1] += y
            a[2] += 1
    touching = {label[y][x] for y in range(h) for x in (0, 1, w - 2, w - 1)}
    keep = set()
    for i, (sx, sy, n) in acc.items():
        if i in touching:
            continue
        cx, cy = sx / n, sy / n
        d = ((cx - 36) / 33) ** 2 + ((cy - 15) / 12) ** 2
        if d < 0.55 or (d < 1.0 and _h(5, i, 40) < 1.15 - d):
            keep.add(i)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()

    def lab(x: int, y: int):
        if 0 <= x < w and 0 <= y < h and label[y][x] in keep:
            return label[y][x]
        return None

    for y in range(h):
        for x in range(w):
            me = lab(x, y)
            if me is None:
                continue
            up, left, down, right = lab(x, y - 1), lab(x - 1, y), lab(x, y + 1), lab(x + 1, y)
            if down != me or right != me:
                px[x, y] = (*(JOINT_DEEP if down is None or right is None else JOINT), 255)
                continue
            pal, bright = stones[me]
            t = 3 + bright
            if up != me or left != me:
                t += 2
            elif lab(x, y + 2) != me or lab(x + 2, y) != me:
                t -= 1
            n = _h(5, x, y, 12)
            if n < 0.07:
                t -= 1
            elif n > 0.95:
                t += 1
            px[x, y] = (*pal[max(0, min(len(pal) - 1, t))], 255)
    # dark contour on the outer edge so the stones sit in the turf
    edge = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3]:
                continue
            if any(0 <= x + dx < w and 0 <= y + dy < h and px[x + dx, y + dy][3] == 255
                   for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                edge.append((x, y))
    for x, y in edge:
        px[x, y] = (*JOINT, 200)
    # a few moss joints and a tuft
    for x, y in ((14, 18), (50, 9), (58, 20), (30, 23)):
        if px[x, y][3] and px[x, y][:3] in (JOINT, JOINT_DEEP):
            px[x, y] = (*MOSS[1], 255)
    return img
