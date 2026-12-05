"""Build restyled LPC warrior frames, sheets and GIFs. Prototype only."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps
sys.path.insert(0, str(Path(__file__).parent))
import lpclib
from lpclib import items_for, load, cell_of, ROW
import restyle

OUT = Path(__file__).parent
DIR = "front"
TIERS = ["none", "low", "high"]

def layer_img(tier, anim, frame, kind_filter=None, restyled=True):
    """Return list of (z, kind, image128) for given lpc anim/frame."""
    res = []
    for z, mat, rel, cell in items_for(tier, anim):
        kind = "shield" if rel.startswith("shield/") else ("weapon" if rel.startswith("weapon/") else "body")
        if kind_filter and kind not in kind_filter:
            continue
        im = cell_of(load(rel), cell, ROW[DIR], frame)
        if restyled:
            im = restyle.recolor_layer(im, mat, rel)
        lay = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        off = 32 if cell == 64 else 0
        lay.alpha_composite(im, (off, off))
        res.append((z, kind, lay))
    return res

def shift(im, dx, dy):
    o = Image.new("RGBA", im.size, (0, 0, 0, 0))
    o.alpha_composite(im, (0, 0)) if False else o.paste(im, (dx, dy), im)
    return o

def render(tier, spec, restyled=True, finish=True):
    """spec: dict(anim, frame, dx=0, dy=0, shield=(dx,dy), weapon_from=(anim,frame,dx,dy),
    lean=int, fx=None|'flash'|'spark'|'ghost', ghost_dx=int)"""
    layers = layer_img(tier, spec["anim"], spec["frame"], restyled=restyled)
    if "weapon_from" in spec:
        wa, wf, wdx, wdy = spec["weapon_from"]
        layers = [l for l in layers if l[1] != "weapon"]
        layers += [(z, k, shift(im, wdx, wdy)) for z, k, im in layer_img(tier, wa, wf, {"weapon"}, restyled)]
    if "shield" in spec:
        sdx, sdy = spec["shield"]
        layers = [(z, k, shift(im, sdx, sdy) if k == "shield" else im) for z, k, im in layers]
        # raised shield sits in front of the arm
        layers = [((z + 200) if (k == "shield" and z > 50) else z, k, im) for z, k, im in layers]
    layers.sort(key=lambda t: t[0])
    can = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    for _, _, im in layers:
        can.alpha_composite(im)
    lean = spec.get("lean", 0)
    if lean:  # shear: shift rows above the hips
        bb = can.getbbox()
        if bb:
            out = Image.new("RGBA", can.size, (0, 0, 0, 0))
            hip = bb[1] + int((bb[3] - bb[1]) * 0.55)
            for y in range(128):
                s = 0 if y >= hip else int(round(lean * (hip - y) / max(1, hip - bb[1])))
                out.paste(can.crop((0, y, 128, y + 1)), (s, y))
            can = out
    if restyled and finish:
        can = restyle.outline_and_light(can)
        can = restyle.quantize_to_game(can)
    can = shift(can, spec.get("dx", 0), spec.get("dy", 0))
    fx = spec.get("fx")
    if fx == "flash":
        px = can.load()
        for y in range(128):
            for x in range(128):
                p = px[x, y]
                if p[3]:
                    px[x, y] = (min(255, p[0] + 150), min(255, p[1] + 140), min(255, p[2] + 130), 255)
    if fx == "ghost":
        g = can.copy()
        a = g.getchannel("A").point(lambda v: v * 0.35)
        g.putalpha(a)
        base = Image.new("RGBA", can.size, (0, 0, 0, 0))
        base.alpha_composite(shift(g, -spec.get("dx", 0) + spec.get("ghost_dx", 0), 0))
        base.alpha_composite(can)
        can = base
    if fx == "spark":
        d = ImageDraw.Draw(can)
        sx, sy = spec.get("spark_at", (52, 66))
        for (ax, ay, bx, by) in ((-4, 0, 4, 0), (0, -4, 0, 4), (-3, -3, 3, 3), (-3, 3, 3, -3)):
            d.line((sx + ax, sy + ay, sx + bx, sy + by), fill=(255, 240, 200, 255))
        d.point((sx, sy), fill=(255, 255, 255, 255))
    return can

def S(anim, frame, **kw):
    return dict(anim=anim, frame=frame, **kw)

# --- animation definitions (frame spec, ms) ---
def anims(tier):
    armed = tier != "none"
    A = {}
    A["idle"] = [(S("idle", 0), 420), (S("idle", 1), 420)]
    A["walk"] = [(S("walk", f), 90) for f in range(1, 9)]
    A["attack"] = [(S("slash", 0), 90), (S("slash", 1), 80), (S("slash", 2), 60), (S("slash", 3), 60),
                   (S("slash", 4), 90), (S("slash", 5), 140)]
    if armed:
        # BLOCK: thrust body/arms (shield arm pushes out), shield lifted 3px and pulled toward the
        # centre so it covers the chest; sword kept in the lowered walk-stand grip.
        wf = ("walk", 0, 0, 0)
        A["block"] = [(S("thrust", 1, weapon_from=wf), 70), (S("thrust", 2, weapon_from=wf, shield=(2, -2)), 70),
                      (S("thrust", 3, weapon_from=wf, shield=(4, -4), dy=1), 260),
                      (S("thrust", 2, weapon_from=wf, shield=(2, -2)), 80), (S("idle", 0), 120)]
        # PARRY: slash windup -> blade held across the body with a spark -> recover
        A["parry"] = [(S("slash", 1), 70), (S("slash", 2, dx=-1), 60),
                      (S("slash", 2, dx=-2, fx="spark", spark_at=(46, 62)), 160),
                      (S("slash", 1, dx=-1), 90), (S("idle", 0), 120)]
    else:
        A["block"] = [(S("thrust", 1), 70), (S("thrust", 2), 70), (S("thrust", 3, dy=1), 260), (S("thrust", 2), 80), (S("idle", 0), 120)]
        A["parry"] = [(S("slash", 0), 70), (S("slash", 1, dx=-1), 60), (S("slash", 1, dx=-2, fx="spark", spark_at=(54, 58)), 160), (S("slash", 0, dx=-1), 90), (S("idle", 0), 120)]
    # DODGE: sidestep with lean and afterimage, built from walk frames
    A["dodge"] = [(S("walk", 2, dx=-3, lean=-1, fx="ghost"), 60), (S("walk", 3, dx=-7, lean=-2, fx="ghost"), 60),
                  (S("walk", 4, dx=-9, lean=-2), 160), (S("walk", 6, dx=-5, lean=-1), 80), (S("walk", 8, dx=-2), 80), (S("idle", 0), 120)]
    A["hurt"] = [(S("hurt", 0, fx="flash"), 70), (S("hurt", 1, dy=0, dx=1), 120), (S("hurt", 0), 120), (S("idle", 0), 120)]
    A["death"] = [(S("hurt", f), 110) for f in range(6)] + [(S("hurt", 5), 600)]
    return A

ORDER = ["idle", "walk", "attack", "block", "dodge", "parry", "hurt", "death"]
KEY = {"idle": 0, "walk": 2, "attack": 3, "block": 2, "dodge": 2, "parry": 2, "hurt": 1, "death": 6}

def font(sz, bold=False):
    return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf" % ("-Bold" if bold else ""), sz)

BG = (24, 20, 18, 255)
FG = (238, 226, 200, 255)

if __name__ == "__main__":
    frames = {}  # (tier, anim) -> [(img128, ms)]
    for t in TIERS:
        A = anims(t)
        for a in ORDER:
            frames[(t, a)] = [(render(t, s), ms) for s, ms in A[a]]
    # save per-frame PNGs (1x) for reuse
    fdir = OUT / "frames"
    fdir.mkdir(exist_ok=True)
    for (t, a), fl in frames.items():
        for i, (im, _) in enumerate(fl):
            im.save(fdir / f"{t}_{a}_{i}.png")
    import pickle
    pickle.dump({k: [(im.tobytes(), ms) for im, ms in v] for k, v in frames.items()}, open(OUT / "work/frames.pkl", "wb"))
    print("frames ok", len(frames))
