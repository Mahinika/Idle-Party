"""Small town decor, drawn 1:1 like the cozy props (deterministic).

Plantings, yard goods, fences, a wheelbarrow, a signpost and small life
(cat, chickens, a bird). Light comes from the upper left; every piece gets
a 1 px warm ink contour like the authored buildings. The sheet is one row;
the cell rects are written to `DECOR_CELLS` and mirrored in
`TownDecorCells` (lib/ui/shell/home/town_ambient.dart).
"""

from __future__ import annotations

from PIL import Image

from town_street_art import INK, LINEN, ROSE_CLOTH, BLUE_CLOTH, OCHRE_CLOTH, TIMBER, _contour

LEAF = [(30, 52, 30), (44, 74, 36), (62, 98, 44), (86, 124, 56), (118, 150, 72)]
SOIL = [(52, 36, 26), (74, 52, 36), (98, 70, 48)]
BARK = TIMBER
IRON = [(40, 40, 46), (70, 70, 78), (110, 110, 118)]
BURLAP = [(110, 86, 56), (146, 118, 80), (178, 150, 106), (204, 180, 136)]
CLAY = [(110, 52, 36), (152, 76, 50), (190, 110, 72), (214, 146, 104)]
GINGER = [(120, 62, 26), (168, 92, 40), (206, 130, 62), (232, 172, 104)]
HAY = [(150, 120, 48), (192, 160, 70), (224, 198, 108)]
RED = [(120, 30, 36), (176, 52, 52), (222, 96, 84)]
YELLOW = [(176, 130, 30), (226, 184, 60), (246, 222, 120)]
LILAC = [(96, 70, 140), (136, 104, 182), (180, 150, 214)]
WHITE = [(150, 146, 140), (206, 202, 194), (244, 240, 232)]


class Cell:
    def __init__(self, w: int, h: int) -> None:
        self.img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.px = self.img.load()
        self.w, self.h = w, h

    def put(self, x: int, y: int, c, a: int = 255) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[x, y] = (*c, a)

    def rect(self, x: int, y: int, w: int, h: int, c) -> None:
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.put(xx, yy, c)

    def box(self, x: int, y: int, w: int, h: int, ramp) -> None:
        """Shaded block: lit top/left, dark bottom/right."""
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                t = 2
                if yy == y or xx == x:
                    t = 3
                if yy == y + h - 1 or xx == x + w - 1:
                    t = 1
                self.put(xx, yy, ramp[min(t, len(ramp) - 1)])

    def blob(self, cx: float, cy: float, rx: float, ry: float, ramp, speck=None, seed: int = 0) -> None:
        """Lit dome (bush, sack). Light from the upper left."""
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                nx, ny = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
                d = nx * nx + ny * ny
                if d > 1:
                    continue
                lit = -nx * 0.6 - ny * 0.8
                t = 1 + (1 if lit > -0.3 else 0) + (1 if lit > 0.35 else 0) + (1 if lit > 0.75 and d < 0.6 else 0)
                if d > 0.75 and ny > 0:
                    t = 0
                h = (x * 73 + y * 151 + seed * 37) % 11
                if h == 0:
                    t = max(0, t - 1)
                self.put(x, y, ramp[min(t, len(ramp) - 1)])
                if speck and h == 5 and d < 0.8:
                    self.put(x, y, speck)

    def ink(self) -> Image.Image:
        _contour(self.img, skip=lambda x, y: False)
        return self.img


def flowerbed() -> Image.Image:
    c = Cell(24, 9)
    c.blob(12, 5.5, 11, 3.6, SOIL)
    c.blob(7, 4.2, 6, 3.4, LEAF, seed=1)
    c.blob(16, 4.0, 7, 3.4, LEAF, seed=2)
    for i, (x, y) in enumerate(((3, 3), (6, 2), (9, 4), (12, 2), (15, 3), (18, 2), (20, 4), (8, 5), (14, 5))):
        col = (RED, YELLOW, LILAC, WHITE)[i % 4]
        c.put(x, y, col[2])
        c.put(x + 1, y, col[1])
        c.put(x, y + 1, col[0])
    return c.ink()


def flower_strip() -> Image.Image:
    """Low bed for a wall foot: 16x6 including ink."""
    c = Cell(16, 6)
    c.rect(1, 3, 14, 2, SOIL[1])
    c.rect(1, 4, 14, 1, SOIL[0])
    for x in range(1, 15):
        c.put(x, 2, LEAF[2 if x % 3 else 3])
        if x % 2:
            c.put(x, 3, LEAF[1])
    for i, x in enumerate(range(2, 15, 3)):
        col = (RED, YELLOW, WHITE, LILAC, RED)[i]
        c.put(x, 1, col[2])
        c.put(x, 2, col[1])
    return c.ink()


def well_flowers() -> Image.Image:
    c = Cell(11, 8)
    c.blob(5.5, 5, 4.5, 2.6, LEAF, seed=3)
    for x, y, col in ((3, 2, YELLOW), (6, 1, WHITE), (8, 3, YELLOW), (4, 4, LILAC), (7, 5, WHITE)):
        c.put(x, y, col[2])
        c.put(x, y + 1, col[1])
    return c.ink()


