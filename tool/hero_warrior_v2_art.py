#!/usr/bin/env python3
"""Build the finished warrior art set (shared body, additive gear, full anims).

The live hero rig is not hooked up here. This writes 96×112 cells, additive
gear layers, a per-frame anchor table, and review sheets under out2/.

Style and scale follow the approved innkeeper-style idle (canonical
assets/custom/hero_proto/warrior/frames/m_idle_none.png). The body is never
punched: gear is overlaid. Sword stays on the viewer's right, shield on the
left, on every frame.
"""

from __future__ import annotations

import json
import sys
from collections import Counter
from pathlib import Path

from PIL import Image, ImageDraw

# Reuse the v1 palette / ink / fit helpers.
sys.path.insert(0, str(Path(__file__).resolve().parent))
from hero_warrior_art import (
    BASELINE_Y,
    CELL_H,
    CELL_W,
    INK,
    INK_RGB,
    SHEET_BG,
    SHEET_DIM,
    SHEET_LABEL,
    SHEET_PANEL,
    SHEET_RULE,
    TARGET_H,
    _text_size,
    build_palette,
    color_count,
    content_bbox,
    fit_cell,
    flood_knockout,
    gate_ok,
    in_boxes,
    ink_outline,
    is_gold,
    is_skin,
    is_steel,
    is_wood,
    label_card,
    load_rgba,
    luma,
    nn,
    quantize,
    repo_root,
    scale_for_target,
    try_font,
)


# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------

ROOT = repo_root()
ASSETS = ROOT / "assets/custom/hero_proto/warrior"
ART_SRC = ROOT / "tool/art_src/hero_warrior"
CONCEPTS_V2 = ROOT / "ref/concepts_v2"
OUT2 = ROOT / "out2"

CANONICAL_BODY = ASSETS / "frames/m_idle_none.png"
INNKEEPER_IDLE = ART_SRC / "ref/innkeeper_idle.png"

# Concept JPGs for new poses. The canonical idle body is not re-fit.
CONCEPT_FILES: dict[str, Path] = {
    "idle_low": CONCEPTS_V2 / "m_idle_low.jpg",
    "idle_high": CONCEPTS_V2 / "m_idle_high.jpg",
    "walk_r": CONCEPTS_V2 / "m_walk0.jpg",
    "attack": CONCEPTS_V2 / "m_attack_v2.jpg",
    "block": CONCEPTS_V2 / "m_block_v2.jpg",
    "dodge": CONCEPTS_V2 / "m_dodge.jpg",
    "parry": CONCEPTS_V2 / "m_parry.jpg",
    "hit": CONCEPTS_V2 / "m_hit.jpg",
    "death": CONCEPTS_V2 / "m_death.jpg",
    "victory": CONCEPTS_V2 / "m_victory.jpg",
}

# Additive gear, boxes on the idle low/high cells. Sword = viewer's right,
# shield = viewer's left. First matching guide in LAYER_ORDER wins.
LAYER_ORDER = ("shield", "weapon", "helm", "shoulders", "cloak", "legs", "chest")

LAYER_GUIDES: dict[str, dict] = {
    # Boxes are generous; align_to_body shifts the dressed idle first, and
    # extract_additive only keeps pixels that differ from the shared body.
    "low": {
        "helm": {"boxes": [(32, 0, 70, 28)], "gate": "steel"},
        "shoulders": {"boxes": [(16, 16, 46, 48), (52, 18, 84, 50)], "gate": "steel"},
        "chest": {"boxes": [(26, 22, 72, 68)], "gate": "mail"},
        "weapon": {"boxes": [(56, 52, 92, 102)], "gate": "steel_grip"},
        "shield": {"boxes": [(4, 32, 48, 82)], "gate": "wood_steel"},
    },
    "high": {
        "helm": {"boxes": [(30, 0, 72, 32)], "gate": "steel_gold"},
        "shoulders": {
            "boxes": [(8, 8, 44, 56), (54, 10, 92, 64)],
            "gate": "steel_gold",
        },
        "chest": {"boxes": [(22, 16, 76, 78)], "gate": "steel_gold"},
        "legs": {"boxes": [(22, 64, 52, 104), (46, 64, 78, 104)], "gate": "steel_gold"},
        "weapon": {"boxes": [(58, 50, 94, 106)], "gate": "steel_gold_grip"},
        "shield": {"boxes": [(6, 30, 52, 96)], "gate": "enamel"},
        "cloak": {"boxes": [(2, 28, 32, 106), (64, 62, 92, 106)], "gate": "cloak"},
    },
}

# Pose-specific weapon / shield boxes (on the posed body frames).
POSE_GEAR_GUIDES: dict[str, dict] = {
    "attack": {
        "weapon": {"boxes": [(44, 0, 92, 44)], "gate": "steel_grip"},
        "shield": {"boxes": [(6, 34, 46, 80)], "gate": "wood_steel"},
    },
    "block": {
        "weapon": {"boxes": [(54, 54, 86, 96)], "gate": "steel_grip"},
        "shield": {"boxes": [(8, 28, 52, 72)], "gate": "wood_steel"},
    },
}

# Composite draw order (back to front).
DRAW_ORDER = ("cloak", "body", "chest", "legs", "shoulders", "helm", "shield", "weapon")

BODY_FRAME_NAMES = (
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


# ---------------------------------------------------------------------------
# Small helpers
# ---------------------------------------------------------------------------

def save_png(im: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, format="PNG", optimize=True, compress_level=9)


def empty_cell() -> Image.Image:
    return Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))


def opaque(im: Image.Image, x: int, y: int, thresh: int = 128) -> bool:
    return im.getpixel((x, y))[3] >= thresh  # type: ignore[index]


