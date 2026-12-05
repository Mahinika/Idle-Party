"""Deliverables: phone contact sheet, per-tier GIFs, fight-map composite, style comparison."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw
sys.path.insert(0, str(Path(__file__).parent))
from sheets import *

fr = load_frames()
C = (28, 38, 108, 102)  # 80x64 window around the figure (fits slash arc)
SAND = (196, 170, 108, 255)
TIER_NAME = {"none": "None (no gear)", "low": "Low gear", "high": "High gear"}
ANIM_NAME = {"idle": "Idle", "walk": "Walk", "attack": "Attack (slash)", "block": "BLOCK*", "dodge": "DODGE*",
             "parry": "PARRY*", "hurt": "Hurt", "death": "Death"}

def tile(im, scale, bg=(58, 48, 40, 255)):
    c = im.crop(C).resize(((C[2] - C[0]) * scale, (C[3] - C[1]) * scale), Image.NEAREST)
    b = Image.new("RGBA", c.size, bg)
    b.alpha_composite(c)
    return b

# 1. contact sheet: tiers (columns) x animations (rows), key frame, 4x, 1080 wide
def contact_sheet():
    s = 4
    cw, ch = 80 * s, 64 * s
    lab = 120
    head = 150
    W = lab + 3 * cw
    H = head + len(ORDER) * (ch + 8) + 70
    sh = Image.new("RGBA", (W, H), BG)
    d = ImageDraw.Draw(sh)
    d.text((16, 14), "LPC warrior, Idle Party palette", font=font(36, True), fill=FG)
    d.text((16, 62), "Key frame per animation. Gear = swappable layers.", font=font(24), fill=(200, 188, 160, 255))
    for i, t in enumerate(TIERS):
        d.text((lab + i * cw + 12, head - 40), TIER_NAME[t], font=font(26, True), fill=FG)
    y = head
    for a in ORDER:
        d.text((10, y + ch // 2 - 30), ANIM_NAME[a].replace(" (", "\n("), font=font(22, True), fill=FG)
        for i, t in enumerate(TIERS):
            im = fr[(t, a)][KEY[a]][0]
            sh.alpha_composite(tile(im, s), (lab + i * cw, y))
        y += ch + 8
    d.text((16, y + 10), "* composed from existing LPC frames (no new drawing)", font=font(22), fill=(200, 188, 160, 255))
    sh.convert("RGB").save(OUT / "contact_sheet_phone.png")

# 1b. every frame of every animation for all tiers (planting proof), 3x
def all_frames():
    s = 3
    cw, ch = 80 * s, 64 * s
    lab = 150
    maxn = max(len(fr[(t, a)]) for t in TIERS for a in ORDER)
    W = lab + maxn * cw
    H = 70 + len(TIERS) * len(ORDER) * (ch + 4) + len(TIERS) * 50
    sh = Image.new("RGBA", (W, H), BG)
    d = ImageDraw.Draw(sh)
    d.text((14, 16), "Every frame, all tiers. Same LPC frame index for body and every gear layer.", font=font(30, True), fill=FG)
    y = 70
    for t in TIERS:
        d.text((14, y + 8), TIER_NAME[t], font=font(30, True), fill=(240, 170, 90, 255))
        y += 50
        for a in ORDER:
            d.text((10, y + ch // 2 - 14), ANIM_NAME[a], font=font(20, True), fill=FG)
            for i, (im, _) in enumerate(fr[(t, a)]):
                sh.alpha_composite(tile(im, s), (lab + i * cw, y))
            y += ch + 4
    sh.convert("RGB").save(OUT / "all_frames_all_tiers.png")

# 2. GIF per tier: idle-walk-attack-block-dodge-parry (plus hurt) at 5x
def gifs():
    s = 5
    seq = ["idle", "idle", "walk", "attack", "idle", "block", "dodge", "parry", "hurt"]
    for t in TIERS:
        out, dur = [], []
        for a in seq:
            for im, ms in fr[(t, a)]:
                c = im.crop(C).resize((80 * s, 64 * s), Image.NEAREST)
                b = Image.new("RGBA", (80 * s, 64 * s + 56), SAND)
                b.alpha_composite(c, (0, 56))
                dd = ImageDraw.Draw(b)
                dd.rectangle((0, 0, 80 * s, 52), fill=(24, 20, 18, 255))
                dd.text((14, 10), f"{TIER_NAME[t]}  ·  {ANIM_NAME[a].replace('*','').replace(' (slash)','')}", font=font(26, True), fill=FG)
                out.append(b.convert("RGB"))
                dur.append(ms)
        out[0].save(OUT / f"warrior_{t}.gif", save_all=True, append_images=out[1:], duration=dur, loop=0, optimize=False, disposal=1)

def paste_feet(canvas, spr, fx, fy):
    bb = spr.getbbox()
    c = spr.crop(bb)
    canvas.alpha_composite(c, (int(fx - c.width / 2), int(fy - c.height)))

# 3. fight map composite at in-game scale (6x screenshot, LPC 3x == same standing height as current dolls)
def fight_map():
    base = Image.open("/workspace/idleparty/layout-audit/current/fight_a56.png").convert("RGBA")
    Z = 6
    crop = (92, 330, 272, 430)  # 180 x 100 at 1x -> 1080 x 600
    def panel(replace):
        img = base.copy()
        if replace:  # cover the current warrior doll (left) with sand from the same row pattern
            for y in range(366, 406):
                for x in range(143, 172):
                    img.putpixel((x, y), base.getpixel((x - 48 if x - 48 > 92 else x + 96, y)))
        z = img.crop(crop).resize(((crop[2] - crop[0]) * Z, (crop[3] - crop[1]) * Z), Image.NEAREST)
        return z
    A = panel(False)
    # LPC tiers standing left of the current party, feet on the same line as the party
    feet_y = (403 - crop[1]) * Z
    for t, fx in (("none", 104), ("low", 120), ("high", 136)):
        spr = fr[(t, "idle")][0][0]
        spr3 = spr.resize((128 * 3, 128 * 3), Image.NEAREST)
        paste_feet(A, spr3, (fx - crop[0]) * Z, feet_y)
    B = panel(True)
    spr3 = fr[("high", "idle")][0][0].resize((384, 384), Image.NEAREST)
    paste_feet(B, spr3, (157 - crop[0]) * Z, feet_y)
    lab = 64
    sh = Image.new("RGBA", (A.width, lab + A.height + lab + B.height), BG)
    d = ImageDraw.Draw(sh)
    d.text((16, 14), "Left: LPC none/low/high. Right: current party", font=font(28, True), fill=FG)
    sh.alpha_composite(A, (0, lab))
    y = lab + A.height
    d.text((16, y + 14), "LPC high warrior in the warrior's slot", font=font(28, True), fill=FG)
    sh.alpha_composite(B, (0, y + lab))
    sh.convert("RGB").save(OUT / "fight_map_ingame_scale.png")

# 4. style comparison: raw LPC vs restyled vs current baked warrior (same standing height)
def style_compare():
    import build
    raw = build.render("high", build.S("idle", 0), restyled=False)
    rst = fr[("high", "idle")][0][0]
    ours = Image.open("/workspace/idleparty/heroes-proto/assets/custom/hero_proto/warrior/baked/high/idle.png").convert("RGBA")
    items = [("LPC original", raw.crop(raw.getbbox()), 4), ("LPC restyled", rst.crop(rst.getbbox()), 4),
             ("Current baked (high)", ours.crop(ours.getbbox()), 2)]
    W = 1080
    H = 90 + 230 + 60 + 20
    sh = Image.new("RGBA", (W, H), BG)
    d = ImageDraw.Draw(sh)
    d.text((16, 14), "Style check, same standing height", font=font(32, True), fill=FG)
    x = 30
    for name, im, s in items:
        big = im.resize((im.width * s, im.height * s), Image.NEAREST)
        sh.alpha_composite(big, (x + (320 - big.width) // 2, 90 + 220 - big.height))
        d.text((x + 10, 90 + 230), name, font=font(24, True), fill=FG)
        x += 350
    sh.convert("RGB").save(OUT / "style_compare.png")

if __name__ == "__main__":
    contact_sheet(); all_frames(); gifs(); fight_map(); style_compare()
    print("done")
