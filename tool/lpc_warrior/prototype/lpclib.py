"""LPC warrior restyle prototype: layer composition (raw)."""
import os
from pathlib import Path
from PIL import Image

_DEFAULT_SS = "/workspace/lpc-src/ulpc/spritesheets"
SS = Path(os.environ.get("LPC_SPRITESHEETS", _DEFAULT_SS))
ROW = {"back": 0, "left": 1, "front": 2, "right": 3}
_cache = {}

def load(rel):
    if rel not in _cache:
        p = SS / rel
        _cache[rel] = Image.open(p).convert("RGBA") if p.exists() else None
    return _cache[rel]

def first(*rels):
    for r in rels:
        if load(r) is not None:
            return r
    return None

# material tags used by the recolor step
def items_for(tier, anim, metal_sword="steel"):
    """Return list of (z, material, rel_path, cell). anim is an LPC anim name."""
    a = anim
    L = []
    def add(z, mat, rel, cell=64):
        if rel and load(rel) is not None:
            L.append((z, mat, rel, cell))
    add(10, "skin", f"body/bodies/male/{a}.png")
    add(100, "skin", f"head/heads/human/male/{a}.png")
    add(110, "hair", f"beards/beard/medium/{a}.png")
    if tier == "none":
        add(20, "cloth_dark", f"legs/pants/male/{a}.png")
        add(15, "leather_dark", f"feet/shoes/basic/male/{a}.png")
        add(35, "cloth_light", f"torso/clothes/longsleeve/longsleeve/male/{a}.png")
        add(120, "hair", f"hair/plain/adult/{a}.png")
    elif tier == "low":
        add(20, "cloth_dark", f"legs/pants/male/{a}.png")
        add(25, "leather_dark", f"feet/boots/basic/male/{a}.png")
        add(35, "cloth_light", f"torso/clothes/longsleeve/longsleeve/male/{a}.png")
        add(60, "leather", f"torso/armour/leather/male/{a}.png")
        add(70, "leather_dark", f"arms/bracers/male/{a}.png")
        add(120, "hair", f"hair/plain/adult/{a}.png")
        add(130, "metal_dull", f"hat/helmet/nasal/adult/{a}.png")
    elif tier == "high":
        # OGA-BY on host page: medieval fantasy plate + clothes-and-hair boots + lpc-helmets maximus.
        add(20, "metal", f"legs/armour/plate/male/{a}.png")
        add(15, "leather_dark", f"feet/boots/basic/male/{a}.png")
        add(35, "cloth_light", f"torso/clothes/longsleeve/longsleeve/male/{a}.png")
        add(60, "metal", f"torso/armour/plate/male/{a}.png")
        add(70, "metal", f"arms/bracers/male/{a}.png")
        add(62, "metal", f"shoulders/pauldrons/male/{a}.png")
        add(130, "metal", f"hat/helmet/maximus/adult/{a}.png")
    # weapon + shield (low/high)
    if tier in ("low", "high"):
        sm = "iron" if tier == "low" else metal_sword
        if a == "slash":
            add(8, "blade", f"weapon/sword/arming/attack_slash/bg/{sm}.png", 128)
            add(150, "blade", f"weapon/sword/arming/attack_slash/fg/{sm}.png", 128)
        else:
            add(9, "blade", f"weapon/sword/arming/universal/bg/{a}/{sm}.png")
            add(140, "blade", f"weapon/sword/arming/universal/fg/{a}/{sm}.png")
        base = "wood" if tier == "low" else "paint"
        add(4, "wood" if tier == "low" else "shield_paint", f"shield/heater/revised/{base}/bg/{a}.png")
        add(110, "wood" if tier == "low" else "shield_paint", f"shield/heater/revised/{base}/fg/{a}.png")
        if tier == "high":
            add(5, "shield_mark", f"shield/heater/revised/pattern/cross/bg/{a}.png")
            add(112, "shield_mark", f"shield/heater/revised/pattern/cross/fg/{a}.png")
        add(6, "metal_dull" if tier == "low" else "gold", f"shield/heater/revised/trim/bg/{a}.png")
        add(115, "metal_dull" if tier == "low" else "gold", f"shield/heater/revised/trim/fg/{a}.png")
    L.sort(key=lambda t: t[0])
    return L

def nframes(anim):
    im = load(f"body/bodies/male/{anim}.png")
    return im.width // 64

def cell_of(im, cell, row, frame):
    rows = im.height // cell
    r = 0 if rows == 1 else row
    cols = im.width // cell
    frame = min(frame, cols - 1)
    return im.crop((frame * cell, r * cell, frame * cell + cell, r * cell + cell))

def compose(tier, anim, frame, direction="right", recolor=None, layers_out=None, only=None):
    """Compose one frame on a 128x128 canvas (64 cell centred at 32,32)."""
    row = ROW[direction]
    canvas = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    for z, mat, rel, cell in items_for(tier, anim):
        if only and not only(mat, rel):
            continue
        im = cell_of(load(rel), cell, row, frame)
        if recolor:
            im = recolor(im, mat, rel)
        off = 32 if cell == 64 else 0
        layer = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        layer.alpha_composite(im, (off, off))
        if layers_out is not None:
            layers_out.append((mat, rel, layer))
        canvas.alpha_composite(layer)
    return canvas
