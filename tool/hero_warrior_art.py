#!/usr/bin/env python3
"""Warrior prototype in the innkeeper (folk row 1) style.

The live hero rig is a 128×128 chibi cut-out and is left untouched. This
tool authors a 96×112 warrior (same cell as folk.png) with a dark ink
outline, a shared ~70–90 colour palette that keeps the innkeeper colours,
and separate gear overlays for helm, chest, shoulders, cloak, main-hand
weapon and off-hand shield.

Workflow, matching town art:
  1. Concept figures are fitted into a 96×112 cell, feet on the same
     baseline as the innkeeper, at the same figure height (~106 px).
  2. Colours snap to a reserved innkeeper palette plus a small steel /
     gold / enamel set. Ink is always (32, 22, 18).
  3. A 1 px ink contour is applied on transparent neighbours.
  4. Idle low / high frames are split into body + gear layers that
     recompose to the authored frame. Attack, block and hit are stored
     as full authored frames (gear baked).
  5. Preview sheets (and optional town / fight composites) are written
     as nearest-neighbour 3× images, about 1080 px wide.

Deterministic: no RNG. Render-only: nothing is hooked into HeroRigPainter.

Usage:
  python3 tool/hero_warrior_art.py --from-concepts
  python3 tool/hero_warrior_art.py --out /path/to/out
"""
from __future__ import annotations

import argparse
import shutil
import sys
from collections import Counter, defaultdict, deque
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

INK = (32, 22, 18, 255)
INK_RGB = (32, 22, 18)
CELL_W = 96
CELL_H = 112
# Innkeeper idle bbox is (20, 2, 77, 108) — 106 px tall, 4 px foot pad.
TARGET_H = 106
FOOT_PAD = 4
BASELINE_Y = CELL_H - FOOT_PAD  # 108

# Soft dark backdrop used on preview sheets (opaque, not the sprite ink).
SHEET_BG = (16, 12, 10, 255)
SHEET_PANEL = (28, 22, 18, 255)
SHEET_LABEL = (220, 200, 170, 255)
SHEET_DIM = (140, 120, 100, 255)
SHEET_RULE = (64, 48, 36, 255)

CONCEPT_NAMES = {
    "m_idle_none": "warrior_m_idle_none.png",
    "m_idle_low": "warrior_m_idle_low.png",
    "m_idle_high": "warrior_m_idle_high.png",
    "m_attack_high": "warrior_m_attack_high.png",
    "m_block_high": "warrior_m_block_high.png",
    "m_hit_high": "warrior_m_hit_high.png",
    "f_idle_none": "warrior_f_idle_none.png",
    "f_idle_high": "warrior_f_idle_high.png",
}

MALE_KEYS = [
    "m_idle_none",
    "m_idle_low",
    "m_idle_high",
    "m_attack_high",
    "m_block_high",
    "m_hit_high",
]
FEMALE_KEYS = ["f_idle_none", "f_idle_high"]

LOW_LAYERS = ("helm", "chest", "shoulders", "weapon", "shield")
HIGH_LAYERS = ("cloak", "helm", "chest", "shoulders", "weapon", "shield")
# Draw order, back to front, when rebuilding a dressed frame.
STACK_ORDER = (
    "cloak",
    "body",
    "chest",
    "shoulders",
    "helm",
    "weapon",
    "shield",
)


def repo_root() -> Path:
    return Path(__file__).resolve().parent.parent


def rgba(c: tuple[int, ...]) -> tuple[int, int, int, int]:
    return c if len(c) == 4 else (c[0], c[1], c[2], 255)


