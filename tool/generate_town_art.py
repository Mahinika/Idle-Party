#!/usr/bin/env python3
"""Idle Party town art. Owned dusk pixel town.

The square uses the same materials as the heroes and the cave: cut stone,
wood grain, tile courses, cloth folds, iron rivets. Light is twilight.
The sky is plum, the lawn is a dark saturated green, and windows are
lamps. The key still falls from the upper left. Outlines are one pixel
of warm ink. Nothing here is a foreign sprite. Deterministic: no RNG.

    python3 tool/generate_town_art.py

Folk cells are 96×112, painted on a 48×56 grid so the yard draw keeps
every pixel. Dart `TownFolkSheet` must match.
"""
from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

from PIL import Image

TOOL_DIR = Path(__file__).resolve().parent
ASSETS_DIR = TOOL_DIR.parent / "assets" / "custom" / "town"
ROOT = TOOL_DIR.parent
# Authored (AI-assisted, pixel-edited) art that replaces a generated asset.
AUTHORED_DIR = TOOL_DIR / "art_src" / "town"
if str(TOOL_DIR) not in sys.path:
    sys.path.insert(0, str(TOOL_DIR))
import town_life_art as life_art  # noqa: E402
import town_street_art as street_art  # noqa: E402
import town_decor_art as decor_art  # noqa: E402

INK = (32, 22, 18, 255)

# Ramps run dark → light. Index picks a cluster, not a smooth blend.
# Dusk ramps. Sky and the dark greens are pulled toward the cave:
# underworld plum (0x402C58), Sandy sand (0xD6B070) knocked down, and
# the moss floor (0x4A7030) pushed darker and more saturated.
STONE = [
    (40, 34, 30),
    (62, 52, 44),
    (86, 74, 62),
    (112, 98, 84),
    (138, 122, 106),
    (164, 148, 130),
]
TIMBER = [
    (48, 28, 16),
    (78, 46, 26),
    (112, 68, 36),
    (148, 96, 52),
    (176, 118, 66),
    (196, 142, 90),
]
PLASTER = [
    (72, 58, 46),
    (98, 80, 64),
    (124, 102, 82),
    (148, 124, 102),
    (170, 146, 122),
    (190, 168, 144),
]
TILE = [
    (78, 32, 28),
    (112, 42, 34),
    (146, 56, 40),
    (176, 78, 48),
    (198, 108, 64),
    (216, 142, 88),
]
SLATE = [
    (28, 32, 40),
    (44, 50, 60),
    (62, 70, 82),
    (84, 94, 108),
    (108, 118, 132),
    (132, 142, 154),
]
LEAF = [
    (10, 32, 14),
    (16, 48, 18),
    (24, 68, 22),
    (32, 88, 26),
    (44, 108, 32),
    (58, 126, 38),
    (74, 142, 46),
]
GRASS = [
    (12, 36, 14),
    (22, 68, 18),
    (34, 100, 24),
    (44, 116, 28),
    (56, 132, 34),
    (70, 146, 40),
]
IRON = [
    (28, 30, 34),
    (48, 52, 58),
    (74, 80, 88),
    (108, 116, 126),
    (156, 164, 174),
    (206, 214, 222),
]
GOLD = [
    (92, 58, 18),
    (132, 88, 28),
    (174, 122, 40),
    (206, 158, 58),
    (230, 192, 96),
    (248, 224, 150),
]
SKIN = [
    (92, 56, 40),
    (132, 82, 56),
    (174, 116, 80),
    (208, 150, 108),
    (230, 182, 142),
    (246, 214, 184),
]
HAIR = [
    (28, 16, 12),
    (58, 32, 20),
    (92, 54, 30),
    (128, 78, 42),
    (166, 112, 62),
]
MOSS_CLOTH = [
    (28, 52, 40),
    (40, 78, 56),
    (54, 104, 70),
    (78, 132, 88),
    (112, 160, 112),
    (156, 188, 140),
]
WOOL = [
    (32, 44, 72),
    (46, 64, 102),
    (64, 88, 132),
    (92, 118, 160),
    (128, 152, 186),
    (176, 196, 214),
]
ROSE = [
    (92, 42, 52),
    (128, 58, 70),
    (164, 82, 96),
    (196, 114, 124),
    (220, 154, 156),
    (238, 196, 188),
]
CREAM = [
    (120, 96, 72),
    (160, 132, 100),
    (196, 168, 132),
    (222, 198, 164),
    (238, 222, 196),
    (248, 240, 224),
]
EMBER = [
    (80, 18, 12),
    (140, 36, 16),
    (190, 64, 20),
    (220, 108, 32),
    (244, 164, 56),
    (255, 214, 120),
    (255, 242, 210),
]
AMBER = [
    (72, 40, 16),
    (120, 68, 24),
    (176, 108, 36),
    (214, 150, 56),
    (236, 190, 100),
    (252, 226, 170),
]
PATH_STONE = [
    (62, 48, 32),
    (88, 68, 44),
    (114, 90, 58),
    (140, 112, 74),
    (164, 136, 94),
    (186, 158, 114),
]
# Plum night down to a warm horizon. Same family as the cave surround,
# not the old noon cyan.
SKY = [
    (26, 18, 40),
    (44, 30, 62),
    (72, 42, 70),
    (112, 58, 58),
    (156, 82, 52),
]
CLOUD = [
    (32, 26, 44),
    (52, 40, 62),
    (74, 58, 78),
    (98, 78, 92),
]

FOLK_CELL_W = life_art.CELL_W
FOLK_CELL_H = life_art.CELL_H
FOLK_FRAMES = 5
FOLK_PEOPLE = 3


def rgba(rgb: tuple[int, int, int]) -> tuple[int, int, int, int]:
    return (rgb[0], rgb[1], rgb[2], 255)


def clamp_i(i: int, n: int) -> int:
    if i < 0:
        return 0
    if i >= n:
        return n - 1
    return i


class Pix:
    def __init__(self, w: int, h: int) -> None:
        self.w = w
        self.h = h
        self.px: list[tuple[int, int, int, int] | None] = [None] * (w * h)

    def _i(self, x: int, y: int) -> int | None:
        if 0 <= x < self.w and 0 <= y < self.h:
            return y * self.w + x
        return None

    def get(self, x: int, y: int) -> tuple[int, int, int, int] | None:
        i = self._i(x, y)
        if i is None:
            return None
        return self.px[i]

    def put(self, x: int, y: int, c: tuple[int, int, int] | tuple[int, int, int, int] | None) -> None:
        i = self._i(x, y)
        if i is None or c is None:
            return
        self.px[i] = c if len(c) == 4 else (*c, 255)

    def rect(self, x: int, y: int, w: int, h: int, c: tuple[int, int, int]) -> None:
        color = rgba(c)
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.put(xx, yy, color)

    def image(self) -> Image.Image:
        im = Image.new("RGBA", (self.w, self.h), (0, 0, 0, 0))
        flat = []
        for p in self.px:
            flat.append(p if p is not None else (0, 0, 0, 0))
        im.putdata(flat)
        return im

    def outline(self, ink: tuple[int, int, int, int] = INK) -> None:
        add: list[tuple[int, int]] = []
        for y in range(self.h):
            row = y * self.w
            for x in range(self.w):
                if self.px[row + x] is not None:
                    continue
                hit = False
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < self.w and 0 <= ny < self.h and self.px[ny * self.w + nx] is not None:
                        hit = True
                        break
                if hit:
                    add.append((x, y))
        for x, y in add:
            self.px[y * self.w + x] = ink


def stone_wall(pix: Pix, x: int, y: int, w: int, h: int, seed: int = 0, ramp: list[tuple[int, int, int]] | None = None) -> None:
    """Individual ashlar courses. Mortar is a real gap, not a tinted rectangle."""
    ramp = ramp or STONE
    widths = (8, 11, 7, 10, 6, 9, 12)
    yy = y
    row = 0
    while yy < y + h:
        ch = 5 if yy + 5 <= y + h else y + h - yy
        if ch <= 0:
            break
        shift = 0 if row % 2 == 0 else 5
        xx = x - shift
        i = 0
        while xx < x + w:
            sw = widths[(row + i + seed) % len(widths)]
            x0 = xx if xx > x else x
            x1 = xx + sw if xx + sw < x + w else x + w
            if x1 - x0 >= 2 and ch >= 2:
                tone = 2 + ((row * 3 + i * 2 + seed) % 3)
                body = ramp[tone]
                pix.rect(x0, yy, x1 - x0, ch - 1, body)
                pix.rect(x0, yy, max(1, x1 - x0 - 1), 1, ramp[min(tone + 1, 5)])
                if ch >= 4:
                    pix.put(x0 + 1, yy + 1, ramp[min(tone + 2, 5)])
                # Light from upper-left: highlight lip, shadow sole.
                pix.rect(x0, yy, x1 - x0, 1, ramp[min(tone + 2, 5)])
                if x1 - x0 > 3:
                    pix.put(x0 + 1, yy + 1, ramp[min(tone + 3, 5)])
                # A few stones are chipped or mossed.
                if (row + i + seed) % 7 == 0 and x1 - x0 > 4:
                    pix.put(x0 + 2, yy + ch - 2, ramp[1])
                    pix.put(x0 + 3, yy + ch - 2, ramp[0])
                    pix.put(x0 + 1, yy + ch - 3, (36, 34, 32))
                if (row + i + seed) % 11 == 3 and ch > 3:
                    pix.put(x1 - 2, yy + ch - 2, LEAF[2])
                    pix.put(x1 - 3, yy + ch - 3, LEAF[3])
                pix.rect(x0, yy + ch - 1, x1 - x0, 1, ramp[0])
                pix.put(x1 - 1, yy, ramp[1])
                if ch > 2:
                    pix.put(x1 - 1, yy + 1, ramp[1])
                    pix.put(x0, yy + ch - 2, ramp[0])
            xx += sw
            i += 1
        yy += ch
        row += 1