def fill_small_holes(im: Image.Image, y0: int = 0, y1: int | None = None, iters: int = 4, min_nbs: int = 3) -> Image.Image:
    """Fill transparent pixels that have mostly opaque neighbours."""
    out = im.copy()
    w, h = out.size
    y1 = h if y1 is None else y1
    for _ in range(iters):
        px = out.load()
        changes: list[tuple[int, int, tuple[int, int, int, int]]] = []
        for y in range(y0, y1):
            for x in range(w):
                if px[x, y][3] >= 128:
                    continue
                nbs = []
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] >= 200:
                        nbs.append(px[nx, ny])
                if len(nbs) >= min_nbs:
                    nbs.sort(key=lambda c: c[0] + c[1] + c[2])
                    changes.append((x, y, nbs[len(nbs) // 2]))
        for x, y, c in changes:
            px[x, y] = c
    return out


def shift_cell(im: Image.Image, dx: int, dy: int) -> Image.Image:
    if dx == 0 and dy == 0:
        return im.copy()
    out = empty_cell()
    out.alpha_composite(im, (dx, dy))
    return out


def head_stats(im: Image.Image, y1: int = 24) -> tuple[float, int]:
    """(head centroid x, top y) of opaque pixels in the top band."""
    px = im.load()
    sx = n = 0
    ymin = im.height
    for y in range(min(y1, im.height)):
        for x in range(im.width):
            if px[x, y][3] >= 128:
                sx += x
                n += 1
                ymin = min(ymin, y)
    return (sx / n if n else im.width / 2, ymin if n else 0)


def align_to_body(dressed: Image.Image, body: Image.Image) -> Image.Image:
    """Shift a dressed idle so the head lines up with the shared body."""
    bcx, by = head_stats(body)
    dcx, dy0 = head_stats(dressed)
    dx = int(round(bcx - dcx))
    dy = int(by - dy0)
    return shift_cell(dressed, dx, dy)


def color_dist(a: tuple[int, int, int], b: tuple[int, int, int]) -> int:
    return abs(a[0] - b[0]) + abs(a[1] - b[1]) + abs(a[2] - b[2])


def is_metal_highlight(c: tuple[int, int, int]) -> bool:
    """Bright steel that snapped onto a warm innkeeper cream."""
    if c == INK_RGB:
        return False
    from hero_warrior_art import sat
    y = luma(c)
    return y >= 130 and sat(c) <= 0.38


def gate_ok_loose(c: tuple[int, int, int], gate: str) -> bool:
    if gate_ok(c, gate):
        return True
    if c == INK_RGB:
        return False
    if is_metal_highlight(c) and gate in (
        "steel", "steel_gold", "steel_grip", "steel_gold_grip", "mail",
    ):
        return True
    return False


# ---------------------------------------------------------------------------
# Walk cycle: shear calves/boots without flipping toes.
# ---------------------------------------------------------------------------

def shear_boots(im: Image.Image, left_dx: int, right_dx: int, y0: int = 88) -> Image.Image:
    """Move the lower calves and boots with a smoothstep shear.

    In 3/4 view the left boot stays on the left of the image; a left-lead
    step is a modest inward/forward shift, not a side swap (that would
    point the toes the wrong way).
    """
    w, h = im.size
    px = im.load()
    ysamp = min(h - 1, y0 + 6)
    xs = sorted(x for x in range(w) if px[x, ysamp][3] >= 128)
    if len(xs) < 2:
        return im.copy()
    gap = max(range(len(xs) - 1), key=lambda i: xs[i + 1] - xs[i])
    split_cx = (xs[gap] + xs[gap + 1]) // 2
    moved: list[tuple[int, int, tuple[int, int, int, int], int]] = []
    for y in range(y0, h):
        t = (y - y0) / max(1, h - 1 - y0)
        t = t * t * (3 - 2 * t)
        for x in range(w):
            if px[x, y][3] < 8:
                continue
            dx = round((left_dx if x < split_cx else right_dx) * t)
            moved.append((x, y, px[x, y], dx))
    out = im.copy()
    op = out.load()
    for x, y, _, _ in moved:
        op[x, y] = (0, 0, 0, 0)
    for x, y, c, dx in moved:
        nx = x + dx
        if 0 <= nx < w:
            op[nx, y] = c
    return ink_outline(fill_small_holes(out, y0=y0, iters=4))


def author_walk_cycle(walk_r: Image.Image) -> dict[str, Image.Image]:
    """Four-frame walk from a authored right-contact plus sheared recoveries."""
    return {
        "walk_0": walk_r.copy(),
        "walk_1": shear_boots(walk_r, 6, -5),
        "walk_2": shear_boots(walk_r, 14, -12),
        "walk_3": shear_boots(walk_r, 8, -7),
    }


# ---------------------------------------------------------------------------
# Additive layer extract (body is never taken from the dressed sprite).
# ---------------------------------------------------------------------------

def extract_additive(im: Image.Image, guide: dict, body: Image.Image | None = None, diff_thresh: int = 54) -> dict[str, Image.Image]:
    """Cut gear overlays from a dressed idle. Body pixels are left alone.

    When a shared body is given (and the dressed sprite has been aligned to
    it), a pixel is gear if it is new (body is transparent) or its colour
    differs from the body by more than *diff_thresh*. It is then labelled
    with the usual region + colour guides, plus cream-snapped steel highlights.
    """
    w, h = im.size
    px = im.load()
    bp = body.load() if body is not None else None
    labels: list[list[str | None]] = [[None] * w for _ in range(h)]
    candidate = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 128:
                continue
            c = (r, g, b)
            if bp is not None:
                br, bg, bb, ba = bp[x, y]
                if ba >= 128 and color_dist(c, (br, bg, bb)) <= diff_thresh:
                    continue  # same as the undertunic / skin / hair
                # extensions (cloak, shield, sword) and covered body both count
                candidate[y][x] = True
            else:
                candidate[y][x] = True
            if c == INK_RGB:
                continue
            claimed = None
            for name in LAYER_ORDER:
                spec = guide.get(name)
                if not spec:
                    continue
                # Slightly expanded boxes for labelling (1 px) so rims count.
                if in_boxes(x, y, spec["boxes"]) and gate_ok_loose(c, spec["gate"]):
                    claimed = name
                    break
            labels[y][x] = claimed

    # Unlabelled candidates: inherit the nearest labelled gear in an 8-neighbour
    # vote, so a plate pixel that missed the gate still joins the chest, etc.
    for y in range(h):
        for x in range(w):
            if not candidate[y][x] or labels[y][x] is not None:
                continue
            votes: Counter[str] = Counter()
            for dx, dy, weight in (
                (-1, 0, 2), (1, 0, 2), (0, -1, 2), (0, 1, 2),
                (-1, -1, 1), (1, -1, 1), (-1, 1, 1), (1, 1, 1),
            ):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and labels[ny][nx]:
                    votes[labels[ny][nx]] += weight  # type: ignore[index]
            if votes:
                name = votes.most_common(1)[0][0]
                # Only join a layer if the pixel itself could belong there.
                # Stops the face inheriting "helm" and trousers inheriting "shield".
                if name in guide and (
                    gate_ok_loose(px[x, y][:3], guide[name]["gate"])
                    or px[x, y][:3] == INK_RGB
                ):
                    labels[y][x] = name

    # Ink (and leftover unlabelled ink) inherits the nearest gear label.
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 128 or labels[y][x] is not None:
                continue
            if (r, g, b) != INK_RGB and not candidate[y][x]:
                continue
            votes: Counter[str] = Counter()
            for dx, dy, weight in (
                (-1, 0, 2), (1, 0, 2), (0, -1, 2), (0, 1, 2),
                (-1, -1, 1), (1, -1, 1), (-1, 1, 1), (1, 1, 1),
            ):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and labels[ny][nx]:
                    votes[labels[ny][nx]] += weight  # type: ignore[index]
            if votes:
                labels[y][x] = votes.most_common(1)[0][0]

    layers: dict[str, Image.Image] = {}
    for name in guide:
        layer = empty_cell()
        lp = layer.load()
        for y in range(h):
            for x in range(w):
                if labels[y][x] == name:
                    lp[x, y] = px[x, y]
        layers[name] = _drop_drip(layer, name)
        if name == "helm":
            layers[name] = _strip_skin_and_tunic(layers[name])
        if name == "weapon":
            layers[name] = _keep_metal(layers[name], gold=True, grip=True)
        if name == "shield":
            layers[name] = _clip_shield(layers[name])
    return layers


def is_tunic(c: tuple[int, int, int]) -> bool:
    """Cream undertunic — not metal, not wood."""
    if c == INK_RGB:
        return False
    from hero_warrior_art import sat
    r, g, b = c
    y = luma(c)
    return y >= 110 and sat(c) <= 0.38 and r >= g >= b - 6


def _strip_skin_and_tunic(layer: Image.Image) -> Image.Image:
    """Drop face and shirt leftovers from a helm / pauldron layer."""
    out = layer.copy()
    op = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = op[x, y]
            if a < 128 or (r, g, b) == INK_RGB:
                continue
            if is_skin((r, g, b)) or is_tunic((r, g, b)):
                op[x, y] = (0, 0, 0, 0)
    return out


def _keep_metal(layer: Image.Image, gold: bool = False, grip: bool = False) -> Image.Image:
    """Drop skin, hair, tunic and trousers; keep steel / gold / ink / optional grip."""
    from hero_warrior_art import _grip as is_grip
    out = layer.copy()
    op = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = op[x, y]
            if a < 128:
                continue
            c = (r, g, b)
            if c == INK_RGB:
                continue
            ok = is_steel(c) or is_metal_highlight(c)
            if gold and is_gold(c):
                ok = True
            if grip and is_grip(c):
                ok = True
            if not ok:
                op[x, y] = (0, 0, 0, 0)
    # Drop ink that no longer touches metal.
    for y in range(h):
        for x in range(w):
            r, g, b, a = op[x, y]
            if a < 128 or (r, g, b) != INK_RGB:
                continue
            touch = False
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h:
                    cr, cg, cb, ca = op[nx, ny]
                    if ca >= 128 and (cr, cg, cb) != INK_RGB:
                        touch = True
                        break
            if not touch:
                op[x, y] = (0, 0, 0, 0)
    return out


def _clip_shield(layer: Image.Image) -> Image.Image:
    """Keep a disc around the shield boss; drop tunic and trouser drips."""
    w, h = layer.size
    px = layer.load()
    pts = [(x, y) for y in range(h) for x in range(w) if px[x, y][3] >= 128]
    if not pts:
        return layer
    steel_pts = [(x, y) for x, y in pts if is_steel(px[x, y][:3]) or is_gold(px[x, y][:3])]
    use = steel_pts or pts
    cx = sum(p[0] for p in use) / len(use)
    cy = sum(p[1] for p in use) / len(use)
    # Radius from metal / enamel / wood pixels only (ignore drips).
    core = []
    for x, y in pts:
        c = px[x, y][:3]
        if c == INK_RGB or is_steel(c) or is_gold(c) or is_wood(c) or _is_enamel(c):
            if not is_tunic(c):
                core.append((x, y))
    if not core:
        core = pts
    radius = max(((x - cx) ** 2 + (y - cy) ** 2) ** 0.5 for x, y in core) + 1.0
    # Cap at a sane shield size so a trouser drip cannot inflate the radius.
    radius = min(radius, 22.0)
    out = empty_cell()
    op = out.load()
    r2 = radius * radius
    for x, y in pts:
        if (x - cx) ** 2 + (y - cy) ** 2 > r2:
            continue
        c = px[x, y][:3]
        if is_tunic(c) or is_skin(c):
            continue
        op[x, y] = px[x, y]
    return out


def _drop_drip(layer: Image.Image, name: str) -> Image.Image:
    """Drop thin downward drips under the shield / sword (trouser leftovers)."""
    if name not in ("shield", "weapon"):
        return layer
    w, h = layer.size
    px = layer.load()
    # For each row below the main mass, drop runs narrower than 3 px
    # that hang off the bottom of the bounding box.
    ys = [y for y in range(h) for x in range(w) if px[x, y][3] >= 128]
    if not ys:
        return layer
    # Main mass: 90th percentile y
    ys_sorted = sorted(ys)
    y_cut = ys_sorted[int(len(ys_sorted) * 0.92)]
    out = layer.copy()
    op = out.load()
    for y in range(y_cut + 1, h):
        xs = [x for x in range(w) if op[x, y][3] >= 128]
        if not xs:
            continue
        # drop isolated thin columns
        if max(xs) - min(xs) <= 6 and len(xs) <= 8:
            for x in xs:
                op[x, y] = (0, 0, 0, 0)
    return out


def extract_pose_gear(im: Image.Image, pose: str) -> dict[str, Image.Image]:
    """Cut posed sword and shield. Flood stays inside an expanded box and
    never uses the character ink outline as a bridge (that ate the body)."""
    guide = POSE_GEAR_GUIDES[pose]
    w, h = im.size
    px = im.load()
    layers: dict[str, Image.Image] = {}
    for name, spec in guide.items():
        boxes = spec["boxes"]
        # Expand the author box by 4 px so a rim is not clipped, but do not
        # flood outside it — is_wood also matches trousers.
        exp = []
        for x0, y0, x1, y1 in boxes:
            exp.append((max(0, x0 - 4), max(0, y0 - 4), min(w, x1 + 4), min(h, y1 + 4)))
        seeds = []
        for y in range(h):
            for x in range(w):
                r, g, b, a = px[x, y]
                if a < 128 or (r, g, b) == INK_RGB:
                    continue
                if in_boxes(x, y, exp) and gate_ok_loose((r, g, b), spec["gate"]):
                    # For a wooden shield, skip skin; trousers inside the box
                    # are handled by taking a disc around the boss below.
                    if is_skin((r, g, b)):
                        continue
                    seeds.append((x, y))
        if name == "shield" and seeds:
            mask = _shield_disc(im, seeds, exp)
        else:
            mask = _flood_from(im, seeds, spec["gate"], clip_boxes=exp)
        layer = empty_cell()
        lp = layer.load()
        for y in range(h):
            for x in range(w):
                if mask[y][x]:
                    lp[x, y] = px[x, y]
        if name == "weapon":
            # Cream-snapped blade highlights missed by the steel gate.
            lp = layer.load()
            for y in range(h):
                for x in range(w):
                    if not in_boxes(x, y, exp):
                        continue
                    r, g, b, a = px[x, y]
                    if a < 128:
                        continue
                    if is_metal_highlight((r, g, b)) or (
                        gate_ok_loose((r, g, b), spec["gate"]) and not is_skin((r, g, b))
                    ):
                        if lp[x, y][3] < 128:
                            lp[x, y] = px[x, y]
            layer = _keep_metal(layer, gold=True, grip=True)
        layers[name] = _drop_drip(layer, name)
        if name == "shield":
            layers[name] = _clip_shield(_fill_layer_interior(layers[name]))
    return layers


def _shield_disc(im: Image.Image, seeds: list[tuple[int, int]], boxes: list[tuple[int, int, int, int]]) -> list[list[bool]]:
    """Take a filled disc around the shield boss so the field is complete."""
    w, h = im.size
    px = im.load()
    # Prefer a steel boss as the centre; otherwise the seed centroid.
    steel_pts = [(x, y) for x, y in seeds if is_steel(px[x, y][:3])]
    pts = steel_pts or seeds
    cx = sum(p[0] for p in pts) / len(pts)
    cy = sum(p[1] for p in pts) / len(pts)
    radius = max(((x - cx) ** 2 + (y - cy) ** 2) ** 0.5 for x, y in seeds) + 1.5
    mask = [[False] * w for _ in range(h)]
    r2 = radius * radius
    for y in range(h):
        for x in range(w):
            if (x - cx) ** 2 + (y - cy) ** 2 > r2:
                continue
            if not in_boxes(x, y, boxes):
                continue
            r, g, b, a = px[x, y]
            if a < 128:
                continue
            if is_skin((r, g, b)):
                continue
            mask[y][x] = True
    return mask


def _flood_from(
    im: Image.Image,
    seeds: list[tuple[int, int]],
    gate: str,
    clip_boxes: list[tuple[int, int, int, int]] | None = None,
) -> list[list[bool]]:
    w, h = im.size
    px = im.load()
    mask = [[False] * w for _ in range(h)]
    from collections import deque
    q = deque()
    for x, y in seeds:
        if not mask[y][x]:
            mask[y][x] = True
            q.append((x, y))
    while q:
        x, y = q.popleft()
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = x + dx, y + dy
            if not (0 <= nx < w and 0 <= ny < h) or mask[ny][nx]:
                continue
            if clip_boxes is not None and not in_boxes(nx, ny, clip_boxes):
                continue
            r, g, b, a = px[nx, ny]
            if a < 128 or (r, g, b) == INK_RGB:
                continue
            if is_skin((r, g, b)):
                continue
            if gate_ok_loose((r, g, b), gate):
                mask[ny][nx] = True
                q.append((nx, ny))
    # Add ink that touches accepted gear, still inside the clip boxes.
    add = []
    for y in range(h):
        for x in range(w):
            if mask[y][x]:
                continue
            r, g, b, a = px[x, y]
            if a < 128 or (r, g, b) != INK_RGB:
                continue
            if clip_boxes is not None and not in_boxes(x, y, clip_boxes):
                continue
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and mask[ny][nx]:
                    add.append((x, y))
                    break
    for x, y in add:
        mask[y][x] = True
    return mask


def _fill_layer_interior(layer: Image.Image) -> Image.Image:
    """Fill transparent holes that sit inside an opaque gear silhouette."""
    w, h = layer.size
    px = layer.load()
    # Flood transparent from the border; remaining transparent is interior.
    from collections import deque
    outside = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if px[x, y][3] < 128:
                outside[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if px[x, y][3] < 128 and not outside[y][x]:
                outside[y][x] = True
                q.append((x, y))
    while q:
        x, y = q.popleft()
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not outside[ny][nx] and px[nx, ny][3] < 128:
                outside[ny][nx] = True
                q.append((nx, ny))
    out = layer.copy()
    op = out.load()
    # Sample a mid colour from the layer to fill holes.
    cols = [op[x, y] for y in range(h) for x in range(w) if op[x, y][3] >= 200 and (op[x, y][0], op[x, y][1], op[x, y][2]) != INK_RGB]
    fill = cols[len(cols) // 2] if cols else (80, 60, 40, 255)
    for y in range(h):
        for x in range(w):
            if op[x, y][3] < 128 and not outside[y][x]:
                op[x, y] = fill
    return out


def subtract_layers(im: Image.Image, layers: dict[str, Image.Image]) -> Image.Image:
    """Remove gear pixels. Only inpaint bites in the remaining body, never
    grow the deleted shield / sword back as a ghost disc."""
    out = im.copy()
    op = out.load()
    w, h = out.size
    removed = [[False] * w for _ in range(h)]
    for layer in layers.values():
        lp = layer.load()
        for y in range(h):
            for x in range(w):
                if lp[x, y][3] >= 128:
                    op[x, y] = (0, 0, 0, 0)
                    removed[y][x] = True
    # Conservative close of body bites: a pixel is filled only when it already
    # has many surviving body neighbours (so the fill cannot crawl into the
    # empty shield disc).
    out = fill_small_holes(out, iters=6, min_nbs=3)
    op = out.load()
    for _ in range(5):
        changes = []
        for y in range(h):
            for x in range(w):
                if op[x, y][3] >= 128:
                    continue
                nbs = []
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, -1), (-1, 1), (1, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and op[nx, ny][3] >= 200:
                        c = op[nx, ny]
                        if (c[0], c[1], c[2]) != INK_RGB:
                            nbs.append(c)
                if len(nbs) >= 5:
                    nbs.sort(key=lambda c: c[0] + c[1] + c[2])
                    changes.append((x, y, nbs[len(nbs) // 2]))
        if not changes:
            break
        for x, y, c in changes:
            op[x, y] = c
    # Distance-limited fill of remaining bites, only inside the original
    # silhouette and not in the far-left shield wing (x left of the body).
    out = _fill_bites(out, im, removed)
    out = _drop_small_blobs(out, min_size=40)
    return ink_outline(out)


def _drop_small_blobs(im: Image.Image, min_size: int = 40) -> Image.Image:
    """Drop leftover shield fragments that are not attached to the body."""
    import collections
    w, h = im.size
    px = im.load()
    seen = [[False] * w for _ in range(h)]
    out = im.copy()
    op = out.load()
    for y in range(h):
        for x in range(w):
            if seen[y][x] or px[x, y][3] < 128:
                continue
            q = collections.deque([(x, y)])
            seen[y][x] = True
            cells = [(x, y)]
            while q:
                cx, cy = q.popleft()
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and px[nx, ny][3] >= 128:
                        seen[ny][nx] = True
                        q.append((nx, ny))
                        cells.append((nx, ny))
            if len(cells) < min_size:
                for cx, cy in cells:
                    op[cx, cy] = (0, 0, 0, 0)
    return out


def _fill_torso_gaps(im: Image.Image, y0: int = 32, y1: int = 70, max_gap: int = 28) -> Image.Image:
    """Close a shield-bite through the torso by filling short horizontal gaps."""
    out = im.copy()
    op = out.load()
    w, _h = out.size
    for y in range(y0, y1):
        xs = [x for x in range(w) if op[x, y][3] >= 128]
        if len(xs) < 2:
            continue
        xs.sort()
        for a, b in zip(xs, xs[1:]):
            gap = b - a - 1
            if 0 < gap <= max_gap:
                left = op[a, y]
                right = op[b, y]
                for i, x in enumerate(range(a + 1, b)):
                    t = (i + 1) / (gap + 1)
                    # prefer non-ink
                    src = right if (left[0], left[1], left[2]) == INK_RGB else left
                    if (right[0], right[1], right[2]) != INK_RGB and t > 0.5:
                        src = right
                    op[x, y] = src
    # a second vertical-ish pass: fill pixels with 3+ neighbours after the span fill
    return fill_small_holes(out, y0=y0, y1=y1, iters=4, min_nbs=3)


def _fill_bites(
    body: Image.Image,
    original: Image.Image,
    removed: list[list[bool]],
    max_dist: int = 14,
    rim: int = 3,
) -> Image.Image:
    """Fill holes next to surviving body. Pixels that belonged to the
    subtracted shield / sword are only filled within *rim* of the body,
    so the disc itself does not come back as a tunic ghost."""
    w, h = body.size
    op = body.load()
    src = original.load()
    from collections import deque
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
        if d >= max_dist:
            continue
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = x + dx, y + dy
            if not (0 <= nx < w and 0 <= ny < h) or dist[ny][nx] is not None:
                continue
            if src[nx, ny][3] < 128:
                continue
            cap = rim if removed[ny][nx] else max_dist
            if d + 1 > cap:
                continue
            dist[ny][nx] = d + 1
            color[ny][nx] = color[y][x]
            q.append((nx, ny))
    out = body.copy()
    dp = out.load()
    for y in range(h):
        for x in range(w):
            if dp[x, y][3] >= 128:
                continue
            if color[y][x] is not None:
                dp[x, y] = color[y][x]
    return out


def recolor_weapon_to_high(low_weapon: Image.Image, high_weapon: Image.Image) -> Image.Image:
    """Luma-map a low-tier (posed) sword onto the high-tier steel/gold palette."""
    pal: list[tuple[int, int, int]] = []
    hp = high_weapon.load()
    w, h = high_weapon.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = hp[x, y]
            if a < 128:
                continue
            c = (r, g, b)
            if c == INK_RGB:
                continue
            if is_steel(c) or is_gold(c):
                if c not in pal:
                    pal.append(c)
    if not pal:
        return low_weapon.copy()
    pal.sort(key=luma)
    out = low_weapon.copy()
    op = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = op[x, y]
            if a < 128 or (r, g, b) == INK_RGB:
                continue
            if not (is_steel((r, g, b)) or is_gold((r, g, b)) or is_wood((r, g, b))):
                continue
            # keep leather grip (wood-like hilt wrap) as-is
            if is_wood((r, g, b)) and not is_steel((r, g, b)):
                continue
            yv = luma((r, g, b))
            # pick nearest luma in high pal
            best = min(pal, key=lambda c: abs(luma(c) - yv))
            op[x, y] = (*best, a)
    return out


# ---------------------------------------------------------------------------
# Anchors
# ---------------------------------------------------------------------------

def _centroid(im: Image.Image, box: tuple[int, int, int, int], pred=None) -> tuple[int, int] | None:
    x0, y0, x1, y1 = box
    px = im.load()
    sx = sy = n = 0
    for y in range(max(0, y0), min(im.height, y1)):
        for x in range(max(0, x0), min(im.width, x1)):
            r, g, b, a = px[x, y]
            if a < 128:
                continue
            if pred and not pred((r, g, b)):
                continue
            sx += x
            sy += y
            n += 1
    if n == 0:
        return None
    return sx // n, sy // n


def measure_anchors(im: Image.Image) -> dict[str, list[int]]:
    """Head / torso / hand anchors on a body (or dressed) frame."""
    bbox = content_bbox(im) or (24, 2, 72, 108)
    x0, y0, x1, y1 = bbox
    cx = (x0 + x1) // 2
    head = _centroid(im, (x0, y0, x1, min(y0 + 28, y1))) or (cx, y0 + 12)
    torso = _centroid(im, (x0, y0 + 24, x1, y0 + 64)) or (cx, y0 + 44)
    # Hands: prefer skin in the lower-middle sides; fall back to any opaque.
    main = (
        _centroid(im, (cx + 4, 48, CELL_W, 90), pred=is_skin)
        or _centroid(im, (cx + 4, 48, CELL_W, 96))
        or (cx + 16, 68)
    )
    off = (
        _centroid(im, (0, 48, cx - 2, 90), pred=is_skin)
        or _centroid(im, (0, 48, cx - 2, 96))
        or (cx - 16, 64)
    )
    return {
        "head": [int(head[0]), int(head[1])],
        "torso": [int(torso[0]), int(torso[1])],
        "main_hand": [int(main[0]), int(main[1])],
        "off_hand": [int(off[0]), int(off[1])],
    }


def offset_layer(layer: Image.Image, dx: int, dy: int) -> Image.Image:
    if dx == 0 and dy == 0:
        return layer
    out = empty_cell()
    out.alpha_composite(layer, (dx, dy))
    return out


def composite_dressed(
    body: Image.Image,
    layers: dict[str, Image.Image],
    anchors_idle: dict[str, list[int]],
    anchors_pose: dict[str, list[int]],
    pose_gear: dict[str, Image.Image] | None = None,
) -> Image.Image:
    """Body + additive gear. Helm follows head; chest/shoulders/cloak follow torso;
    idle weapons follow the hands unless a pose-specific sword/shield is given."""
    out = empty_cell()
    dx_head = anchors_pose["head"][0] - anchors_idle["head"][0]
    dy_head = anchors_pose["head"][1] - anchors_idle["head"][1]
    dx_torso = anchors_pose["torso"][0] - anchors_idle["torso"][0]
    dy_torso = anchors_pose["torso"][1] - anchors_idle["torso"][1]
    dx_main = anchors_pose["main_hand"][0] - anchors_idle["main_hand"][0]
    dy_main = anchors_pose["main_hand"][1] - anchors_idle["main_hand"][1]
    dx_off = anchors_pose["off_hand"][0] - anchors_idle["off_hand"][0]
    dy_off = anchors_pose["off_hand"][1] - anchors_idle["off_hand"][1]

    def placed(name: str) -> Image.Image | None:
        if pose_gear and name in pose_gear:
            return pose_gear[name]
        layer = layers.get(name)
        if layer is None:
            return None
        if name == "helm":
            return offset_layer(layer, dx_head, dy_head)
        if name in ("chest", "shoulders", "cloak", "legs"):
            return offset_layer(layer, dx_torso, dy_torso)
        if name == "weapon":
            return offset_layer(layer, dx_main, dy_main)
        if name == "shield":
            return offset_layer(layer, dx_off, dy_off)
        return layer

    for name in DRAW_ORDER:
        if name == "body":
            out.alpha_composite(body)
            continue
        layer = placed(name)
        if layer is not None:
            out.alpha_composite(layer)
    return out


# ---------------------------------------------------------------------------
# Processing
# ---------------------------------------------------------------------------

def process_concepts(canonical: Image.Image, innkeeper: Image.Image) -> dict[str, Image.Image]:
    """Fit every v2 concept onto the canonical idle-none scale and palette."""
    # Scale is taken from the original high-res idle-none concept so new
    # poses share the approved body size. The canonical cell itself is kept.
    none_hi = load_rgba(ROOT / "ref/concepts/warrior_m_idle_none.png")
    scale = scale_for_target(none_hi, TARGET_H)
    raw: dict[str, Image.Image] = {}
    for key, path in CONCEPT_FILES.items():
        if not path.exists():
            raise FileNotFoundError(path)
        raw[key] = fit_cell(flood_knockout(load_rgba(path)), scale)
    pal = build_palette([innkeeper, canonical], list(raw.values()), max_colors=88)
    cells = {k: ink_outline(quantize(im, pal)) for k, im in raw.items()}
    return cells


# ---------------------------------------------------------------------------
# Sheets (phone-friendly ~1080 px wide, 3x nearest)
# ---------------------------------------------------------------------------

SCALE_SHEET = 3
TARGET_SHEET_W = 1080


def _sheet_canvas(w: int, h: int) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    sheet = Image.new("RGBA", (w, h), SHEET_BG)
    return sheet, ImageDraw.Draw(sheet)


def _fit_width(sheet: Image.Image, width: int = TARGET_SHEET_W) -> Image.Image:
    """Keep integer-scale art; pad or crop to about 1080 px, never resample sprites."""
    if sheet.width == width:
        return sheet
    if sheet.width < width:
        out = Image.new("RGBA", (width, sheet.height), SHEET_BG)
        out.alpha_composite(sheet, ((width - sheet.width) // 2, 0))
        return out
    # Slightly wider than 1080 is fine (a few cells at 3x overflow). Don't shrink.
    return sheet


def write_sheet_anim_strips(
    bodies: dict[str, Image.Image],
    dressed: dict[str, dict[str, Image.Image]],
    font,
) -> None:
    """One strip per animation: body, low, high at 3x. Long cycles wrap."""
    font = try_font(18)
    font_sm = try_font(14)
    font_title = try_font(22)
    groups: list[tuple[str, list[str]]] = [
        ("Idle", ["idle"]),
        ("Walk", ["walk_0", "walk_1", "walk_2", "walk_3"]),
        ("Attack", ["attack"]),
        ("Block", ["block"]),
        ("Dodge", ["dodge"]),
        ("Parry", ["parry"]),
        ("Hit (recoil)", ["hit"]),
        ("Death", ["death"]),
        ("Victory", ["victory"]),
    ]

    def cards_for(keys: list[str], by_tier_rows: bool = False) -> list[list[Image.Image]]:
        """Return rows of cards. Walk is grouped as body / low / high rows."""
        if by_tier_rows and len(keys) > 1:
            rows = []
            for tier, label in (("none", "body"), ("low", "low"), ("high", "high")):
                row = []
                for key in keys:
                    sprite = dressed[tier][key] if tier != "none" else bodies[key]
                    cap = f"{key.replace('_', ' ')}  {label}"
                    row.append(label_card(sprite, cap, scale=SCALE_SHEET, footer=32, font=font_sm))
                rows.append(row)
            return rows
        row = []
        for key in keys:
            for tier, label in (("none", "body"), ("low", "low"), ("high", "high")):
                sprite = dressed[tier][key] if tier != "none" else bodies[key]
                cap = f"{key.replace('_', ' ')}  {label}"
                row.append(label_card(sprite, cap, scale=SCALE_SHEET, footer=32, font=font_sm))
        return [row]

    all_rows: list[tuple[str, list[list[Image.Image]]]] = []
    for title, keys in groups:
        rows = cards_for(keys, by_tier_rows=(len(keys) > 1))
        all_rows.append((title, rows))
        gap = 8
        x0 = 16
        width = x0 + max(sum(c.width + gap for c in row) - gap for row in rows) + 16
        height = 56 + sum(row[0].height + 8 for row in rows) + 8
        sheet, draw = _sheet_canvas(width, height)
        draw.text((x0, 14), f"Warrior  —  {title}", font=font_title, fill=SHEET_LABEL)
        y = 48
        for row in rows:
            x = x0
            for card in row:
                sheet.alpha_composite(card, (x, y))
                x += card.width + gap
            y += row[0].height + 8
        fname = keys[0].split("_")[0]
        save_png(_fit_width(sheet), OUT2 / f"warrior_anim_{fname}.png")

    # Combined contact sheet, walk already wrapped so width stays phone-like.
    width = max(
        16 + max(sum(c.width + 8 for c in row) - 8 for row in rows) + 16
        for _, rows in all_rows
    )
    width = max(width, TARGET_SHEET_W)
    y = 64
    height = 64
    for _, rows in all_rows:
        height += 22
        for row in rows:
            height += row[0].height + 10
        height += 6
    height += 16
    sheet, draw = _sheet_canvas(width, height)
    draw.text((16, 16), "Warrior  —  animation set  (body / low / high)", font=font_title, fill=SHEET_LABEL)
    y = 64
    for title, rows in all_rows:
        draw.text((16, y), title, font=font, fill=SHEET_DIM)
        y += 22
        for row in rows:
            x = 16
            for card in row:
                sheet.alpha_composite(card, (x, y))
                x += card.width + 8
            y += row[0].height + 10
        y += 6
    save_png(_fit_width(sheet, width), OUT2 / "warrior_anim_all.png")


def write_sheet_gear_tiers(
    bodies: dict[str, Image.Image],
    dressed: dict[str, dict[str, Image.Image]],
    innkeeper: Image.Image,
    layers_low: dict[str, Image.Image],
    layers_high: dict[str, Image.Image],
) -> None:
    font = try_font(16)
    font_title = try_font(22)
    font_sm = try_font(14)
    # none / low / high + innkeeper, idle.
    cards = [
        label_card(bodies["idle"], "warrior  ·  none", scale=SCALE_SHEET, font=font),
        label_card(dressed["low"]["idle"], "warrior  ·  low", scale=SCALE_SHEET, font=font),
        label_card(dressed["high"]["idle"], "warrior  ·  high", scale=SCALE_SHEET, font=font),
        label_card(innkeeper, "innkeeper  (style ref)", scale=SCALE_SHEET, font=font),
    ]
    gap = 10
    width = 16 + sum(c.width + gap for c in cards) - gap + 16
    height = 64 + cards[0].height + 16
    sheet, draw = _sheet_canvas(width, height)
    draw.text((16, 14), "Warrior  —  gear tiers on the shared body", font=font_title, fill=SHEET_LABEL)
    x = 16
    for card in cards:
        sheet.alpha_composite(card, (x, 48))
        x += card.width + gap
    save_png(_fit_width(sheet), OUT2 / "warrior_gear_tiers.png")

    # Exploded layers.
    def layer_cards(title: str, layers: dict[str, Image.Image], body: Image.Image) -> list[Image.Image]:
        order = [n for n in ("cloak", "chest", "legs", "shoulders", "helm", "shield", "weapon") if n in layers]
        cards = [label_card(body, f"{title}  ·  body", scale=SCALE_SHEET, font=font_sm)]
        for name in order:
            cards.append(label_card(layers[name], f"{title}  ·  {name}", scale=SCALE_SHEET, font=font_sm))
        return cards

    low_cards = layer_cards("low", layers_low, bodies["idle"])
    high_cards = layer_cards("high", layers_high, bodies["idle"])
    width = max(
        16 + sum(c.width + 8 for c in low_cards) - 8 + 16,
        16 + sum(c.width + 8 for c in high_cards) - 8 + 16,
        TARGET_SHEET_W,
    )
    height = 56 + low_cards[0].height + 24 + high_cards[0].height + 20
    sheet, draw = _sheet_canvas(width, height)
    draw.text((16, 14), "Warrior  —  additive gear layers  (body is never punched)", font=font_title, fill=SHEET_LABEL)
    x, y = 16, 48
    for card in low_cards:
        sheet.alpha_composite(card, (x, y))
        x += card.width + 8
    x, y = 16, 48 + low_cards[0].height + 16
    for card in high_cards:
        sheet.alpha_composite(card, (x, y))
        x += card.width + 8
    save_png(_fit_width(sheet, width), OUT2 / "warrior_gear_layers.png")


def write_sheet_layer_qc(
    dressed_src: dict[str, Image.Image],
    rebuilt: dict[str, Image.Image],
) -> None:
    """Source idle vs body+layers rebuild, so leftovers are obvious."""
    font = try_font(16)
    font_title = try_font(22)
    cards = []
    for tier in ("low", "high"):
        cards.append(label_card(dressed_src[f"idle_{tier}"], f"{tier}  ·  source", scale=SCALE_SHEET, font=font))
        cards.append(label_card(rebuilt[tier], f"{tier}  ·  body + layers", scale=SCALE_SHEET, font=font))
    gap = 10
    width = 16 + sum(c.width + gap for c in cards) - gap + 16
    height = 64 + cards[0].height + 16
    sheet, draw = _sheet_canvas(width, height)
    draw.text((16, 14), "Warrior  —  layer rebuild vs source idle", font=font_title, fill=SHEET_LABEL)
    x = 16
    for card in cards:
        sheet.alpha_composite(card, (x, 48))
        x += card.width + gap
    save_png(_fit_width(sheet), OUT2 / "warrior_layer_rebuild.png")


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def main() -> None:
    OUT2.mkdir(parents=True, exist_ok=True)
    canonical = load_rgba(CANONICAL_BODY)
    innkeeper = load_rgba(INNKEEPER_IDLE)
    print("canonical colors", color_count(canonical), "bbox", content_bbox(canonical))

    cells = process_concepts(canonical, innkeeper)
    for k, im in cells.items():
        print(f"  {k:12} colors={color_count(im):3} bbox={content_bbox(im)}")

    bodies: dict[str, Image.Image] = {"idle": canonical}

    # Walk cycle from the right-contact concept.
    bodies.update(author_walk_cycle(cells["walk_r"]))

    # Combat / reaction poses: strip baked low-tier sword & shield from
    # attack and block so the body can take either tier of pose gear.
    pose_gear_low: dict[str, dict[str, Image.Image]] = {}
    for pose in ("attack", "block"):
        gear = extract_pose_gear(cells[pose], pose)
        pose_gear_low[pose] = gear
        bodies[pose] = subtract_layers(cells[pose], gear)
        print(f"  stripped {pose}: body colors={color_count(bodies[pose])}")

    for pose in ("dodge", "parry", "hit", "death", "victory"):
        bodies[pose] = cells[pose]

    # Align dressed idles to the canonical body, then cut additive layers.
    cells["idle_low"] = align_to_body(cells["idle_low"], canonical)
    cells["idle_high"] = align_to_body(cells["idle_high"], canonical)
    layers = {
        "low": extract_additive(cells["idle_low"], LAYER_GUIDES["low"], body=canonical),
        "high": extract_additive(cells["idle_high"], LAYER_GUIDES["high"], body=canonical),
    }
    for tier, L in layers.items():
        print(f"  {tier} layers:", {n: color_count(im) for n, im in L.items()})

    # High-tier versions of the posed weapons: luma-map onto the high sword.
    pose_gear_high: dict[str, dict[str, Image.Image]] = {}
    high_w = layers["high"].get("weapon")
    high_s = layers["high"].get("shield")
    for pose, gear in pose_gear_low.items():
        high: dict[str, Image.Image] = {}
        if "weapon" in gear and high_w is not None:
            high["weapon"] = recolor_weapon_to_high(gear["weapon"], high_w)
        if "shield" in gear and high_s is not None:
            # Keep the posed kite/round shape; recolor low wood shield is wrong
            # for high (blue kite). For attack/block we only generated a round
            # wooden shield, so high uses the same posed shape with a blue/gold
            # recolor from the high idle shield palette.
            high["shield"] = _recolor_shield_to_high(gear["shield"], high_s)
        pose_gear_high[pose] = high

    # Anchors on each body frame, with hand-tuned grips for poses the
    # centroid heuristic misses (raised sword, victory fists, slumped death).
    anchors = {name: measure_anchors(im) for name, im in bodies.items()}
    ANCHOR_OVERRIDES = {
        "idle": {"head": [49, 14], "torso": [47, 46], "main_hand": [66, 70], "off_hand": [28, 64]},
        "attack": {"head": [58, 19], "torso": [47, 44], "main_hand": [72, 26], "off_hand": [22, 54]},
        "block": {"main_hand": [62, 64], "off_hand": [28, 50]},
        "victory": {"main_hand": [68, 28], "off_hand": [28, 18]},
        "death": {"main_hand": [70, 88], "off_hand": [32, 88]},
        "parry": {"main_hand": [70, 44], "off_hand": [36, 44]},
        "hit": {"main_hand": [64, 62], "off_hand": [30, 58]},
        "dodge": {"main_hand": [70, 58], "off_hand": [26, 62]},
    }
    for name, ov in ANCHOR_OVERRIDES.items():
        if name in anchors:
            anchors[name].update(ov)
    print("anchors:")
    for name, a in anchors.items():
        print(f"  {name:10} {a}")

    # Dressed previews for every pose × tier.
    dressed: dict[str, dict[str, Image.Image]] = {"low": {}, "high": {}}
    for tier in ("low", "high"):
        for name, body in bodies.items():
            pg = None
            if name in ("attack", "block"):
                pg = pose_gear_high[name] if tier == "high" else pose_gear_low[name]
            dressed[tier][name] = composite_dressed(
                body, layers[tier], anchors["idle"], anchors[name], pose_gear=pg
            )

    # Idle rebuild vs source (layer QC).
    rebuilt = {tier: dressed[tier]["idle"] for tier in ("low", "high")}

    # --- write assets ---
    # Body frames.
    for name, im in bodies.items():
        save_png(im, ASSETS / "body" / f"m_{name}.png")
        save_png(im, ART_SRC / "body" / f"m_{name}.png")
    # Canonical idle also stays at the historical filenames.
    save_png(bodies["idle"], ASSETS / "body" / "m_idle.png")
    save_png(bodies["idle"], ASSETS / "frames" / "m_idle_none.png")
    save_png(bodies["idle"], ART_SRC / "frames" / "m_idle_none.png")

    # Dressed preview frames (idle + every pose, both tiers).
    for tier in ("low", "high"):
        for name, im in dressed[tier].items():
            save_png(im, ASSETS / "frames" / f"m_{name}_{tier}.png")
            save_png(im, ART_SRC / "frames" / f"m_{name}_{tier}.png")

    # Additive layers (no body).
    for tier, L in layers.items():
        for name, im in L.items():
            save_png(im, ASSETS / "layers" / tier / f"{name}.png")
            save_png(im, ART_SRC / "layers" / tier / f"{name}.png")
    for pose, gear in pose_gear_low.items():
        for name, im in gear.items():
            save_png(im, ASSETS / "layers" / "pose" / f"{pose}_{name}.png")
            save_png(im, ART_SRC / "layers" / "pose" / f"{pose}_{name}.png")
    for pose, gear in pose_gear_high.items():
        for name, im in gear.items():
            save_png(im, ASSETS / "layers" / "pose" / f"{pose}_{name}_high.png")
            save_png(im, ART_SRC / "layers" / "pose" / f"{pose}_{name}_high.png")

    # Anchor table.
    table = {
        "version": 2,
        "cell": [CELL_W, CELL_H],
        "facing": "right",
        "sides": {"shield": "left", "weapon": "right"},
        "layer_order": list(DRAW_ORDER),
        "idle_ref": "idle",
        "anchor_use": {
            "helm": "head",
            "chest": "torso",
            "shoulders": "torso",
            "cloak": "torso",
            "legs": "torso",
            "weapon": "main_hand",
            "shield": "off_hand",
        },
        "frames": anchors,
        "pose_layers": {
            "attack": {
                "low": {
                    "weapon": "layers/pose/attack_weapon.png",
                    "shield": "layers/pose/attack_shield.png",
                },
                "high": {
                    "weapon": "layers/pose/attack_weapon_high.png",
                    "shield": "layers/pose/attack_shield_high.png",
                },
            },
            "block": {
                "low": {
                    "weapon": "layers/pose/block_weapon.png",
                    "shield": "layers/pose/block_shield.png",
                },
                "high": {
                    "weapon": "layers/pose/block_weapon_high.png",
                    "shield": "layers/pose/block_shield_high.png",
                },
            },
        },
        "notes": (
            "Shared undertunic body is body/m_idle.png (and the pose bodies). "
            "Gear is additive. Walk_2 is a recovery / left-weight plant authored "
            "by shearing the right-contact calves; thighs still lean with the "
            "original stride. Female art is unchanged from the earlier proto."
        ),
    }
    for path in (ASSETS / "anchors.json", ART_SRC / "anchors.json"):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(table, indent=2) + "\n")

    # Sheets.
    write_sheet_anim_strips(bodies, dressed, try_font(16))
    write_sheet_gear_tiers(bodies, dressed, innkeeper, layers["low"], layers["high"])
    write_sheet_layer_qc(cells, rebuilt)
    print("wrote assets + out2/")


def _recolor_shield_to_high(low_shield: Image.Image, high_shield: Image.Image) -> Image.Image:
    """Map a posed wooden shield onto the high enamel/gold palette by luma."""
    pal_steel: list[tuple[int, int, int]] = []
    pal_enamel: list[tuple[int, int, int]] = []
    pal_gold: list[tuple[int, int, int]] = []
    hp = high_shield.load()
    w, h = high_shield.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = hp[x, y]
            if a < 128 or (r, g, b) == INK_RGB:
                continue
            c = (r, g, b)
            if is_gold(c):
                pal_gold.append(c)
            elif _is_enamel(c):
                pal_enamel.append(c)
            elif is_steel(c):
                pal_steel.append(c)
    # unique, sort by luma
    def uniq(cs: list[tuple[int, int, int]]) -> list[tuple[int, int, int]]:
        out: list[tuple[int, int, int]] = []
        for c in cs:
            if c not in out:
                out.append(c)
        return sorted(out, key=luma)

    pal_steel, pal_enamel, pal_gold = uniq(pal_steel), uniq(pal_enamel), uniq(pal_gold)
    out = low_shield.copy()
    op = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = op[x, y]
            if a < 128 or (r, g, b) == INK_RGB:
                continue
            c = (r, g, b)
            yv = luma(c)
            if is_steel(c) and pal_steel:
                best = min(pal_steel, key=lambda p: abs(luma(p) - yv))
                op[x, y] = (*best, a)
            elif is_wood(c) and pal_enamel:
                # field of the shield becomes enamel; keep a gold rim later
                best = min(pal_enamel, key=lambda p: abs(luma(p) - yv))
                op[x, y] = (*best, a)
            elif is_gold(c) and pal_gold:
                best = min(pal_gold, key=lambda p: abs(luma(p) - yv))
                op[x, y] = (*best, a)
    return out


def _is_enamel(c: tuple[int, int, int]) -> bool:
    r, g, b = c
    return b > r + 8 and b > g and b >= 48


if __name__ == "__main__":
    main()