def pots() -> Image.Image:
    c = Cell(14, 12)
    for x0, w, top, col in ((1, 6, 6, RED), (7, 5, 7, YELLOW)):
        c.blob(x0 + w / 2, top - 1, w / 2 + 0.5, 2.6, LEAF, seed=x0)
        c.put(x0 + 1, top - 3, col[2])
        c.put(x0 + w - 2, top - 2, col[1])
        c.put(x0 + w // 2, top - 3, col[2])
        for y in range(top, 11):
            inset = 1 if y > top + 2 else 0
            for x in range(x0 + inset, x0 + w - inset):
                t = 3 if x == x0 + inset else (1 if x == x0 + w - 1 - inset else 2)
                if y == top:
                    t = 3
                c.put(x, y, CLAY[t])
    return c.ink()


def bush() -> Image.Image:
    c = Cell(15, 11)
    c.blob(7.5, 6, 6.6, 4.6, LEAF, speck=RED[2], seed=4)
    return c.ink()


def bush_round() -> Image.Image:
    c = Cell(12, 10)
    c.blob(6, 5.5, 5.2, 4.2, LEAF, speck=WHITE[2], seed=5)
    return c.ink()


def tuft() -> Image.Image:
    c = Cell(7, 5)
    for x, hgt, t in ((1, 2, 2), (2, 3, 3), (3, 4, 4), (4, 3, 2), (5, 2, 3)):
        for y in range(5 - hgt, 5):
            c.put(x, y, LEAF[t if y == 5 - hgt else max(1, t - 1)])
    return c.img  # no ink: a tuft is a few blades


def tuft_flower() -> Image.Image:
    c = Cell(7, 6)
    for x, hgt, t in ((1, 2, 2), (2, 3, 3), (4, 3, 3), (5, 2, 2)):
        for y in range(6 - hgt, 6):
            c.put(x, y, LEAF[t if y == 6 - hgt else max(1, t - 1)])
    c.put(3, 1, YELLOW[2])
    c.put(3, 2, YELLOW[1])
    c.put(3, 3, LEAF[2])
    return c.img


def barrel() -> Image.Image:
    c = Cell(12, 14)
    for y in range(1, 13):
        bulge = 0 if 3 <= y <= 10 else 1
        for x in range(1 + bulge, 11 - bulge):
            t = 3 if x <= 2 + bulge else (1 if x >= 9 - bulge else 2)
            if x == 5:
                t = 3
            c.put(x, y, BARK[t])
    for y in (3, 10):
        for x in range(1, 11):
            c.put(x, y, IRON[2 if x < 4 else 1])
    for x in range(2, 10):
        c.put(x, 1, BARK[4] if x < 6 else BARK[3])
    return c.ink()


def sacks() -> Image.Image:
    c = Cell(14, 10)
    c.blob(9.5, 5.8, 4.2, 3.8, BURLAP, seed=6)
    c.blob(4.6, 6.2, 4.2, 3.6, BURLAP, seed=7)
    for x, y in ((4, 2), (5, 2), (9, 2), (10, 2)):
        c.put(x, y, BURLAP[0])
    c.put(4, 1, BURLAP[1])
    c.put(10, 1, BURLAP[1])
    for x in range(2, 7):
        if x % 2:
            c.put(x, 7, BURLAP[1])
    return c.ink()


def crate() -> Image.Image:
    c = Cell(11, 10)
    c.box(1, 1, 9, 8, BARK)
    for x in range(2, 9):
        c.put(x, 4, BARK[1])
    c.put(2, 2, BARK[4])
    for i in range(7):
        c.put(2 + i, 7 - i if 7 - i > 1 else 2, BARK[1])
    # apples on top
    c.put(3, 0, RED[2])
    c.put(4, 0, RED[1])
    c.put(6, 0, RED[2])
    return c.ink()


def fence() -> Image.Image:
    c = Cell(24, 11)
    for x0 in (1, 11, 21):
        for y in range(1, 10):
            c.put(x0, y, BARK[3])
            c.put(x0 + 1, y, BARK[1])
        c.put(x0, 0, BARK[4])
    for y in (3, 7):
        for x in range(3, 21):
            if x in (11, 12):
                continue
            c.put(x, y, BARK[3] if (x * 5) % 7 else BARK[4])
            c.put(x, y + 1, BARK[1])
    return c.ink()


def wheelbarrow() -> Image.Image:
    c = Cell(22, 13)
    # tray
    for y in range(4, 8):
        for x in range(3 + (y - 4), 16 - (y - 4) // 2):
            t = 3 if y == 4 else 2 if x < 10 else 1
            c.put(x, y, BARK[t])
    # load: hay and two pumpkins
    for x in range(4, 15):
        c.put(x, 3, HAY[2 if x % 3 else 1])
        c.put(x, 2, HAY[1] if x % 2 else HAY[0])
    c.blob(7, 2.5, 2.2, 1.8, CLAY, seed=8)
    # handles and leg
    for i in range(6):
        c.put(15 + i, 5 + (i // 3), BARK[2])
    c.put(13, 8, BARK[1])
    c.put(13, 9, BARK[1])
    c.put(13, 10, BARK[1])
    # wheel
    c.blob(4.5, 9.0, 2.8, 2.8, IRON + [IRON[2]], seed=9)
    c.put(4, 9, BARK[2])
    return c.ink()


def signpost() -> Image.Image:
    c = Cell(13, 20)
    for y in range(2, 19):
        c.put(6, y, BARK[3])
        c.put(7, y, BARK[1])
    c.put(6, 1, BARK[4])
    # two arrow boards
    for (y, left) in ((4, False), (9, True)):
        xs = range(1, 10) if left else range(3, 12)
        for x in xs:
            for yy in (y, y + 1, y + 2):
                c.put(x, yy, LINEN[2] if yy == y else LINEN[1])
        tip = 0 if left else 12
        c.put(tip, y + 1, LINEN[1])
        for x in list(xs)[1:-1:2]:
            c.put(x, y + 1, BARK[1])
    return c.ink()


def cat() -> Image.Image:
    c = Cell(10, 9)
    c.blob(4.5, 5.8, 3.4, 2.9, GINGER, seed=10)   # body
    c.blob(6.5, 3.2, 2.2, 2.0, GINGER, seed=11)   # head
    for x, t in ((5, 3), (8, 1)):  # ears
        c.put(x, 0, GINGER[t])
        c.put(x, 1, GINGER[t])
    c.put(6, 1, GINGER[2])
    c.put(7, 1, GINGER[2])
    c.put(6, 3, INK)
    c.put(7, 3, INK)
    for x in range(1, 4):
        c.put(x, 8 - (x == 1), GINGER[1])  # tail
    c.put(3, 5, GINGER[0])
    c.put(4, 6, GINGER[0])
    return c.ink()


def chicken(ramp) -> Image.Image:
    c = Cell(9, 8)
    c.blob(4, 4.6, 3.2, 2.3, ramp, seed=12)
    c.blob(6.4, 2.6, 1.5, 1.6, ramp, seed=13)
    c.put(6, 0, RED[1])
    c.put(7, 1, RED[2])
    c.put(8, 3, YELLOW[1])
    c.put(6, 2, INK)
    c.put(1, 3, ramp[1])
    for x in (3, 5):
        c.put(x, 7, YELLOW[0])
    return c.ink()


def bird() -> Image.Image:
    c = Cell(6, 5)
    c.rect(1, 2, 3, 2, BLUE_CLOTH[2])
    c.put(1, 2, BLUE_CLOTH[3])
    c.put(3, 1, BLUE_CLOTH[2])
    c.put(4, 1, YELLOW[1])
    c.put(2, 4, OCHRE_CLOTH[0])
    c.put(0, 3, BLUE_CLOTH[1])
    return c.ink()


def hay_bale() -> Image.Image:
    c = Cell(14, 10)
    c.box(1, 2, 12, 7, HAY)
    for x in range(1, 13):
        c.put(x, 1, HAY[2])
        if x % 3 == 0:
            c.put(x, 4, HAY[0])
            c.put(x - 1, 6, HAY[0])
    for y in range(2, 9):
        c.put(5, y, BARK[1])
        c.put(9, y, BARK[1])
    return c.ink()


PIECES = [
    ("flowerbed", flowerbed),
    ("flowerStrip", flower_strip),
    ("wellFlowers", well_flowers),
    ("pots", pots),
    ("bush", bush),
    ("bushRound", bush_round),
    ("tuft", tuft),
    ("tuftFlower", tuft_flower),
    ("barrel", barrel),
    ("sacks", sacks),
    ("crate", crate),
    ("fence", fence),
    ("wheelbarrow", wheelbarrow),
    ("signpost", signpost),
    ("cat", cat),
    ("hen", lambda: chicken(WHITE)),
    ("henBrown", lambda: chicken(GINGER)),
    ("bird", bird),
    ("hay", hay_bale),
]


def decor_sheet() -> tuple[Image.Image, list[tuple[str, int, int, int, int]]]:
    cells = [(name, fn()) for name, fn in PIECES]
    w = sum(im.width + 1 for _, im in cells)
    h = max(im.height for _, im in cells)
    sheet = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    rects = []
    x = 0
    for name, im in cells:
        y = h - im.height
        sheet.paste(im, (x, y))
        rects.append((name, x, y, im.width, im.height))
        x += im.width + 1
    return sheet, rects


if __name__ == "__main__":
    sheet, rects = decor_sheet()
    for r in rects:
        print("  static const {} = Rect.fromLTWH({}, {}, {}, {});".format(*r))
    big = Image.new("RGBA", (sheet.width * 6, sheet.height * 6), (66, 112, 48, 255))
    big.alpha_composite(sheet.resize(big.size, Image.NEAREST))
    big.save("/tmp/decor6.png")