def timber_wall(pix: Pix, x: int, y: int, w: int, h: int, seed: int = 1) -> None:
    pix.rect(x, y, w, h, TIMBER[2])
    plank = 0
    xx = x
    while xx < x + w:
        pw = 5 if plank % 2 == 0 else 4
        x1 = min(x + w, xx + pw)
        tone = 2 + ((plank + seed) % 3)
        pix.rect(xx, y, x1 - xx, h, TIMBER[tone])
        pix.rect(xx, y, 1, h, TIMBER[min(tone + 1, 5)])
        # Grain: a broken dark line, not a stripe every row.
        gx = xx + 2
        for yy in range(y + 2, y + h - 1, 3):
            pix.put(gx, yy, TIMBER[1])
            pix.put(gx + ((yy // 3) % 2), yy + 1, TIMBER[0])
        if (plank + seed) % 4 == 0 and h > 8:
            ky = y + 4 + (plank % 5)
            pix.put(gx, ky, TIMBER[0])
            pix.put(gx + 1, ky, TIMBER[1])
            pix.put(gx, ky + 1, TIMBER[4])
        pix.rect(x1 - 1, y, 1, h, TIMBER[0])
        xx = x1
        plank += 1
    # Nail heads along the top plate.
    for nx in range(x + 3, x + w - 2, 7):
        pix.put(nx, y + 2, IRON[4])
        pix.put(nx, y + 3, IRON[1])


def plaster_wall(pix: Pix, x: int, y: int, w: int, h: int, seed: int = 0) -> None:
    pix.rect(x, y, w, h, PLASTER[3])
    # Stain clusters and a left key light.
    for i in range(6 + (w // 20)):
        cx = x + 4 + ((i * 17 + seed * 5) % max(1, w - 8))
        cy = y + 3 + ((i * 11 + seed) % max(1, h - 6))
        stain = PLASTER[1] if i % 2 == 0 else PLASTER[2]
        pix.put(cx, cy, stain)
        pix.put(cx + 1, cy, stain)
        pix.put(cx, cy + 1, PLASTER[2])
        if i % 3 == 0:
            pix.put(cx + 2, cy + 1, PLASTER[1])
    pix.rect(x, y, 2, h, PLASTER[4])
    pix.rect(x + w - 3, y, 2, h, PLASTER[1])
    for wy in range(y + 4, y + h - 4, 6):
        for wx in range(x + 6, x + w - 6, 10):
            if (wx + wy + seed) % 9 == 0:
                pix.put(wx, wy, PLASTER[5])
                pix.put(wx + 1, wy, PLASTER[4])
    # Hairline crack on one wall.
    if w > 24 and h > 16:
        cx = x + w // 3
        for k in range(8):
            pix.put(cx + (k % 3) - 1, y + 4 + k, PLASTER[1])


def beam(pix: Pix, x: int, y: int, w: int, h: int) -> None:
    if w >= h:
        pix.rect(x, y, w, h, TIMBER[2])
        pix.rect(x, y, w, 1, TIMBER[4])
        pix.rect(x, y + h - 1, w, 1, TIMBER[0])
        for xx in range(x + 3, x + w - 2, 6):
            pix.put(xx, y + h // 2, TIMBER[1])
            pix.put(xx + 1, y + h // 2, TIMBER[0])
    else:
        pix.rect(x, y, w, h, TIMBER[2])
        pix.rect(x, y, 1, h, TIMBER[4])
        pix.rect(x + w - 1, y, 1, h, TIMBER[0])


def tile_span(pix: Pix, y: int, x0: int, x1: int, row: int, ramp: list[tuple[int, int, int]]) -> None:
    """One course of overlapping roof tiles between x0 and x1."""
    if x1 <= x0:
        return
    stagger = 3 if row % 2 else 0
    tile_w = 6
    xx = x0 - stagger
    col = 0
    while xx < x1:
        a = max(xx, x0)
        b = min(xx + tile_w, x1)
        if b - a >= 2:
            tone = 3 if (col + row) % 5 else 2
            if (col + row) % 7 == 0:
                tone = 4
            if (col + row) % 9 == 0:
                tone = 1
            pix.rect(a, y, b - a, 2, ramp[tone])
            pix.rect(a, y, max(1, b - a - 1), 1, ramp[min(tone + 1, 5)])
            pix.put(a, y, ramp[min(tone + 2, 5)])
            pix.put(b - 1, y, ramp[1])
            pix.put(b - 1, y + 1, ramp[0])
            pix.put(a, y + 2, ramp[0])
            pix.put(b - 2, y + 2, ramp[0])
            if b - a > 3:
                pix.put(a + 1, y + 2, ramp[1])
                pix.put(a + 2, y + 1, ramp[min(tone + 1, 5)])
        xx += tile_w
        col += 1


def gable(pix: Pix, peak: tuple[int, int], left: tuple[int, int], right: tuple[int, int], ramp: list[tuple[int, int, int]]) -> None:
    """Tile courses that follow a gable. Each tile is its own block."""
    y0 = min(peak[1], left[1], right[1])
    y1 = max(left[1], right[1])
    row = 0
    y = y1 - 3
    while y > y0:
        # Interpolate the gable edges at this y.
        def edge(p_top: tuple[int, int], p_bot: tuple[int, int]) -> int:
            span = p_bot[1] - p_top[1]
            if span == 0:
                return p_bot[0]
            t = (y - p_top[1]) / span
            if t < 0:
                t = 0
            if t > 1:
                t = 1
            return int(p_top[0] + (p_bot[0] - p_top[0]) * t)

        xl = edge(peak, left) + 1
        xr = edge(peak, right) - 1
        if xr > xl:
            tile_span(pix, y, xl, xr, row, ramp)
        y -= 3
        row += 1
    # Ridge cap.
    pix.rect(peak[0] - 1, peak[1], 3, 2, ramp[5])
    pix.put(peak[0], peak[1] + 2, ramp[4])


def window(pix: Pix, x: int, y: int, w: int = 11, h: int = 13, curtains: bool = False) -> None:
    pix.rect(x, y, w, h, TIMBER[1])
    # Lamp glass. The body is hotter than the dusk wall so the window
    # reads as a light, not a brown pane. The glow stays inside the
    # frame so the ink outline is still the building edge.
    pix.rect(x + 1, y + 1, w - 2, h - 2, EMBER[3])
    pix.rect(x + 2, y + 2, max(1, w // 2 - 2), max(1, h // 2 - 2), EMBER[5])
    pix.put(x + 2, y + 2, EMBER[6])
    pix.put(x + 3, y + 3, EMBER[5])
    pix.put(x + w - 4, y + 3, EMBER[4])
    pix.put(x + 4, y + h - 4, EMBER[2])
    # Warm spill under the sill.
    pix.put(x + 2, y + h + 2, (120, 72, 40))
    pix.put(x + w - 3, y + h + 2, (96, 56, 32))
    pix.rect(x + w // 2, y + 1, 1, h - 2, TIMBER[2])
    pix.rect(x + 1, y + h // 2, w - 2, 1, TIMBER[2])
    # Sill
    pix.rect(x - 1, y + h, w + 2, 2, STONE[3])
    pix.rect(x - 1, y + h + 1, w + 2, 1, STONE[1])
    if curtains:
        pix.rect(x + 1, y + 1, 2, h // 2, ROSE[3])
        pix.rect(x + w - 3, y + 1, 2, h // 2 + 1, ROSE[2])
        pix.put(x + 1, y + 2, ROSE[5])


def door(pix: Pix, x: int, y: int, w: int = 14, h: int = 22, arch: bool = False) -> None:
    pix.rect(x, y, w, h, TIMBER[1])
    pix.rect(x + 2, y + 2, w - 4, h - 2, TIMBER[3])
    # Two planks.
    pix.rect(x + w // 2, y + 2, 1, h - 2, TIMBER[1])
    pix.rect(x + 3, y + 3, 2, h - 6, TIMBER[4])
    # Iron strap and ring handle.
    pix.rect(x + 2, y + 6, w - 4, 2, IRON[2])
    pix.rect(x + 2, y + h - 8, w - 4, 2, IRON[2])
    for sx in (x + 3, x + w - 4):
        pix.put(sx, y + 6, IRON[5])
        pix.put(sx, y + h - 8, IRON[4])
    hx = x + w - 5
    hy = y + h // 2
    pix.put(hx, hy, GOLD[4])
    pix.put(hx + 1, hy, GOLD[2])
    pix.put(hx, hy + 1, GOLD[1])
    if arch:
        # Stone voussoirs over the head.
        pix.rect(x - 2, y - 3, w + 4, 3, STONE[3])
        pix.rect(x, y - 2, w, 2, STONE[4])
        pix.put(x + w // 2, y - 3, STONE[5])
        pix.put(x - 1, y - 1, STONE[1])
        pix.put(x + w, y - 1, STONE[1])


def flame(pix: Pix, x: int, y: int) -> None:
    # y is the base. Flame climbs upward.
    shape = (
        (0, 0, 2),
        (-1, -1, 3),
        (0, -2, 4),
        (1, -3, 5),
        (0, -4, 6),
        (-1, -5, 4),
        (0, -6, 5),
        (1, -7, 3),
        (0, -8, 2),
    )
    for dx, dy, tone in shape:
        pix.put(x + dx, y + dy, EMBER[tone])
        if tone >= 5:
            pix.put(x + dx + 1, y + dy, EMBER[tone - 2])
    pix.put(x, y, EMBER[1])
    pix.put(x - 1, y, EMBER[0])
    pix.put(x + 1, y, EMBER[0])


def anvil(pix: Pix, x: int, y: int) -> None:
    # Horn, flat face, waist, wooden stump. The face is wider than the waist.
    pix.put(x, y + 3, IRON[2])
    pix.put(x + 1, y + 2, IRON[3])
    pix.put(x + 2, y + 2, IRON[4])
    pix.rect(x + 3, y, 14, 6, IRON[3])
    pix.rect(x + 3, y, 13, 1, IRON[5])
    pix.rect(x + 3, y + 5, 14, 1, IRON[1])
    pix.put(x + 6, y + 1, IRON[5])
    pix.put(x + 16, y + 1, IRON[2])
    pix.rect(x + 7, y + 6, 6, 3, IRON[2])
    pix.rect(x + 4, y + 9, 12, 2, IRON[1])
    pix.rect(x + 5, y + 11, 10, 5, TIMBER[2])
    pix.rect(x + 5, y + 11, 1, 5, TIMBER[4])
    pix.rect(x + 14, y + 11, 1, 5, TIMBER[0])


def barrel(pix: Pix, x: int, y: int) -> None:
    for row, inset in ((0, 2), (1, 1), (2, 0), (3, 0), (4, 0), (5, 0), (6, 1), (7, 2)):
        pix.rect(x + inset, y + row * 2, 12 - inset * 2, 2, TIMBER[3 if row % 2 == 0 else 2])
        pix.put(x + inset, y + row * 2, TIMBER[4])
        pix.put(x + 11 - inset, y + row * 2, TIMBER[0])
    pix.rect(x + 1, y + 3, 10, 1, IRON[2])
    pix.rect(x + 1, y + 10, 10, 1, IRON[2])
    pix.put(x + 2, y + 3, IRON[5])
    pix.put(x + 2, y + 10, IRON[4])


def apple(pix: Pix, x: int, y: int, red: bool = True) -> None:
    body = (168, 48, 44) if red else (72, 140, 56)
    hi = (214, 96, 78) if red else (140, 186, 96)
    lo = (110, 28, 32) if red else (36, 86, 36)
    pix.rect(x + 1, y + 1, 3, 3, body)
    pix.put(x, y + 2, body)
    pix.put(x + 4, y + 2, lo)
    pix.put(x + 1, y + 1, hi)
    pix.put(x + 2, y, LEAF[4])
    pix.put(x + 2, y - 1, TIMBER[1])


def loaf(pix: Pix, x: int, y: int) -> None:
    pix.rect(x, y + 2, 8, 4, (168, 112, 58))
    pix.rect(x + 1, y + 1, 6, 2, (206, 154, 86))
    pix.put(x + 1, y + 1, (230, 190, 120))
    for sx in range(x + 2, x + 7, 2):
        pix.put(sx, y + 3, (120, 72, 36))


def banner(pix: Pix, x: int, y: int, h: int, cloth: list[tuple[int, int, int]], mark: str) -> None:
    pix.rect(x, y, 12, 3, TIMBER[1])
    pix.rect(x, y, 12, 1, TIMBER[4])
    for yy in range(3, h):
        taper = 0
        if yy > h - 5:
            taper = yy - (h - 5)
        for xx in range(taper, 12 - taper):
            fold = cloth[4] if xx < 3 else cloth[3] if xx < 8 else cloth[1]
            if (yy // 3) % 2 == 0 and xx % 5 == 0:
                fold = cloth[2]
            pix.put(x + xx, y + yy, fold)
        # Fringe on the swallowtail.
        if yy > h - 4 and taper < 5:
            pix.put(x + 6, y + yy, GOLD[3])
    # Device.
    if mark == "anvil":
        pix.rect(x + 3, y + 8, 6, 2, IRON[4])
        pix.rect(x + 5, y + 10, 2, 3, IRON[2])
    elif mark == "mug":
        pix.rect(x + 4, y + 7, 4, 5, CREAM[5])
        pix.put(x + 8, y + 8, CREAM[4])
        pix.put(x + 8, y + 9, CREAM[3])
    else:
        pix.rect(x + 5, y + 7, 2, 6, GOLD[4])
        pix.rect(x + 3, y + 9, 6, 2, GOLD[3])


def flower_box(pix: Pix, x: int, y: int) -> None:
    pix.rect(x, y, 16, 5, TIMBER[2])
    pix.rect(x, y, 16, 1, TIMBER[4])
    pix.rect(x, y + 4, 16, 1, TIMBER[0])
    blooms = (
        (2, (196, 72, 78)),
        (6, (232, 186, 72)),
        (9, (236, 236, 220)),
        (12, (186, 96, 150)),
    )
    for bx, col in blooms:
        pix.put(x + bx, y - 1, col)
        pix.put(x + bx, y - 2, col)
        pix.put(x + bx - 1, y - 1, LEAF[3])
        pix.put(x + bx + 1, y - 2, LEAF[5])


def chimney(pix: Pix, x: int, y: int, h: int) -> None:
    stone_wall(pix, x, y + 8, 10, h - 8, seed=3)
    pix.rect(x - 1, y + h - 4, 12, 3, STONE[2])
    pix.rect(x - 1, y + h - 4, 12, 1, STONE[5])
    # Soot under the lip.
    pix.put(x + 3, y + h - 5, STONE[0])
    pix.put(x + 4, y + h - 6, (42, 36, 34))
    pix.put(x + 5, y + h - 5, (42, 36, 34))
    # Smoke clusters, painted by the caller after outline so they stay soft.


def smoke(pix: Pix, x: int, y: int) -> None:
    """Soft chimney plume. Light grey so it reads at dusk."""
    puffs = (
        (0, 0, 4), (1, -2, 4), (2, -5, 4), (3, -8, 4),
        (5, -12, 3), (4, -16, 4), (7, -20, 3), (6, -24, 3),
        (8, -28, 2), (7, -32, 2),
    )
    for dx, dy, n in puffs:
        for k in range(n):
            tone = (156, 152, 164) if k == 0 and dy > -8 else (124, 118, 132)
            if dy < -14:
                tone = (96, 92, 108)
            pix.put(x + dx + (k % 2), y + dy, tone)
            pix.put(x + dx + 1, y + dy + 1, (78, 74, 88))


def step(pix: Pix, x: int, y: int, w: int, h: int) -> None:
    stone_wall(pix, x, y, w, h, seed=4)
    # A worn lighter tread on the top course.
    pix.rect(x + 2, y, w - 4, 1, STONE[5])


def awning(pix: Pix, x: int, y: int, w: int, h: int, a: tuple[int, int, int], b: tuple[int, int, int]) -> None:
    """Scalloped cloth with vertical folds. Stripes follow the folds."""
    fold = 6
    cloth_h = h - 5
    pix.rect(x, y, w, 3, TIMBER[2])
    pix.rect(x, y, w, 1, TIMBER[5])
    for yy in range(3, cloth_h):
        for xx in range(w):
            f = xx // fold
            local = xx % fold
            base = a if f % 2 == 0 else b
            if local == 0:
                col = tuple(max(0, c - 28) for c in base)
            elif local <= 2:
                col = tuple(min(255, c + 22) for c in base)
            else:
                col = base
            pix.put(x + xx, y + yy, col)
    # Scallops.
    for xx in range(w):
        local = xx % fold
        drop = 4 if 1 <= local <= 4 else 2 if local in (0, 5) else 1
        base = a if (xx // fold) % 2 == 0 else b
        for d in range(drop):
            shade = tuple(max(0, c - 18 - d * 8) for c in base)
            pix.put(x + xx, y + cloth_h + d, shade)
    # Wooden finial posts are the caller's job.


def crates_and_goods(pix: Pix, x: int, y: int) -> None:
    # Crate.
    pix.rect(x, y, 14, 12, TIMBER[2])
    pix.rect(x, y, 14, 1, TIMBER[4])
    pix.rect(x, y + 11, 14, 1, TIMBER[0])
    pix.rect(x, y, 1, 12, TIMBER[4])
    pix.rect(x + 13, y, 1, 12, TIMBER[0])
    pix.put(x + 3, y + 3, TIMBER[0])
    pix.put(x + 10, y + 8, TIMBER[1])
    # Apples spilling.
    apple(pix, x + 2, y - 6, True)
    apple(pix, x + 7, y - 5, True)
    apple(pix, x + 5, y - 8, False)


def sign_mug(pix: Pix, x: int, y: int) -> None:
    pix.rect(x, y, 1, 8, TIMBER[1])
    pix.rect(x - 1, y, 12, 10, TIMBER[2])
    pix.rect(x - 1, y, 12, 1, TIMBER[4])
    pix.rect(x - 1, y + 9, 12, 1, TIMBER[0])
    pix.rect(x + 2, y + 2, 5, 6, CREAM[4])
    pix.rect(x + 6, y + 3, 2, 3, CREAM[3])
    pix.put(x + 3, y + 3, CREAM[5])


def battlement(pix: Pix, x: int, y: int, w: int, ramp: list[tuple[int, int, int]] | None = None) -> None:
    ramp = ramp or STONE
    merlon = 8
    gap = 5
    xx = x
    while xx < x + w - 2:
        mw = merlon if xx + merlon < x + w else x + w - xx
        stone_wall(pix, xx, y, mw, 8, seed=xx, ramp=ramp)
        pix.rect(xx, y, mw, 1, ramp[5])
        xx += merlon + gap


def torch(pix: Pix, x: int, y: int) -> None:
    pix.rect(x, y, 3, 6, IRON[2])
    pix.put(x, y, IRON[4])
    flame(pix, x + 1, y)


def generate_forge(tier: int) -> Image.Image:
    pix = Pix(120, 156)
    step(pix, 18, 132, 84, 16)
    if tier == 0:
        timber_wall(pix, 28, 78, 64, 56, seed=2)
        beam(pix, 28, 78, 64, 4)
    else:
        plaster_wall(pix, 28, 78, 64, 56, seed=tier)
        beam(pix, 26, 78, 68, 4)
        beam(pix, 26, 130, 68, 4)
        beam(pix, 26, 78, 4, 56)
        beam(pix, 90, 78, 4, 56)
        if tier == 1:
            beam(pix, 56, 82, 3, 48)
    gable(pix, (60, 34), (16, 84), (104, 82), TILE)
    pix.rect(26, 82, 68, 2, STONE[0])
    pix.rect(28, 84, 64, 1, (28, 22, 20))
    chimney(pix, 86, 16, 58)
    # Forge mouth: brick reveal, coals, flame.
    pix.rect(40, 96, 28, 34, (92, 42, 32))
    stone_wall(pix, 40, 96, 28, 34, seed=6, ramp=[
        (62, 28, 24),
        (96, 44, 34),
        (132, 64, 46),
        (164, 88, 60),
        (196, 120, 84),
        (220, 156, 116),
    ])
    pix.rect(46, 108, 16, 20, (28, 16, 14))
    for cx, cy in ((48, 122), (54, 124), (60, 121), (52, 118)):
        pix.put(cx, cy, EMBER[3])
        pix.put(cx + 1, cy, EMBER[1])
    flame(pix, 54, 116)
    pix.put(50, 112, EMBER[5])
    pix.put(58, 110, EMBER[4])
    # Warm spill on the jamb.
    pix.put(45, 112, (176, 110, 64))
    pix.put(62, 114, (150, 86, 48))
    anvil(pix, 70, 112)
    barrel(pix, 16, 114)
    # Tongs on the wall.
    pix.rect(78, 88, 1, 10, IRON[3])
    pix.put(76, 88, IRON[4])
    pix.put(80, 88, IRON[2])
    pix.put(77, 98, TIMBER[3])
    window(pix, 66, 88, 10, 12, curtains=False)
    flower_box(pix, 18, 126)
    if tier >= 2:
        banner(pix, 34, 48, 26, ROSE, "anvil")
        pix.rect(20, 80, 80, 2, GOLD[3])
        pix.rect(20, 80, 80, 1, GOLD[5])
    pix.outline()
    smoke(pix, 90, 18)
    return pix.image()


def generate_market(tier: int) -> Image.Image:
    pix = Pix(120, 140)
    step(pix, 14, 118, 92, 14)
    # Stall posts.
    beam(pix, 22, 70, 5, 52)
    beam(pix, 92, 74, 5, 48)
    # Counter.
    pix.rect(18, 104, 86, 16, TIMBER[2])
    pix.rect(18, 104, 86, 2, TIMBER[5])
    pix.rect(18, 118, 86, 2, TIMBER[0])
    for gx in range(24, 96, 8):
        pix.put(gx, 112, TIMBER[1])
        pix.put(gx + 1, 114, TIMBER[0])
    stripe_a = (150, 52, 48) if tier else (46, 104, 64)
    stripe_b = (236, 214, 180) if tier else (168, 196, 140)
    awning(pix, 16, 48, 88, 40, stripe_a, stripe_b)
    # Goods.
    apple(pix, 28, 96, True)
    apple(pix, 36, 98, True)
    apple(pix, 44, 96, False)
    loaf(pix, 54, 96)
    loaf(pix, 64, 98)
    # Cloth bolts standing.
    pix.rect(76, 92, 5, 12, WOOL[3])
    pix.rect(76, 92, 5, 2, WOOL[5])
    pix.rect(82, 94, 5, 10, ROSE[3])
    pix.rect(82, 94, 1, 10, ROSE[5])
    # Scale.
    pix.rect(48, 78, 1, 16, IRON[2])
    pix.rect(44, 80, 9, 1, IRON[4])
    pix.put(44, 82, IRON[3])
    pix.put(52, 82, IRON[3])
    pix.rect(42, 86, 4, 2, TIMBER[3])
    pix.rect(51, 88, 4, 2, TIMBER[2])
    crates_and_goods(pix, 96, 104)
    # Sack.
    pix.rect(24, 108, 8, 8, CREAM[2])
    pix.rect(25, 108, 6, 2, CREAM[4])
    pix.put(27, 107, TIMBER[1])
    if tier >= 1:
        pix.rect(36, 64, 3, 12, GOLD[3])
        pix.put(37, 66, GOLD[5])
    if tier >= 2:
        banner(pix, 98, 28, 22, MOSS_CLOTH, "sword")
        # Bunting under the awning bar.
        for bx in range(22, 96, 8):
            pix.put(bx, 52, ROSE[4] if (bx // 8) % 2 == 0 else GOLD[4])
            pix.put(bx + 1, 53, ROSE[2] if (bx // 8) % 2 == 0 else GOLD[2])
    pix.outline()
    return pix.image()


def generate_inn(tier: int) -> Image.Image:
    pix = Pix(120, 160)
    step(pix, 36, 138, 48, 14)
    # Ground floor stone, upper floor jetties out.
    stone_wall(pix, 34, 100, 52, 42, seed=2)
    if tier == 0:
        timber_wall(pix, 22, 64, 78, 40, seed=3)
    else:
        plaster_wall(pix, 22, 64, 78, 40, seed=tier)
        beam(pix, 22, 64, 78, 4)
        beam(pix, 22, 100, 78, 4)
        beam(pix, 22, 64, 4, 40)
        beam(pix, 96, 64, 4, 40)
        beam(pix, 58, 68, 3, 32)
    # Jetty shadow on the stone.
    pix.rect(34, 100, 52, 2, STONE[0])
    gable(pix, (60, 22), (12, 70), (110, 66), TILE)
    pix.rect(24, 68, 72, 2, PLASTER[1])
    pix.rect(26, 70, 68, 1, (36, 30, 28))
    chimney(pix, 88, 8, 52)
    door(pix, 52, 112, 16, 28, arch=True)
    window(pix, 30, 74, 12, 14, curtains=True)
    window(pix, 78, 74, 12, 14, curtains=True)
    window(pix, 40, 110, 9, 10, curtains=False)
    flower_box(pix, 26, 92)
    flower_box(pix, 74, 92)
    sign_mug(pix, 18, 108)
    # Bench.
    pix.rect(78, 132, 18, 3, TIMBER[3])
    pix.rect(78, 132, 18, 1, TIMBER[5])
    pix.rect(80, 135, 2, 6, TIMBER[1])
    pix.rect(94, 135, 2, 6, TIMBER[1])
    # Lantern by the door.
    pix.rect(70, 116, 4, 5, IRON[2])
    pix.put(71, 117, AMBER[5])
    pix.put(72, 118, EMBER[5])
    if tier >= 2:
        banner(pix, 48, 36, 24, ROSE, "mug")
        pix.rect(16, 66, 90, 2, GOLD[3])
    pix.outline()
    smoke(pix, 92, 10)
    return pix.image()


def generate_guild(tier: int) -> Image.Image:
    pix = Pix(156, 176)
    step(pix, 48, 150, 60, 16)
    # Side turrets and a lower hall, so it is not another house.
    stone_wall(pix, 18, 70, 28, 90, seed=1)
    stone_wall(pix, 110, 78, 28, 82, seed=5)
    wall_ramp = STONE
    if tier == 0:
        timber_wall(pix, 42, 96, 72, 58, seed=4)
        beam(pix, 42, 96, 72, 4)
    else:
        stone_wall(pix, 42, 88, 72, 66, seed=2, ramp=wall_ramp)
    # Merlons sit on the turret tops. A gap here reads as floating blocks.
    battlement(pix, 16, 62, 32)
    battlement(pix, 108, 70, 32)
    if tier == 0:
        gable(pix, (78, 40), (40, 100), (116, 96), TILE)
    else:
        # Slate roof between the turrets.
        gable(pix, (78, 36), (40, 92), (116, 90), SLATE)
        pix.rect(40, 88, 76, 3, STONE[2])
    door(pix, 68, 124, 18, 30, arch=True)
    # Arrow slits on the turrets.
    for sx, sy in ((28, 88), (28, 112), (122, 96), (122, 120)):
        pix.rect(sx, sy, 3, 8, (28, 24, 22))
        pix.put(sx + 1, sy, STONE[5])
    window(pix, 52, 108, 10, 12, curtains=False)
    window(pix, 94, 108, 10, 12, curtains=False)
    # Shield over the arch.
    pix.rect(72, 112, 10, 12, WOOL[2])
    pix.rect(73, 113, 8, 3, WOOL[4])
    pix.rect(76, 116, 2, 6, GOLD[4])
    pix.rect(74, 118, 6, 2, GOLD[3])
    pix.put(74, 122, WOOL[0])
    pix.put(79, 122, WOOL[0])
    torch(pix, 48, 132)
    torch(pix, 100, 132)
    # Moss at the wet base of the left turret.
    for mx, my in ((20, 150), (22, 152), (24, 149), (19, 146)):
        pix.put(mx, my, LEAF[2])
        pix.put(mx + 1, my, LEAF[3])
    if tier >= 2:
        banner(pix, 22, 78, 32, ROSE, "sword")
        banner(pix, 118, 86, 28, WOOL, "sword")
        pix.rect(44, 92, 68, 2, GOLD[3])
    pix.outline()
    return pix.image()


def chest(pix: Pix, x: int, y: int, open_lid: bool) -> None:
    # Body planks.
    pix.rect(x, y + 16, 52, 28, TIMBER[2])
    for row in range(4):
        yy = y + 16 + row * 7
        pix.rect(x, yy, 52, 6, TIMBER[3 if row % 2 == 0 else 2])
        pix.rect(x, yy, 52, 1, TIMBER[4])
        pix.rect(x, yy + 5, 52, 1, TIMBER[0])
        pix.put(x + 8, yy + 2, TIMBER[1])
        pix.put(x + 30, yy + 3, TIMBER[0])
    # Iron bands.
    for bx in (x + 6, x + 24, x + 40):
        pix.rect(bx, y + 16, 4, 28, IRON[2])
        pix.rect(bx, y + 16, 1, 28, IRON[4])
        for ry in (y + 20, y + 30, y + 40):
            pix.put(bx + 1, ry, IRON[5])
            pix.put(bx + 2, ry + 1, IRON[1])
    # Lock plate.
    pix.rect(x + 22, y + 26, 10, 12, IRON[3])
    pix.rect(x + 22, y + 26, 10, 1, IRON[5])
    pix.rect(x + 25, y + 30, 4, 5, (20, 16, 14))
    pix.put(x + 26, y + 31, GOLD[4])
    if open_lid:
        # Raised lid, seen from the front, interior gold.
        pix.rect(x + 2, y, 48, 8, TIMBER[3])
        pix.rect(x + 2, y, 48, 2, TIMBER[5])
        pix.rect(x + 4, y + 8, 44, 8, (36, 22, 16))
        # Coins.
        for i, cx in enumerate(range(x + 10, x + 40, 6)):
            pix.rect(cx, y + 12, 5, 3, GOLD[3 + (i % 2)])
            pix.put(cx + 1, y + 12, GOLD[5])
        pix.put(x + 28, y + 11, (196, 48, 56))
        pix.put(x + 29, y + 11, (240, 120, 120))
        pix.put(x + 16, y + 10, (64, 140, 120))
    else:
        # Domed lid as plank courses with a curve.
        for row, inset in ((0, 10), (1, 6), (2, 3), (3, 1), (4, 0)):
            pix.rect(x + inset, y + row * 4, 52 - inset * 2, 4, TIMBER[3 if row % 2 else 4])
            pix.rect(x + inset, y + row * 4, 52 - inset * 2, 1, TIMBER[5])
            pix.rect(x + inset, y + row * 4 + 3, 52 - inset * 2, 1, TIMBER[1])
        for bx in (x + 6, x + 24, x + 40):
            pix.rect(bx, y + 4, 4, 14, IRON[2])
            pix.put(bx, y + 6, IRON[5])
            pix.put(bx + 1, y + 12, IRON[4])
        pix.rect(x + 22, y + 8, 8, 8, IRON[3])
        pix.put(x + 25, y + 11, GOLD[5])


def generate_vault(opened: bool) -> Image.Image:
    pix = Pix(88, 104)
    stone_wall(pix, 10, 78, 68, 18, seed=2)
    pix.rect(8, 76, 72, 3, STONE[4])
    pix.rect(8, 78, 72, 1, STONE[1])
    chest(pix, 18, 28, opened)
    # Corner boots of the plinth.
    pix.rect(6, 92, 6, 6, STONE[1])
    pix.rect(76, 92, 6, 6, STONE[1])
    pix.outline()
    return pix.image()


def generate_well() -> Image.Image:
    pix = Pix(56, 68)
    # Stone drum.
    for row, inset in ((0, 6), (1, 3), (2, 1), (3, 0), (4, 0), (5, 1)):
        stone_y = 28 + row * 5
        stone_wall(pix, 8 + inset, stone_y, 40 - inset * 2, 5, seed=row + 1)
    # Water.
    pix.rect(16, 34, 24, 8, (36, 78, 96))
    pix.rect(18, 35, 10, 2, (150, 196, 204))
    pix.put(20, 36, (220, 240, 236))
    pix.put(30, 38, (70, 120, 130))
    # Posts and a little roof.
    beam(pix, 12, 16, 4, 28)
    beam(pix, 40, 16, 4, 28)
    gable(pix, (28, 4), (8, 22), (48, 22), TILE)
    # Rope and bucket (wider wooden hoop, iron band).
    pix.rect(26, 18, 1, 14, TIMBER[1])
    pix.rect(20, 30, 12, 8, TIMBER[2])
    pix.rect(20, 30, 12, 1, TIMBER[4])
    pix.rect(20, 36, 12, 1, IRON[3])
    pix.rect(21, 31, 10, 5, TIMBER[0])
    pix.put(24, 33, IRON[4])
    pix.put(28, 34, (60, 90, 100))
    # Moss.
    pix.put(10, 48, LEAF[3])
    pix.put(11, 50, LEAF[2])
    pix.put(44, 52, LEAF[4])
    pix.outline()
    return pix.image()


def canopy_cluster(pix: Pix, cx: int, cy: int, rx: int, ry: int, ramp: list[tuple[int, int, int]], bias: int = 3) -> None:
    for y in range(cy - ry - 1, cy + ry + 2):
        for x in range(cx - rx - 1, cx + rx + 2):
            nx = (x - cx) / max(1, rx)
            ny = (y - cy) / max(1, ry)
            wobble = 0.18 * math.sin(x * 1.3 + y * 0.7) + 0.08 * math.sin(x * 0.4 - y)
            if nx * nx + ny * ny > 1.0 + wobble:
                continue
            light = bias / 5 - 0.55 * nx - 0.35 * ny
            if light > 0.85:
                tone = 5
            elif light > 0.55:
                tone = 4
            elif light > 0.3:
                tone = 3
            elif light > 0.05:
                tone = 2
            else:
                tone = 1
            # Keep a hard step. Overlapping clusters replace, they do not blend.
            pix.put(x, y, ramp[clamp_i(tone, len(ramp))])


def trunk(pix: Pix, x: int, y: int, w: int, h: int) -> None:
    pix.rect(x, y, w, h, TIMBER[2])
    pix.rect(x, y, 1, h, TIMBER[4])
    pix.rect(x + w - 1, y, 1, h, TIMBER[0])
    for yy in range(y + 2, y + h - 2, 4):
        pix.put(x + 1, yy, TIMBER[1])
        pix.put(x + w // 2, yy + 1, TIMBER[0])
        pix.put(x + w // 2 + 1, yy + 2, TIMBER[1])
    # Knot.
    kx = x + w // 2
    ky = y + h // 2
    pix.put(kx, ky, TIMBER[0])
    pix.put(kx + 1, ky, TIMBER[4])
    pix.put(kx, ky + 1, TIMBER[1])
    # Roots.
    pix.rect(x - 3, y + h - 2, 3, 2, TIMBER[1])
    pix.rect(x + w, y + h - 3, 4, 2, TIMBER[2])
    pix.put(x - 3, y + h - 1, TIMBER[0])
    pix.put(x + w + 3, y + h - 2, TIMBER[0])


# Extra canopy colors. The shared LEAF ramp stays for building moss.
CANOPY = [
    (8, 26, 12),
    (14, 42, 16),
    (20, 58, 20),
    (28, 76, 24),
    (36, 94, 28),
    (48, 112, 32),
    (60, 128, 38),
    (74, 142, 44),
    (90, 156, 50),
    (64, 118, 40),
    (36, 84, 36),
    (20, 56, 28),
]
BLOSSOM = [
    (96, 36, 58),
    (140, 68, 90),
    (176, 104, 122),
    (200, 146, 152),
    (220, 176, 168),
]
APPLE = [(120, 24, 28), (168, 36, 36), (206, 64, 52), (236, 120, 96)]
BIRD = [(36, 36, 48), (72, 78, 96), (186, 150, 64), (240, 210, 120)]


def _leaf_clump(pix: Pix, cx: int, cy: int, rx: int, ry: int, bias: int) -> None:
    for y in range(cy - ry - 1, cy + ry + 2):
        for x in range(cx - rx - 1, cx + rx + 2):
            nx = (x - cx) / max(1, rx)
            ny = (y - cy) / max(1, ry)
            wob = 0.16 * math.sin(x * 1.7 + y * 0.6) + 0.1 * math.sin(x * 0.45 - y * 1.1)
            if nx * nx + ny * ny > 1.0 + wob:
                continue
            # Sky holes so the crown is leaves, not a filled ellipse.
            if (x * 3 + y * 5 + bias) % 17 == 0 and nx * nx + ny * ny < 0.45:
                continue
            light = bias / 6 - 0.7 * nx - 0.45 * ny
            tone = clamp_i(int((light + 0.8) * 4.2), len(CANOPY))
            if (x + y + bias) % 9 == 0:
                tone = min(len(CANOPY) - 1, tone + 2)
            if (x * 2 + bias) % 13 == 0:
                tone = max(0, tone - 2)
            pix.put(x, y, CANOPY[tone])


def _blossom(pix: Pix, x: int, y: int) -> None:
    pix.put(x, y, BLOSSOM[2])
    pix.put(x - 1, y, BLOSSOM[1])
    pix.put(x + 1, y, BLOSSOM[3])
    pix.put(x, y - 1, BLOSSOM[4])
    pix.put(x, y + 1, BLOSSOM[0])
    pix.put(x + 1, y + 1, (255, 210, 80))


def _apple(pix: Pix, x: int, y: int) -> None:
    pix.put(x, y, APPLE[2])
    pix.put(x + 1, y, APPLE[3])
    pix.put(x, y + 1, APPLE[1])
    pix.put(x + 1, y + 1, APPLE[0])
    pix.put(x, y - 1, CANOPY[4])
    pix.put(x + 1, y - 1, CANOPY[6])


def generate_tree_round() -> Image.Image:
    pix = Pix(80, 100)
    trunk(pix, 34, 64, 10, 28)
    # Moss and a second bark tone so the trunk is not one brown bar.
    pix.rect(36, 70, 2, 16, (86, 110, 64))
    pix.put(38, 78, (140, 168, 96))
    pix.put(35, 86, (160, 120, 72))
    pix.put(41, 74, TIMBER[5])
    specs = (
        (40, 42, 24, 18, 3),
        (22, 48, 14, 12, 2),
        (58, 46, 14, 12, 4),
        (30, 28, 12, 11, 5),
        (50, 26, 13, 11, 4),
        (40, 50, 16, 10, 2),
        (16, 36, 8, 8, 3),
        (66, 38, 8, 7, 5),
        (40, 18, 8, 7, 6),
    )
    for cx, cy, rx, ry, bias in specs:
        _leaf_clump(pix, cx, cy, rx, ry, bias)
    for bx, by in ((24, 30), (34, 20), (48, 18), (58, 28), (28, 44), (52, 40)):
        _blossom(pix, bx, by)
    for ax, ay in ((22, 50), (60, 46), (40, 34)):
        _apple(pix, ax, ay)
    # A bird on the lit side. Different shape from the fruit.
    pix.rect(62, 22, 6, 3, BIRD[0])
    pix.put(67, 22, BIRD[2])
    pix.put(68, 21, BIRD[3])
    pix.put(63, 21, BIRD[1])
    pix.put(64, 23, BIRD[2])
    pix.put(61, 23, BIRD[0])
    for lx, ly in ((8, 40), (6, 32), (74, 34), (76, 44), (40, 6), (26, 10), (56, 8)):
        pix.put(lx, ly, CANOPY[7])
        pix.put(lx, ly + 1, CANOPY[4])
    pix.outline()
    return pix.image()


def generate_tree_tall() -> Image.Image:
    pix = Pix(48, 112)
    trunk(pix, 20, 78, 8, 26)
    pix.rect(22, 84, 2, 12, (36, 64, 30))
    pix.put(23, 90, (64, 96, 42))
    pix.put(21, 96, TIMBER[0])
    layers = (
        (24, 86, 16, 7, 2),
        (24, 74, 14, 7, 3),
        (24, 62, 12, 7, 3),
        (24, 50, 11, 6, 4),
        (24, 38, 9, 6, 5),
        (24, 26, 7, 6, 5),
        (24, 16, 4, 5, 6),
    )
    for cx, cy, rx, ry, bias in layers:
        _leaf_clump(pix, cx, cy, rx, ry, bias)
        # Needle tips along the lit edge of each tier.
        for k in range(-rx, rx, 3):
            pix.put(cx + k, cy - ry, CANOPY[8])
            pix.put(cx + k, cy - ry + 1, CANOPY[6])
    for cx, cy in ((16, 70), (32, 58), (20, 44), (30, 30)):
        pix.put(cx, cy, (120, 64, 36))
        pix.put(cx + 1, cy, (168, 96, 48))
        pix.put(cx, cy + 1, (90, 48, 28))
    pix.put(24, 8, CANOPY[8])
    pix.put(23, 9, CANOPY[7])
    pix.put(25, 9, CANOPY[5])
    pix.outline()
    return pix.image()


def generate_ground() -> Image.Image:
    return life_art.ground()


def generate_path() -> Image.Image:
    return street_art.cozy_path()


def generate_folk() -> Image.Image:
    return life_art.folk()


def generate_backdrop() -> Image.Image:
    pix = Pix(360, 200)
    # Banded dusk. Plum overhead, warm only at the horizon.
    bands = (
        (0, 36, SKY[0]),
        (36, 78, SKY[1]),
        (78, 120, SKY[2]),
        (120, 150, SKY[3]),
        (150, 168, SKY[4]),
    )
    for y0, y1, col in bands:
        pix.rect(0, y0, 360, y1 - y0, col)
    # A small moon in the plum. Not a noon sun.
    for y in range(18, 36):
        for x in range(292, 310):
            d = (x - 301) ** 2 + (y - 27) ** 2
            if d <= 49:
                pix.put(x, y, (168, 160, 184))
            if d <= 16:
                pix.put(x, y, (206, 198, 216))
    # Setting sun, low, so the ridge covers the bottom of the disc.
    for y in range(140, 172):
        for x in range(36, 76):
            d = (x - 56) ** 2 + (y - 166) ** 2
            if d <= 160:
                pix.put(x, y, (210, 96, 42))
            if d <= 48:
                pix.put(x, y, (236, 148, 64))
    # Lumpy clouds: stacked runs, flat shaded bottoms, not one oval.
    clouds = (
        (78, 22, (10, 18, 26, 22, 14)),
        (160, 14, (8, 16, 20, 12)),
        (230, 28, (12, 22, 30, 24, 16, 8)),
        (306, 16, (8, 14, 18, 10)),
    )
    for cx, cy, runs in clouds:
        for i, rw in enumerate(runs):
            y = cy + i * 2
            tone = CLOUD[3] if i < 2 else CLOUD[2] if i < len(runs) - 1 else CLOUD[1]
            pix.rect(cx, y, rw, 2, tone)
            pix.put(cx, y, CLOUD[2])
            pix.put(cx + rw - 1, y + 1, CLOUD[0])
            if i == len(runs) - 1:
                for x in range(cx + 1, cx + rw - 1):
                    pix.put(x, y + 1, AMBER[2] if (x + y) % 3 else AMBER[1])
    # Amber horizon under the plum, so the sky matches the street lamps.
    for y in range(118, 152):
        t = (y - 118) / 34
        for x in range(360):
            base = SKY[clamp_i(int(2 + t * 2), len(SKY))]
            warm = AMBER[clamp_i(int(1 + t * 3), len(AMBER))]
            mix = (
                int(base[0] * (1 - t * 0.45) + warm[0] * t * 0.45),
                int(base[1] * (1 - t * 0.35) + warm[1] * t * 0.55),
                int(base[2] * (1 - t * 0.25) + warm[2] * t * 0.35),
            )
            pix.put(x, y, mix)
    # Distant bluff and a round cave mouth, like the road out of town.
    for x in range(268, 348):
        col = 132 + int(10 * math.sin(x * 0.11))
        for y in range(col, 172):
            pix.put(x, y, STONE[1] if y < col + 4 else STONE[0])
    for y in range(148, 170):
        for x in range(290, 326):
            d = (x - 308) ** 2 + (y - 159) ** 2
            if d <= 180:
                glow = EMBER[4] if d > 120 else EMBER[5] if d > 48 else EMBER[6]
                pix.put(x, y, glow)
            elif d <= 220:
                pix.put(x, y, STONE[2])
    # Distant ridge with tree bumps.
    for x in range(360):
        ridge = 150 + int(6 * math.sin(x * 0.05) + 3 * math.sin(x * 0.13))
        if 150 < x < 230:
            ridge -= 8
        for y in range(ridge, 176):
            pix.put(x, y, LEAF[2] if y < ridge + 2 else LEAF[1])
    for tx in (30, 70, 120, 190, 250, 300, 340):
        pix.rect(tx, 146, 2, 10, TIMBER[1])
        canopy_cluster(pix, tx + 1, 142, 6, 5, LEAF, bias=3)
    # A far roof, so the ridge is a place.
    pix.rect(200, 140, 10, 6, STONE[3])
    gable(pix, (205, 132), (198, 142), (214, 142), TILE)
    birds = (
        (72, 44, 0),
        (128, 36, 1),
        (198, 50, 0),
        (268, 40, 1),
        (318, 54, 0),
    )
    for bx, by, flip in birds:
        wing = -2 if flip else 2
        body = (32, 28, 40)
        pix.put(bx, by, body)
        pix.put(bx + 1, by, (48, 44, 56))
        pix.put(bx + wing, by - 1, (64, 62, 74))
        pix.put(bx - wing, by, (64, 62, 74))
        pix.put(bx + wing - 1, by - 2, (82, 80, 92))
        pix.put(bx - wing + 1, by - 2, (82, 80, 92))
        pix.put(bx, by + 1, (20, 16, 26))
    # The same dusk greens as the lawn tile. 120 divides 360.
    for y in range(176, 200):
        for x in range(360):
            band = (x // 120 + (0 if y < 188 else 1)) % 2
            pix.put(x, y, GRASS[2] if band == 0 else GRASS[3])
    return pix.image()


def generate_sheet() -> Image.Image:
    sheet = Image.new("RGBA", (680, 640), (186, 206, 196, 255))
    for col, kind in enumerate(("forge", "market", "inn", "guild")):
        for tier in range(3):
            name = f"{kind}_t{tier}"
            sprite = authored_inn_t2() if name == "inn_t2" else authored(name)
            sheet.paste(sprite, (12 + col * 166, 16 + tier * 188), sprite)
    vault = authored("vault_shut")
    well = authored("well")
    # The bottom row is shorter than the vault, so they are pasted bottom-up.
    sheet.paste(vault, (12, 640 - vault.height), vault)
    sheet.paste(well, (110, 640 - well.height), well)
    return sheet


README = """# Town assets

Owned Idle Party pixel art for the out-of-dungeon town.

## Provenance / license

| Field | Value |
|-------|--------|
| Author | Idle Party (this repository) |
| Tool | `tool/generate_town_art.py` |
| Method | Hand-placed pixel materials (stone courses, tile rows, cloth folds, chibi townsfolk). No foreign packs. Authored overrides (AI-assisted concept with the game's own sprites as reference, downscaled to a per-sprite palette with the ink contour, then pixel-edited) come from `tool/art_src/town/`: the three folk walker rows, static townsfolk and big decor, every building facade tier (`forge/market/inn/guild_t0..t2`), the well, both vault states and `cozy_props.png`. |
| External packs | None |
| License | Same as the rest of `assets/custom/` — original game art |

Three painted facade tiers (timber / plaster or ashlar / banners). AL10
pennants and AL20 lanterns are owned pixel strips. Townsfolk frames share
one sheet. `TownFolkSheet` in Dart uses the same 96×112 cells and
draws them beside the party with nearest-neighbor.

Deterministic: no RNG. Regenerate:

```
python3 tool/generate_town_art.py
```

## Style

| Rule | Choice |
|------|--------|
| Ink (32, 22, 18), 1 px contour | Same warm ink as the heroes |
| Light | Dusk. Upper-left key, plum sky, warm horizon, lamp windows |
| Ground | Dark saturated lawn, 128×128, seamless tufts. Cobble flower beds stay on path tiles only |
| Roofs | Individual tiles. Guild slate, houses terracotta, market a folded awning |
| Windows | Hot amber glass, wood mullions, light stays inside the frame |
| People | Smith, innkeeper and gardener, all authored rows. Smith: stand + 6-frame walk; innkeeper and gardener: stand + 4 walk frames |
| Scale | `FilterQuality.none`. Folk are authored for the 48×56 yard |

## Files

| File | Use |
|------|-----|
| backdrop.png | Dusk sky, moon, low sun, ridge, distant roof |
| ground.png | Dusk lawn, 128×128, edges meet |
| path.png / path_b.png | Cobble street with kerbs, 360×36, wraps in x (`tool/town_street_art.py`) |
| approach.png | Cobble spur with kerbs, 36×192, wraps in y (`tool/town_street_art.py`) |
| alert.png | Claim spark on guild and vault |
| tree_round.png / tree_tall.png | Leaf clumps, blossoms, fruit |
| shrub.png / wild.png / herbs.png | Edge plantings |
| meadow.png / thicket.png / scuff.png | Unique lawn clumps, placed once |
| worn.png | Doorstep cobbles that thin out into the lawn (`tool/town_street_art.py`) |
| contact.png | Dark grass under a building |
| folk.png | 3 rows × 7 cells (smith 7, others 5), 96×112 cells (rows from `tool/art_src/town/folk_smith_row.png`, `folk_innkeeper_row.png`, `folk_gardener_row.png`) |
| well.png | Stone well |
| forge / market / inn / guild `_t0..t2` | Facades, all authored in `tool/art_src/town/` |
| vault_shut.png / vault_open.png | Ironbound chest on a plinth |
| cozy_props.png | Street lantern, crates, flower planter, bench (src rects in `TownCozyProps`) |
| yard_props.png | Laundry line, 56×26, 1:1 (`tool/town_street_art.py`, `TownCozyProps.laundry`) |
| decor.png | Beds, bushes, tufts, barrel, sacks, crate, fence, wheelbarrow, signpost, hay, cat, hens, bird; 1:1 (`tool/town_decor_art.py`, rects in `TownDecorCells`) |
| decor_big.png | Woodpile, cart, pond, fountain, rose arch, vegetable bed, barrels, crates, sacks, apple tree, white bush, bunting fence; 1:1 (`tool/art_src/town/decor_big.png`, rects in `TownBigDecorCells`) |
| townsfolk.png | Static townsfolk (blacksmith, vendor, guard, hen keeper, two children, washerwoman, seated bard) and animals (dog, hens, rooster, ducks, cat, bird) at 4 px per logical px (`tool/art_src/town/townsfolk.png`, rects in `TownFolkCells`) |
"""


def with_authored_folk(sheet: Image.Image) -> Image.Image:
    """Every walker row is authored at the innkeeper's density, right-facing.

    Row 0 smith: stand + a 6-frame walk (contact, down, passing per side), so
    the sheet is 7 cells wide. Row 1 innkeeper and row 2 gardener: stand + 4
    walk frames (`tool/art_src/town/folk_*_row.png`); their extra cells stay
    empty.
    """
    rows = (
        ("folk_smith_row", 7),
        ("folk_innkeeper_row", 5),
        ("folk_gardener_row", 5),
    )
    out = Image.new("RGBA", (FOLK_CELL_W * 7, sheet.height), (0, 0, 0, 0))
    for index, (name, cells) in enumerate(rows):
        row = Image.open(AUTHORED_DIR / f"{name}.png").convert("RGBA")
        if row.size != (FOLK_CELL_W * cells, FOLK_CELL_H):
            raise SystemExit(f"{name}.png must be {FOLK_CELL_W * cells}x{FOLK_CELL_H}")
        out.paste(row, (0, index * FOLK_CELL_H))
    return out


def authored_inn_t2() -> Image.Image:
    """Front-on authored inn; same 120x160 canvas and ground line as inn_t0/t1."""
    img = Image.open(AUTHORED_DIR / "inn_t2.png").convert("RGBA")
    if img.size != (120, 160):
        raise SystemExit("art_src/town/inn_t2.png must be 120x160")
    return img


# Authored facades (AI-assisted concept, downscaled to a per-sprite palette
# with the ink contour, then pixel-edited). Same canvas and ground line as
# the procedural tiers, so TownSceneLayout is unchanged.
AUTHORED_SIZES = {
    "forge": (120, 156),
    "market": (120, 140),
    "inn": (120, 160),
    "guild": (156, 176),
    "well": (56, 68),
    "vault_shut": (88, 104),
    "vault_open": (88, 104),
    "cozy_props": (68, 36),
    # Static townsfolk and animals, 4 source px per logical px (innkeeper density).
    "townsfolk": (581, 103),
    # Bigger yard decor, 1:1 like decor.png.
    "decor_big": (420, 38),
}


def cozy_props_dying() -> Image.Image:
    """Street lantern with a low, guttering flame (not a noon torch)."""
    img = authored("cozy_props").copy()
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if r > 200 and g > 100 and b < 90:
                px[x, y] = (
                    max(120, int(r * 0.72)),
                    max(48, int(g * 0.55)),
                    max(18, int(b * 0.65)),
                    a,
                )
            elif r > 160 and g > 70 and b < 40:
                px[x, y] = (r, max(42, g - 18), b, a)
    return img


def authored(name: str) -> Image.Image:
    key = name.rsplit("_t", 1)[0] if name[-3:-1] == "_t" else name
    img = Image.open(AUTHORED_DIR / f"{name}.png").convert("RGBA")
    if img.size != AUTHORED_SIZES[key]:
        raise SystemExit(f"art_src/town/{name}.png must be {AUTHORED_SIZES[key]}")
    return img


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--preview", default="", help="Also copy review PNGs here")
    args = parser.parse_args()
    ASSETS_DIR.mkdir(parents=True, exist_ok=True)

    assets: list[tuple[str, Image.Image]] = [
        ("backdrop.png", generate_backdrop()),
        ("ground.png", generate_ground()),
        ("path.png", generate_path()),
        ("path_b.png", street_art.cozy_path_alt()),
        ("approach.png", street_art.cozy_approach()),
        ("tree_round.png", generate_tree_round()),
        ("tree_tall.png", generate_tree_tall()),
        ("shrub.png", life_art.shrub()),
        ("wild.png", life_art.wild()),
        ("herbs.png", life_art.herbs()),
        ("worn.png", street_art.doorstep()),
        ("meadow.png", life_art.meadow()),
        ("thicket.png", life_art.thicket()),
        ("scuff.png", life_art.scuff()),
        ("contact.png", life_art.contact()),
        ("nameplate.png", life_art.nameplate()),
        ("pennants.png", life_art.pennants()),
        ("lanterns.png", life_art.lanterns()),
        ("folk.png", with_authored_folk(generate_folk())),
        ("yard_props.png", street_art.clothesline()),
        ("alert.png", life_art.alert()),
        ("cozy_props.png", cozy_props_dying()),
        ("lantern_keeper.png", life_art.lantern_keeper()),
        ("decor.png", decor_art.decor_sheet()[0]),
        ("decor_big.png", authored("decor_big")),
        ("townsfolk.png", authored("townsfolk")),
        ("well.png", authored("well")),
        ("vault_shut.png", authored("vault_shut")),
        ("vault_open.png", authored("vault_open")),
        ("buildings_sheet.png", generate_sheet()),
    ]
    for t in range(3):
        assets.extend(
            [
                (f"forge_t{t}.png", authored(f"forge_t{t}")),
                (f"market_t{t}.png", authored(f"market_t{t}")),
                (f"inn_t{t}.png", authored_inn_t2() if t == 2 else authored(f"inn_t{t}")),
                (f"guild_t{t}.png", authored(f"guild_t{t}")),
            ]
        )

    by_name = {name: img for name, img in assets}

    def paste(dst: Image.Image, img: Image.Image, xy: tuple[int, int]) -> None:
        dst.paste(img, xy, img)

    preview = by_name["backdrop.png"].resize((360, 520), Image.Resampling.NEAREST)
    grass = by_name["ground.png"]
    for y in range(168, 520, grass.height):
        for x in range(0, 360, grass.width):
            preview.paste(grass, (x, y))
    path = by_name["path.png"]
    preview.paste(path, (0, 300), path)
    paste(preview, by_name["worn.png"], (20, 430))
    paste(preview, by_name["worn.png"], (150, 436))
    paste(preview, by_name["worn.png"], (270, 428))
    paste(preview, by_name["shrub.png"], (300, 246))
    paste(preview, by_name["tree_round.png"], (0, 200))
    paste(preview, by_name["tree_tall.png"], (312, 188))
    paste(preview, by_name["guild_t1.png"], (8, 210))
    paste(preview, by_name["vault_shut.png"], (262, 250))
    paste(preview, by_name["well.png"], (156, 292))
    paste(preview, by_name["forge_t1.png"], (4, 360))
    paste(preview, by_name["market_t1.png"], (120, 376))
    paste(preview, by_name["inn_t1.png"], (236, 356))
    folk = by_name["folk.png"]
    for person, fx in ((0, 24), (1, 280), (2, 156)):
        cell = folk.crop(
            (
                0,
                person * FOLK_CELL_H,
                FOLK_CELL_W,
                person * FOLK_CELL_H + FOLK_CELL_H,
            )
        )
        shown = cell.resize((FOLK_CELL_W // 2, FOLK_CELL_H // 2), Image.Resampling.NEAREST)
        paste(preview, shown, (fx, 340))
    assets.append(("preview_a56.png", preview))

    def stats(name: str) -> tuple[int, float]:
        return life_art.opaque_stats(by_name[name])

    life_art.assert_path_seam(by_name["path.png"])
    life_art.assert_path_seam(by_name["path_b.png"])
    life_art.assert_same_joint(by_name["path.png"], by_name["path_b.png"])
    ground_n, ground_top = stats("ground.png")
    seam, interior = life_art.edge_gap(by_name["ground.png"])
    round_n, _ = stats("tree_round.png")
    tall_n, _ = stats("tree_tall.png")
    folk_n, _ = stats("folk.png")
    print(
        f"colors ground={ground_n} top={ground_top:.3f} "
        f"seam={seam:.2f} interior={interior:.2f} "
        f"tree_round={round_n} tree_tall={tall_n} folk={folk_n}"
    )
    # A calm lawn is mostly one mid green. The old slab was ~73% of a
    # single color, and a cut tile jumps several times the interior step.
    if ground_top > 0.68 or ground_n < 3:
        raise SystemExit("ground.png is still a flat lawn")
    if seam > max(6.0, interior * 1.75 + 2):
        raise SystemExit("ground.png still has a hard tile seam")
    if round_n < 24 or tall_n < 20:
        raise SystemExit("trees need more than a dozen colors")
    if folk_n < 70:
        raise SystemExit("folk.png is too thin")

    for name, img in assets:
        path_out = ASSETS_DIR / name
        if path_out.exists():
            old = Image.open(path_out).convert("RGBA")
            if old.size == img.size and old.tobytes() == img.convert("RGBA").tobytes():
                continue
        img.save(path_out)
        print(f"Wrote {path_out} {img.size}")
    (ASSETS_DIR / "README.md").write_text(README)
    print(f"Wrote {ASSETS_DIR / 'README.md'}")
    if args.preview:
        dest = Path(args.preview)
        dest.mkdir(parents=True, exist_ok=True)
        for name, _img in assets:
            (dest / f"town_{name}").write_bytes((ASSETS_DIR / name).read_bytes())
    return 0


if __name__ == "__main__":
    sys.exit(main())