def dist2(a: tuple[int, int, int], b: tuple[int, int, int]) -> int:
    return (a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2


def luma(c: tuple[int, int, int]) -> float:
    r, g, b = c
    return 0.299 * r + 0.587 * g + 0.114 * b


def sat(c: tuple[int, int, int]) -> float:
    r, g, b = c
    mx, mn = max(r, g, b), min(r, g, b)
    return (mx - mn) / mx if mx else 0.0


def unique_colors(im: Image.Image, alpha: int = 128) -> list[tuple[int, int, int]]:
    seen: dict[tuple[int, int, int], None] = {}
    for p in im.getdata():
        if p[3] >= alpha:
            seen.setdefault(p[:3], None)
    return list(seen.keys())


def color_count(im: Image.Image, alpha: int = 128) -> int:
    return len(unique_colors(im, alpha))


def content_bbox(im: Image.Image, alpha: int = 16) -> tuple[int, int, int, int] | None:
    px = im.load()
    xs: list[int] = []
    ys: list[int] = []
    w, h = im.size
    for y in range(h):
        for x in range(w):
            if px[x, y][3] >= alpha:
                xs.append(x)
                ys.append(y)
    if not xs:
        return None
    return (min(xs), min(ys), max(xs) + 1, max(ys) + 1)


def flood_knockout(im: Image.Image, thresh: int = 16) -> Image.Image:
    """Clear near-black pixels connected to the image edge. Keeps dark ink."""
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()

    def is_bg(x: int, y: int) -> bool:
        r, g, b, a = px[x, y]
        return a < 8 or (r < thresh and g < thresh and b < thresh)

    seen = [[False] * w for _ in range(h)]
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        q.append((x, 0))
        q.append((x, h - 1))
    for y in range(h):
        q.append((0, y))
        q.append((w - 1, y))
    while q:
        x, y = q.popleft()
        if x < 0 or y < 0 or x >= w or y >= h or seen[y][x]:
            continue
        seen[y][x] = True
        if not is_bg(x, y):
            continue
        px[x, y] = (0, 0, 0, 0)
        q.append((x - 1, y))
        q.append((x + 1, y))
        q.append((x, y - 1))
        q.append((x, y + 1))
    return im


def fit_cell(
    im: Image.Image,
    scale: float,
    cell: tuple[int, int] = (CELL_W, CELL_H),
    baseline: int = BASELINE_Y,
) -> Image.Image:
    """Scale with LANCZOS and sit the feet on the innkeeper baseline."""
    im = flood_knockout(im)
    bb = content_bbox(im)
    if bb is None:
        return Image.new("RGBA", cell, (0, 0, 0, 0))
    im = im.crop(bb)
    w, h = im.size
    nw = max(1, round(w * scale))
    nh = max(1, round(h * scale))
    im = im.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", cell, (0, 0, 0, 0))
    x = (cell[0] - nw) // 2
    y = baseline - nh
    # Allow a raised weapon to clip at the top rather than shrinking the body.
    canvas.alpha_composite(im, (x, y))
    return canvas


def scale_for_target(im: Image.Image, target_h: int = TARGET_H) -> float:
    im = flood_knockout(im.copy())
    bb = content_bbox(im)
    if bb is None:
        return 1.0
    h = bb[3] - bb[1]
    return target_h / h if h else 1.0


def nearest(c: tuple[int, int, int], pal: list[tuple[int, int, int]]) -> tuple[int, int, int]:
    best = pal[0]
    bd = 10**9
    for p in pal:
        d = dist2(c, p)
        if d < bd:
            bd = d
            best = p
            if d == 0:
                break
    return best


def build_palette(
    reserved_ims: list[Image.Image],
    extra_ims: list[Image.Image],
    max_colors: int = 88,
    snap: int = 16,
) -> list[tuple[int, int, int]]:
    """Keep every innkeeper colour, then add steel / gold leftovers."""
    reserved: list[tuple[int, int, int]] = []
    seen: set[tuple[int, int, int]] = set()
    if INK_RGB not in seen:
        reserved.append(INK_RGB)
        seen.add(INK_RGB)
    for im in reserved_ims:
        for c in unique_colors(im):
            if c not in seen:
                reserved.append(c)
                seen.add(c)
    leftovers: list[tuple[int, int, int]] = []
    snap2 = snap * snap
    for im in extra_ims:
        for p in im.getdata():
            if p[3] < 128:
                continue
            c = p[:3]
            if c in seen:
                continue
            if any(dist2(c, r) <= snap2 for r in reserved):
                continue
            leftovers.append(c)
    budget = max(8, max_colors - len(reserved))
    extras: list[tuple[int, int, int]] = []
    if leftovers:
        uniq = list(dict.fromkeys(leftovers))
        if len(uniq) <= budget:
            extras = uniq
        else:
            packed = Image.new("RGB", (len(leftovers), 1))
            packed.putdata(leftovers)
            q = packed.quantize(colors=budget, method=Image.Quantize.MEDIANCUT)
            pal = q.getpalette() or []
            used = set(q.getdata())
            for i in used:
                extras.append((pal[i * 3], pal[i * 3 + 1], pal[i * 3 + 2]))
    out = reserved + [c for c in extras if c not in seen]
    return out[:max_colors]


def quantize(im: Image.Image, pal: list[tuple[int, int, int]]) -> Image.Image:
    out = im.copy()
    px = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 64:
                px[x, y] = (0, 0, 0, 0)
            else:
                p = nearest((r, g, b), pal)
                px[x, y] = (p[0], p[1], p[2], 255)
    return out


def ink_outline(im: Image.Image, ink: tuple[int, int, int, int] = INK) -> Image.Image:
    """Paint ink on any transparent pixel that touches an opaque neighbour."""
    w, h = im.size
    src = im.copy()
    sp = src.load()
    dp = im.load()
    for y in range(h):
        for x in range(w):
            if sp[x, y][3] >= 128:
                # Snap very dark edge-ish fills toward ink so the contour holds.
                r, g, b, a = sp[x, y]
                if r <= 40 and g <= 30 and b <= 26 and luma((r, g, b)) < 30:
                    dp[x, y] = ink
                continue
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and sp[nx, ny][3] >= 128:
                    dp[x, y] = ink
                    break
    return im


def process_cell(im: Image.Image, scale: float, pal: list[tuple[int, int, int]]) -> Image.Image:
    return ink_outline(quantize(fit_cell(im, scale), pal))


def is_steel(c: tuple[int, int, int]) -> bool:
    """Grey / warm-grey metal, including highlights remapped onto the
    innkeeper palette (those highlights read slightly creamy)."""
    r, g, b = c
    if c == INK_RGB:
        return False
    s = sat(c)
    y = luma(c)
    if y < 28:
        return False
    if s <= 0.28 and abs(r - g) <= 40 and abs(g - b) <= 45:
        return True
    # Darker steel that snapped to a warm taupe.
    if s <= 0.42 and abs(r - g) <= 28 and r >= g - 2 and g >= b - 6 and y <= 100:
        return True
    return False


def is_gold(c: tuple[int, int, int]) -> bool:
    r, g, b = c
    return r >= 120 and g >= 72 and b <= 96 and r > b + 36 and g > b + 16 and r >= g


def is_enamel_blue(c: tuple[int, int, int]) -> bool:
    r, g, b = c
    return b > r + 8 and b > g and b >= 48 and sat(c) >= 0.18


def is_cloak_brown(c: tuple[int, int, int]) -> bool:
    r, g, b = c
    if c == INK_RGB:
        return False
    y = luma(c)
    # Dark-mid warm brown, not skin (lighter, pinker) and not pale shirt.
    if not (r > g >= b - 4 and r - b >= 18):
        return False
    if y < 28 or y > 120:
        return False
    if r >= 170 and g >= 120:
        return False
    return sat(c) >= 0.18


def is_wood(c: tuple[int, int, int]) -> bool:
    r, g, b = c
    y = luma(c)
    if c == INK_RGB:
        return False
    # Oak / leather: warm orange-brown, mid luma.
    return r > g > b and r - b >= 24 and 40 <= y <= 150 and sat(c) >= 0.2


def _label_grid(w: int, h: int) -> list[list[str | None]]:
    return [[None] * w for _ in range(h)]



# Region boxes are (x0, y0, x1, y1) on the 96×112 cell, tuned against the
# authored idle frames. Greaves and gauntlets stay on the body — the proto
# only splits the requested slots. First claim wins.
LAYER_ORDER = ("shield", "weapon", "helm", "shoulders", "cloak", "chest")

LAYER_GUIDES: dict[str, dict] = {
    "m_idle_low": {
        "helm": {"boxes": [(36, 0, 64, 23), (44, 22, 56, 26)], "gate": "steel"},
        "shoulders": {"boxes": [(22, 22, 38, 40), (56, 22, 72, 40)], "gate": "steel"},
        "chest": {"boxes": [(32, 28, 62, 62)], "gate": "mail"},
        "weapon": {"boxes": [(28, 58, 40, 72), (30, 66, 50, 96)], "gate": "steel_grip"},
        "shield": {"boxes": [(58, 38, 84, 76)], "gate": "wood_steel"},
    },
    "m_idle_high": {
        "helm": {"boxes": [(36, 0, 64, 26)], "gate": "steel_gold"},
        "shoulders": {"boxes": [(14, 16, 38, 44), (56, 16, 80, 48)], "gate": "steel_gold"},
        "chest": {"boxes": [(32, 22, 64, 64)], "gate": "steel_gold"},
        "weapon": {"boxes": [(64, 58, 76, 72), (68, 66, 88, 108)], "gate": "steel_gold_grip"},
        "shield": {"boxes": [(14, 36, 42, 80)], "gate": "enamel"},
        "cloak": {
            "boxes": [(10, 40, 30, 98), (62, 50, 80, 94), (28, 80, 62, 96)],
            "gate": "cloak",
        },
    },
    "f_idle_high": {
        "helm": {"boxes": [(36, 0, 66, 24)], "gate": "steel_gold"},
        "shoulders": {"boxes": [(18, 16, 38, 42), (56, 16, 80, 46)], "gate": "steel_gold"},
        "chest": {"boxes": [(32, 22, 64, 60)], "gate": "steel_gold"},
        "weapon": {"boxes": [(66, 36, 88, 108)], "gate": "steel_gold_grip"},
        "shield": {"boxes": [(14, 36, 44, 80)], "gate": "enamel"},
        "cloak": {
            "boxes": [(10, 46, 30, 98), (64, 56, 82, 94)],
            "gate": "cloak",
        },
    },
}


def _grip(c: tuple[int, int, int]) -> bool:
    """Leather wrap on a sword hilt — warm brown, mid-dark."""
    r, g, b = c
    y = luma(c)
    return r > g > b and r - b >= 16 and 30 <= y <= 110


def in_boxes(x: int, y: int, boxes: list[tuple[int, int, int, int]]) -> bool:
    for x0, y0, x1, y1 in boxes:
        if x0 <= x < x1 and y0 <= y < y1:
            return True
    return False


def is_skin(c: tuple[int, int, int]) -> bool:
    r, g, b = c
    if c == INK_RGB:
        return False
    y = luma(c)
    return r > g > b and r >= 90 and sat(c) >= 0.25 and y >= 50 and (r - b) >= 30


def is_mail(c: tuple[int, int, int]) -> bool:
    """Dark taupe / grey gambeson or flat mail, not skin and not bright steel."""
    if c == INK_RGB or is_skin(c):
        return False
    r, g, b = c
    y = luma(c)
    if y < 26 or y > 88:
        return False
    if is_steel(c) or (sat(c) <= 0.50 and abs(r - g) <= 24 and 28 <= y <= 80):
        return True
    # Warm dark taupe used on the low-tier hauberk: (67,60,42), (50,40,28).
    if r >= g >= b - 2 and 28 <= y <= 80 and (r - b) <= 36 and sat(c) <= 0.55:
        return True
    return False


def gate_ok(c: tuple[int, int, int], gate: str) -> bool:
    if c == INK_RGB:
        return False
    if is_skin(c) and gate not in ("enamel",):
        return False
    if gate == "steel":
        return is_steel(c)
    if gate == "steel_gold":
        return is_steel(c) or is_gold(c)
    if gate == "steel_grip":
        return is_steel(c) or _grip(c)
    if gate == "steel_gold_grip":
        return is_steel(c) or is_gold(c) or _grip(c)
    if gate == "mail":
        return is_mail(c)
    if gate == "wood_steel":
        return is_wood(c) or is_steel(c) or is_gold(c)
    if gate == "enamel":
        return is_enamel_blue(c) or is_gold(c)
    if gate == "cloak":
        return is_cloak_brown(c) and not is_gold(c)
    return False


def extract_layers(im: Image.Image, key: str) -> dict[str, Image.Image]:
    """Split a dressed idle frame into body + gear layers.

    Labels use per-frame region boxes plus a colour gate. A back-to-front
    stack rebuilds the authored pixels. Layers are authored against this
    frame; they will not sit perfectly on a different body.
    """
    guide = LAYER_GUIDES[key]
    w, h = im.size
    px = im.load()
    labels = _label_grid(w, h)

    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 128:
                continue
            c = (r, g, b)
            if c == INK_RGB:
                continue
            claimed = None
            for name in LAYER_ORDER:
                spec = guide.get(name)
                if not spec:
                    continue
                if in_boxes(x, y, spec["boxes"]) and gate_ok(c, spec["gate"]):
                    claimed = name
                    break
            labels[y][x] = claimed or "body"

    # Ink inherits the nearest non-ink label (4-neighbour, then 8).
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 128 or labels[y][x] is not None:
                continue
            votes: Counter[str] = Counter()
            for dx, dy, weight in (
                (-1, 0, 2), (1, 0, 2), (0, -1, 2), (0, 1, 2),
                (-1, -1, 1), (1, -1, 1), (-1, 1, 1), (1, 1, 1),
            ):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and labels[ny][nx]:
                    votes[labels[ny][nx]] += weight  # type: ignore[index]
            labels[y][x] = votes.most_common(1)[0][0] if votes else "body"

    needed = ("body",) + tuple(n for n in LAYER_ORDER if n in guide)
    layers: dict[str, Image.Image] = {}
    for name in needed:
        layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        lp = layer.load()
        for y in range(h):
            for x in range(w):
                if labels[y][x] == name:
                    lp[x, y] = px[x, y]
        layers[name] = layer
    return layers


def composite_stack(layers: dict[str, Image.Image]) -> Image.Image:
    cell = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    for name in STACK_ORDER:
        if name in layers:
            cell.alpha_composite(layers[name])
    return cell


def nn(im: Image.Image, scale: int) -> Image.Image:
    return im.resize((im.width * scale, im.height * scale), Image.Resampling.NEAREST)


def try_font(size: int) -> ImageFont.ImageFont:
    for path in (
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
    ):
        if Path(path).exists():
            return ImageFont.truetype(path, size=size)
    return ImageFont.load_default()


def _text_size(draw: ImageDraw.ImageDraw, text: str, font: ImageFont.ImageFont) -> tuple[int, int]:
    box = draw.textbbox((0, 0), text, font=font)
    return box[2] - box[0], box[3] - box[1]


def label_card(
    sprite: Image.Image,
    caption: str,
    scale: int = 3,
    card_w: int | None = None,
    footer: int = 36,
    font: ImageFont.ImageFont | None = None,
) -> Image.Image:
    sp = nn(sprite, scale)
    font = font or try_font(16)
    w = card_w or max(sp.width + 16, 200)
    h = sp.height + footer + 12
    card = Image.new("RGBA", (w, h), SHEET_PANEL)
    x = (w - sp.width) // 2
    card.alpha_composite(sp, (x, 8))
    draw = ImageDraw.Draw(card)
    tw, th = _text_size(draw, caption, font)
    draw.text(((w - tw) // 2, sp.height + 12), caption, font=font, fill=SHEET_LABEL)
    return card


def paste_row(sheet: Image.Image, cards: list[Image.Image], y: int, gap: int = 8, x0: int = 16) -> int:
    x = x0
    h = 0
    for card in cards:
        sheet.alpha_composite(card, (x, y))
        x += card.width + gap
        h = max(h, card.height)
    return y + h


def save_png(im: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, format="PNG", optimize=True, compress_level=9)


def load_rgba(path: Path) -> Image.Image:
    return Image.open(path).convert("RGBA")


def process_all(concepts: dict[str, Image.Image], innkeeper: Image.Image) -> dict[str, Image.Image]:
    # Same scale for every male pose so a raised sword does not shrink the body.
    male_scale = scale_for_target(concepts["m_idle_none"])
    # High gear adds a helm crest / cloak; keep the body scale from the undertunic
    # but if the idle-high figure (including cloak) would clip badly we still
    # use the undertunic scale.
    female_scale = scale_for_target(concepts["f_idle_none"])

    fitted: dict[str, Image.Image] = {}
    for key in MALE_KEYS:
        fitted[key] = fit_cell(concepts[key], male_scale)
    for key in FEMALE_KEYS:
        fitted[key] = fit_cell(concepts[key], female_scale)

    pal = build_palette([innkeeper], list(fitted.values()), max_colors=88)
    cells = {key: ink_outline(quantize(im, pal)) for key, im in fitted.items()}
    return cells, pal  # type: ignore[return-value]


# process_all annotation is messy because I changed return — fix in a clean way below.


def fit_current(im: Image.Image) -> Image.Image:
    """Fit a current-game 128/256 warrior render into the same 96×112 cell."""
    # Knock out the common dark preview backdrop if present, else use alpha.
    im = im.convert("RGBA")
    px = im.load()
    w, h = im.size
    # Audit renders used an opaque 0x1A1410 backdrop.
    bg = (0x1A, 0x14, 0x10)
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 8 or dist2((r, g, b), bg) <= 9:
                px[x, y] = (0, 0, 0, 0)
    bb = content_bbox(im)
    if bb is None:
        return Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    crop = im.crop(bb)
    scale = TARGET_H / crop.height
    return fit_cell(crop, 1.0) if False else (
        # reuse fit_cell's placement: temporarily skip flood (already clear)
        _place(crop, scale)
    )


def _place(im: Image.Image, scale: float) -> Image.Image:
    w, h = im.size
    nw = max(1, round(w * scale))
    nh = max(1, round(h * scale))
    im = im.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    x = (CELL_W - nw) // 2
    y = BASELINE_Y - nh
    canvas.alpha_composite(im, (x, y))
    return canvas


def cover_with_patch(dst: Image.Image, rect: tuple[int, int, int, int], patch: Image.Image) -> None:
    x0, y0, x1, y1 = rect
    pw, ph = patch.size
    for y in range(y0, y1):
        for x in range(x0, x1):
            dst.putpixel((x, y), patch.getpixel(((x - x0) % pw, (y - y0) % ph)))


def build_sheets(
    cells: dict[str, Image.Image],
    layers: dict[str, dict[str, Image.Image]],
    innkeeper: Image.Image,
    current: dict[str, Image.Image],
    town: Image.Image | None,
    fight: Image.Image | None,
    out_dir: Path,
) -> None:
    font_title = try_font(22)
    font = try_font(16)
    font_sm = try_font(14)
    scale = 3

    # --- Gear comparison, ~1080–1176 px wide, 3× cells ---
    cards_top = [
        label_card(innkeeper, "Innkeeper (style ref)", scale, 288, 40, font),
        label_card(cells["m_idle_none"], "New · no gear", scale, 288, 40, font),
        label_card(cells["m_idle_low"], "New · low gear", scale, 288, 40, font),
        label_card(cells["m_idle_high"], "New · high gear", scale, 288, 40, font),
    ]
    cards_cur = [
        label_card(Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0)), " ", scale, 288, 40, font),
        label_card(current["none"], "Current · no gear", scale, 288, 40, font),
        label_card(current["low"], "Current · low gear", scale, 288, 40, font),
        label_card(current["high"], "Current · high gear", scale, 288, 40, font),
    ]
    cards_f = [
        label_card(innkeeper, "Innkeeper", scale, 288, 40, font),
        label_card(cells["f_idle_none"], "New F · no gear", scale, 288, 40, font),
        label_card(cells["f_idle_high"], "New F · high gear", scale, 288, 40, font),
        label_card(
            layers.get("m_idle_high_rebuild", cells["m_idle_high"]),
            "M high · layer rebuild",
            scale,
            288,
            40,
            font,
        ),
    ]

    width = 16 + 4 * (288 + 8) - 8 + 16  # 1176
    # Trim to 1080 by tightening side margins and card width if needed.
    # 4*264 + 5*8 + 8 = 1096. Use 1080 canvas and 3× sprites clipped into 258 cards? 
    # Keep 1176 and also write a 1080-wide version with 16px side crop? 
    # Prefer an honest 1080 canvas: 3 columns of 3× plus a left rail title, 
    # and stack the 4th (innkeeper / current) as its own row.
    # Final decision: 1080 wide, 3× sprites, 16+3*288+2*12 = 904, leftover 176
    # used as a side caption column — wait, we need 4 figures on the top row.
    # Use width=1080, card=256 (sprite 288 will not fit).
    # I'll go with 1152 (4*288) plus 24 margin = 1176, then scale the finished
    # RGB sheet? No — that would blur pixels. Ship 1176 and a 1080 lookbook
    # that stacks 3+1.
    #
    # 1080 lookbook, two groups of three at 3× (864) centered, innkeeper
    # heading each section as a 3× figure on its own centered row.
    sections: list[tuple[str, list[Image.Image]]] = [
        ("Style reference — innkeeper woman (folk row 1)", [label_card(innkeeper, "Innkeeper", scale, 288, 40, font)]),
        (
            "New warrior — innkeeper style, male",
            [
                label_card(cells["m_idle_none"], "No gear", scale, 288, 40, font),
                label_card(cells["m_idle_low"], "Low gear", scale, 288, 40, font),
                label_card(cells["m_idle_high"], "High gear", scale, 288, 40, font),
            ],
        ),
        (
            "Current warrior — live chibi rig (unchanged)",
            [
                label_card(current["none"], "No gear", scale, 288, 40, font),
                label_card(current["low"], "Low gear", scale, 288, 40, font),
                label_card(current["high"], "High gear", scale, 288, 40, font),
            ],
        ),
        (
            "Female variant (optional) and layer-stack rebuild of male high",
            [
                label_card(cells["f_idle_none"], "F · no gear", scale, 288, 40, font),
                label_card(cells["f_idle_high"], "F · high gear", scale, 288, 40, font),
                label_card(
                    layers.get("m_idle_high_rebuild", cells["m_idle_high"]),
                    "M high · rebuilt",
                    scale,
                    288,
                    40,
                    font,
                ),
            ],
        ),
    ]
    # Compute height
    y = 24
    title = "Warrior prototype in the innkeeper style"
    tmp = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
    td = ImageDraw.Draw(tmp)
    title_h = _text_size(td, title, font_title)[1]
    y += title_h + 8
    y += 28  # subtitle
    for _cap, cards in sections:
        y += 28
        y += cards[0].height + 24
    y += 16
    sheet_w = 1080
    sheet = Image.new("RGBA", (sheet_w, y), SHEET_BG)
    draw = ImageDraw.Draw(sheet)
    x_title = (sheet_w - _text_size(draw, title, font_title)[0]) // 2
    draw.text((x_title, 20), title, font=font_title, fill=SHEET_LABEL)
    sub = "Same 96×112 cell, ~ink outline, no live-rig hookup"
    draw.text(
        ((sheet_w - _text_size(draw, sub, font_sm)[0]) // 2, 20 + title_h + 6),
        sub,
        font=font_sm,
        fill=SHEET_DIM,
    )
    cy = 20 + title_h + 6 + 28
    for cap, cards in sections:
        draw.text((24, cy), cap, font=font, fill=SHEET_LABEL)
        cy += 28
        total = sum(c.width for c in cards) + 12 * (len(cards) - 1)
        x = (sheet_w - total) // 2
        for card in cards:
            sheet.alpha_composite(card, (x, cy))
            x += card.width + 12
        cy += cards[0].height + 24
    save_png(sheet, out_dir / "warrior_vs_innkeeper_gear.png")

    # --- Pose strip ---
    pose_cards = [
        label_card(cells["m_idle_high"], "Idle", scale, 288, 40, font),
        label_card(cells["m_attack_high"], "Attack", scale, 288, 40, font),
        label_card(cells["m_block_high"], "Block", scale, 288, 40, font),
        label_card(cells["m_hit_high"], "Hit", scale, 288, 40, font),
    ]
    # 4*288 + gaps > 1080, so 2×2 grid on a 1080 canvas.
    pose_h = 64 + 2 * (pose_cards[0].height + 16)
    pose = Image.new("RGBA", (1080, pose_h), SHEET_BG)
    pd = ImageDraw.Draw(pose)
    pt = "New warrior — authored poses (high gear)"
    pd.text(((1080 - _text_size(pd, pt, font_title)[0]) // 2, 16), pt, font=font_title, fill=SHEET_LABEL)
    py = 16 + title_h + 16
    for row in (pose_cards[:2], pose_cards[2:]):
        total = sum(c.width for c in row) + 12 * (len(row) - 1)
        x = (1080 - total) // 2
        for card in row:
            pose.alpha_composite(card, (x, py))
            x += card.width + 12
        py += row[0].height + 16
    # Also a single-row strip at 2× for animation feel, under? Keep 3× 2×2.
    # Extra: a 3× one-row at 1176 written as pose_strip_wide, plus 1080 2x2.
    save_png(pose, out_dir / "warrior_pose_strip.png")

    # Wide 3× strip (~1176), useful on a phone sideways / desktop.
    wide_w = 16 + 4 * (288 + 8) - 8 + 16
    wide = Image.new("RGBA", (wide_w, pose_cards[0].height + 70), SHEET_BG)
    wd = ImageDraw.Draw(wide)
    wd.text((16, 12), pt, font=font, fill=SHEET_LABEL)
    x = 16
    for card in pose_cards:
        wide.alpha_composite(card, (x, 40))
        x += card.width + 8
    save_png(wide, out_dir / "warrior_pose_strip_wide.png")

    # --- Layer explode ---
    explode_keys = [
        ("m_idle_low", "Male idle · low gear layers"),
        ("m_idle_high", "Male idle · high gear layers"),
        ("f_idle_high", "Female idle · high gear layers"),
    ]
    layer_scale = 2
    card_w = 192
    card_footer = 28
    card_h = CELL_H * layer_scale + 8 + card_footer
    # Measure height with wrapping at 1080.
    ey = 54
    for key, cap in explode_keys:
        if key not in layers:
            continue
        ly = layers[key]
        order = ("body",) + tuple(n for n in LAYER_ORDER if n in ly)
        n = len(order)
        per_row = max(1, (1080 - 16) // (card_w + 8))
        rows_n = (n + per_row - 1) // per_row
        ey += 26 + rows_n * (card_h + 8) + 16
    expl = Image.new("RGBA", (1080, ey + 16), SHEET_BG)
    ed = ImageDraw.Draw(expl)
    ed.text((24, 16), "Gear layers (same frame they were cut from)", font=font_title, fill=SHEET_LABEL)
    ey = 54
    for key, cap in explode_keys:
        if key not in layers:
            continue
        ly = layers[key]
        order = ("body",) + tuple(n for n in LAYER_ORDER if n in ly)
        ed.text((24, ey), cap, font=font, fill=SHEET_LABEL)
        ey += 26
        x = 16
        row_y = ey
        for name in order:
            card = label_card(ly[name], name, layer_scale, card_w, card_footer, font_sm)
            if x + card.width > 1064:
                row_y += card.height + 8
                x = 16
            expl.alpha_composite(card, (x, row_y))
            x += card.width + 8
        ey = row_y + card_h + 16
    save_png(expl, out_dir / "warrior_gear_layers.png")

    # Town and fight composites at 3× (1080×2340).
    if town is not None:
        town_shot = compose_town(town, cells)
        save_png(town_shot, out_dir / "warrior_in_town.png")
    if fight is not None:
        fight_shot = compose_fight(fight, cells)
        save_png(fight_shot, out_dir / "warrior_in_fight.png")


def compose_town(town: Image.Image, cells: dict[str, Image.Image]) -> Image.Image:
    """Replace the left party-row chibi with the new warrior, at folk scale.

    Town goldens are 360×780 (A56). Folk cells display at 48×56 logical.
    The result is nearest-neighbour 3× = 1080×2340. This is a preview
    composite, not a live hookup.
    """
    base = town.convert("RGBA")
    # Left party member sits in the grass under MARKET. Healer feet are at
    # y=500, body about 48 px. Cover the current left chibi with a grass
    # patch, then sit the new warrior so its feet share that baseline.
    grass = base.crop((92, 460, 120, 500))
    cover_with_patch(base, (100, 430, 158, 502), grass)
    # 96×112 → 48×56
    spr = cells["m_idle_high"].resize((48, 56), Image.Resampling.NEAREST)
    # Center on the left slot; feet at y=500. Cell foot is at y=108/2=54 in the 48×56.
    # 56-tall sprite, feet at local y=54, so dest y = 500 - 54 = 446, x ~ 106.
    base.alpha_composite(spr, (106, 446))
    # Caption bar at the top of the square? Put a small label on the 1× then scale.
    draw = ImageDraw.Draw(base)
    font = try_font(11)
    msg = "PREVIEW  new warrior in party row  (not live)"
    tw, th = _text_size(draw, msg, font)
    draw.rectangle((8, 86, 8 + tw + 10, 86 + th + 8), fill=(16, 12, 10, 220))
    draw.text((13, 90), msg, font=font, fill=SHEET_LABEL)
    return nn(base, 3)


def compose_fight(fight: Image.Image, cells: dict[str, Image.Image]) -> Image.Image:
    """Stand the new warrior on the fight floor, preview-only, 3× A56.

    The original trio is covered with a single sand blit taken from below
    the party (not a tiled stamp, not the wooden ledge above). The new
    warrior is the only figure, at the same 48×56 folk display size as in
    town, so the style comparison is honest. This is not a live hookup.
    """
    orig = fight.convert("RGBA")
    base = orig.copy()
    # Full-width 48 px of clean sand (avoids the wooden UI lip), tiled
    # vertically on a 16 px grid so the flower pattern keeps its phase.
    sand = orig.crop((16, 408, 344, 456))
    base.paste(sand, (16, 328))
    base.paste(sand, (16, 376))
    spr = cells["m_idle_high"].resize((48, 56), Image.Resampling.NEAREST)
    # Feet at ~400; local foot y = 54 → dest y = 346. Center of the room.
    base.alpha_composite(spr, (156, 346))
    draw = ImageDraw.Draw(base)
    bar = (164, 338, 196, 343)
    draw.rectangle((bar[0] - 1, bar[1] - 1, bar[2] + 1, bar[3] + 1), fill=(20, 28, 22, 255))
    draw.rectangle(bar, fill=(140, 210, 150, 255))
    font = try_font(11)
    msg = "PREVIEW  new warrior in a fight  (not live)"
    tw, th = _text_size(draw, msg, font)
    draw.rectangle((8, 86, 8 + tw + 10, 86 + th + 8), fill=(16, 12, 10, 220))
    draw.text((13, 90), msg, font=font, fill=SHEET_LABEL)
    return nn(base, 3)


def write_assets(
    cells: dict[str, Image.Image],
    layer_sets: dict[str, dict[str, Image.Image]],
    assets: Path,
) -> None:
    body = assets / "body"
    frames = assets / "frames"
    save_png(cells["m_idle_none"], body / "m_idle.png")
    save_png(cells["f_idle_none"], body / "f_idle.png")
    for key, im in cells.items():
        save_png(im, frames / f"{key}.png")
    for key, ly in layer_sets.items():
        dest = assets / "layers" / key
        for name, im in ly.items():
            save_png(im, dest / f"{name}.png")


def write_art_src_cells(cells: dict[str, Image.Image], art_src: Path) -> None:
    dest = art_src / "frames"
    for key, im in cells.items():
        save_png(im, dest / f"{key}.png")
    # 4× contact for pixel editing.
    contact_w = 8 + 8 * (CELL_W * 4 + 8)
    contact = Image.new("RGBA", (contact_w, CELL_H * 4 + 16), (0, 0, 0, 0))
    x = 8
    for key in list(CONCEPT_NAMES):
        if key in cells:
            contact.alpha_composite(nn(cells[key], 4), (x, 8))
            x += CELL_W * 4 + 8
    save_png(contact, art_src / "frames_4x.png")


def pixel_agreement(a: Image.Image, b: Image.Image) -> float:
    if a.size != b.size:
        return 0.0
    ap, bp = a.load(), b.load()
    w, h = a.size
    n = 0
    ok = 0
    for y in range(h):
        for x in range(w):
            aa, bb = ap[x, y], bp[x, y]
            if aa[3] < 8 and bb[3] < 8:
                continue
            n += 1
            if aa == bb:
                ok += 1
    return ok / n if n else 1.0


def main() -> int:
    root = repo_root()
    p = argparse.ArgumentParser(description=__doc__.split("Usage:")[0].strip())
    p.add_argument("--from-concepts", action="store_true", help="Rebuild 96×112 cells from concept PNGs")
    p.add_argument(
        "--concepts",
        type=Path,
        default=None,
        help="Directory of concept PNGs (default: <repo>/ref/concepts or art_src/concepts)",
    )
    p.add_argument("--art-src", type=Path, default=root / "tool" / "art_src" / "hero_warrior")
    p.add_argument("--assets", type=Path, default=root / "assets" / "custom" / "hero_proto" / "warrior")
    p.add_argument("--out", type=Path, default=root / "out")
    args = p.parse_args()

    inn_path = args.art_src / "ref" / "innkeeper_idle.png"
    if not inn_path.exists():
        sys.stderr.write(f"missing innkeeper reference: {inn_path}\n")
        return 1
    innkeeper = load_rgba(inn_path)
    if innkeeper.size != (CELL_W, CELL_H):
        # Crop / place if a looser extract was stored.
        bb = content_bbox(innkeeper)
        if bb:
            innkeeper = _place(innkeeper.crop(bb), TARGET_H / (bb[3] - bb[1]))

    concept_dir = args.concepts
    if concept_dir is None:
        for cand in (root / "ref" / "concepts", args.art_src / "concepts"):
            if cand.exists():
                concept_dir = cand
                break

    authored_dir = args.art_src / "frames"
    if args.from_concepts or not authored_dir.exists():
        if concept_dir is None:
            sys.stderr.write("no concept directory and no authored frames\n")
            return 1
        concepts = {}
        for key, name in CONCEPT_NAMES.items():
            path = concept_dir / name
            if not path.exists():
                sys.stderr.write(f"missing concept {path}\n")
                return 1
            concepts[key] = load_rgba(path)
        cells, pal = process_concepts(concepts, innkeeper)
        write_art_src_cells(cells, args.art_src)
        print(f"palette {len(pal)} colours (innkeeper reserved {color_count(innkeeper)})")
    else:
        cells = {path.stem: load_rgba(path) for path in sorted(authored_dir.glob("*.png"))}
        pal = build_palette([innkeeper], list(cells.values()), max_colors=88)
        print(f"loaded {len(cells)} authored frames")

    # Layer splits for idle dressed frames.
    layer_sets: dict[str, dict[str, Image.Image]] = {}
    rebuilds: dict[str, Image.Image] = {}
    for key in ("m_idle_low", "m_idle_high", "f_idle_high"):
        if key not in cells:
            continue
        ly = extract_layers(cells[key], key)
        layer_sets[key] = ly
        rebuilds[key] = composite_stack(ly)
        agr = pixel_agreement(cells[key], rebuilds[key])
        print(f"layer rebuild {key}: {agr:.1%} pixel agreement, "
              f"body {color_count(ly['body'])} cols, frame {color_count(cells[key])} cols")

    # Stash rebuilds for the sheet.
    sheet_layers = dict(layer_sets)
    if "m_idle_high" in rebuilds:
        sheet_layers["m_idle_high_rebuild"] = rebuilds["m_idle_high"]

    write_assets(cells, layer_sets, args.assets)

    current = {
        "none": fit_current(load_rgba(args.art_src / "ref" / "current_warrior_none.png")),
        "low": fit_current(load_rgba(args.art_src / "ref" / "current_warrior_low.png")),
        "high": fit_current(load_rgba(args.art_src / "ref" / "current_warrior_high.png")),
    }
    town = load_rgba(args.art_src / "ref" / "town_a56.png") if (args.art_src / "ref" / "town_a56.png").exists() else None
    fight = load_rgba(args.art_src / "ref" / "fight_a56.png") if (args.art_src / "ref" / "fight_a56.png").exists() else None

    args.out.mkdir(parents=True, exist_ok=True)
    build_sheets(cells, sheet_layers, innkeeper, current, town, fight, args.out)

    # Also drop 6× singles for close inspection.
    inspect = args.out / "cells_6x"
    inspect.mkdir(parents=True, exist_ok=True)
    save_png(nn(innkeeper, 6), inspect / "innkeeper.png")
    for key, im in cells.items():
        save_png(nn(im, 6), inspect / f"{key}.png")
        print(f"  {key}: {color_count(im)} colours  bbox={content_bbox(im)}")

    print(f"wrote assets → {args.assets}")
    print(f"wrote previews → {args.out}")
    return 0


def process_concepts(
    concepts: dict[str, Image.Image], innkeeper: Image.Image
) -> tuple[dict[str, Image.Image], list[tuple[int, int, int]]]:
    male_scale = scale_for_target(concepts["m_idle_none"])
    female_scale = scale_for_target(concepts["f_idle_none"])
    fitted: dict[str, Image.Image] = {}
    for key in MALE_KEYS:
        fitted[key] = fit_cell(concepts[key], male_scale)
    for key in FEMALE_KEYS:
        fitted[key] = fit_cell(concepts[key], female_scale)
    pal = build_palette([innkeeper], list(fitted.values()), max_colors=88)
    cells = {key: ink_outline(quantize(im, pal)) for key, im in fitted.items()}
    return cells, pal


if __name__ == "__main__":
    raise SystemExit(main())
