"""LPC rogue gear layers (see export.py). Hood, cloak, leather, dagger, bow.

    python3 tool/lpc_layers/export.py --family rogue [--preview out.png]

Every sheet here offers OGA-BY 3.0 (or CC0) and none credits bigbeargames or
Napsio; tool/lpc_layers/credits.py refuses the export otherwise.
"""
from __future__ import annotations

from PIL import Image

# Rogue ramps (dark -> light), picked from assets/custom/char/rogue/_src.
RAMPS = {
    "rogue_green": [(14, 30, 22), (22, 46, 33), (31, 63, 44), (43, 84, 57), (61, 108, 72), (86, 134, 92)],
    "rogue_hair": [(16, 13, 17), (25, 21, 26), (34, 29, 34), (48, 40, 46), (66, 56, 64)],
    "bow_wood": [(43, 26, 13), (63, 32, 14), (93, 51, 23), (131, 72, 30), (167, 107, 56)],
}

DAGGER_ANIMS = ("walk", "slash", "thrust", "hurt")

# The dagger stays in the right hand. Sleeves cover the other fist, so that
# skin is lifted back out of the body layer and drawn above the clothes.
# Only the outer columns of the left hand; the torso and the dagger hand stay.
_OFF_HAND_Y0 = 73
_OFF_HAND_Y1 = 83
_OFF_HAND_Z = 96


def _off_hand_frame(body):
    """128×128 off-hand fist copied from the body, or None when that frame has none."""
    if body is None:
        return None
    px = body.load()
    band = [
        (x, y)
        for y in range(_OFF_HAND_Y0, _OFF_HAND_Y1)
        for x in range(body.width)
        if px[x, y][3]
    ]
    if not band:
        return None
    min_x = min(p[0] for p in band)
    if min_x >= 56:
        return None
    keep = [(x, y, px[x, y]) for x, y in band if x <= min_x + 4]
    if len(keep) < 4:
        return None
    out = Image.new("RGBA", body.size, (0, 0, 0, 0))
    dst = out.load()
    for x, y, color in keep:
        dst[x, y] = color
    return out


def install_off_hand(parts, layers, order_of):
    """Append the off-hand fist part. `body.0` must already be in `layers`."""
    frames = [_off_hand_frame(im) for im in layers["body.0"]]
    pid = "off_hand.0"
    idx = len(parts)

    def sheet(_a):
        return ("body/bodies/male/walk.png", 64, "walk")

    parts = list(parts) + [(pid, "off_hand", (_OFF_HAND_Z, "skin", "body", sheet))]
    layers = dict(layers)
    layers[pid] = frames
    order_of = dict(order_of)
    order_of[pid] = (idx, _OFF_HAND_Z, "body", "skin")
    return parts, layers, order_of


def config(ex):
    import restyle
    restyle.RAMPS.update(RAMPS)
    restyle.SUB_WARM.update({"rogue_green": "leather"})
    _s = ex._s
    S = ex.proto.S

    def dagger(mat):
        def fg(a):
            a2 = a if a in DAGGER_ANIMS else "walk"
            rel = f"weapon/sword/dagger/{a2}/dagger.png"
            return (rel, 64, a2) if ex.lpclib.load(rel) is not None else None

        def bg(a):
            a2 = a if a in DAGGER_ANIMS else "walk"
            rel = f"weapon/sword/dagger/behind/{a2}/dagger.png"
            return (rel, 64, a2) if ex.lpclib.load(rel) is not None else None
        return [(9, mat, "weapon", bg), (140, mat, "weapon", fg)]

    def bow(color):
        def part(side):
            def f(a):
                if a == "walk":
                    rel = f"weapon/ranged/bow/normal/walk/{side}/{color}.png"
                    return (rel, 128, a) if ex.lpclib.load(rel) is not None else None
                a2 = a if a in ("shoot", "hurt") else "walk"
                if a2 == "walk":
                    rel = f"weapon/ranged/bow/normal/walk/{side}/{color}.png"
                    return (rel, 128, "walk") if ex.lpclib.load(rel) is not None else None
                rel = f"weapon/ranged/bow/normal/universal/{side}/{a2}/{color}.png"
                return (rel, 64, a2) if ex.lpclib.load(rel) is not None else None
            return f
        return [(-1, "bow_wood", "weapon", part("background")),
                (141, "bow_wood", "weapon", part("foreground"))]

    def arrow(a):
        if a != "shoot":
            return None
        rel = "weapon/ranged/bow/arrow/shoot/arrow.png"
        return (rel, 64, a)

    variants = {
        "body": [(10, "skin", "body", _s("body/bodies/male/{a}.png"))],
        "head": [(100, "skin", "body", _s("head/heads/human/male/{a}.png"))],
        "hair": [(120, "rogue_hair", "body", _s("hair/plain/adult/{a}.png"))],
        "shirt": [(35, "cloth_light", "body", _s("torso/clothes/longsleeve/longsleeve/male/{a}.png"))],
        # legs
        "legs_cloth": [(20, "cloth_dark", "body", _s("legs/pants/male/{a}.png"))],
        "legs_leather": [(20, "leather_dark", "body", _s("legs/pants/male/{a}.png"))],
        "legs_mail": [(20, "metal_dull", "body", _s("legs/pants/male/{a}.png"))],
        # feet
        "shoes": [(15, "leather_dark", "body", _s("feet/shoes/basic/male/{a}.png"))],
        "boots_fold": [(25, "leather", "body", _s("feet/boots/fold/male/{a}.png", fallback_walk=True))],
        "boots_metal": [(25, "metal_dull", "body", _s("feet/boots/basic/male/{a}.png"))],
        # chest: green jerkin over the shirt, leather, mail
        "chest_jerkin": [(55, "rogue_green", "body", _s("torso/clothes/sleeveless/laced/male/{a}/white.png", fallback_walk=True))],
        "chest_leather": [(60, "leather", "body", _s("torso/armour/leather/male/{a}.png"))],
        "chest_mail": [(60, "metal_dull", "body", _s("torso/armour/leather/male/{a}.png"))],
        "belt": [(70, "leather_dark", "body", _s("torso/waist/belt_leather/male/{a}.png", fallback_walk=True))],
        "bracers_leather": [(70, "leather_dark", "body", _s("arms/bracers/male/{a}.png"))],
        "bracers_metal": [(70, "metal_dull", "body", _s("arms/bracers/male/{a}.png"))],
        "pauldrons_metal": [(62, "metal_dull", "body", _s("shoulders/pauldrons/male/{a}.png"))],
        # head
        "hood": [(130, "rogue_green", "body", _s("hat/cloth/hood/adult/{a}.png"))],
        "hood_dark": [(130, "leather_dark", "body", _s("hat/cloth/hood/adult/{a}.png"))],
        "cap": [(130, "leather", "body", _s("hat/cloth/leather_cap/adult/{a}.png", fallback_walk=True))],
        "helm_nasal": [(130, "metal_dull", "body", _s("hat/helmet/nasal/adult/{a}.png"))],
        # cloak
        "cape": [(3, "rogue_green", "body", _s("cape/solid/bg/{a}.png")),
                 (85, "rogue_green", "body", _s("cape/solid/fg/{a}.png"))],
        "cape_tattered": [(3, "rogue_green", "body", _s("cape/tattered/bg/{a}.png")),
                          (85, "rogue_green", "body", _s("cape/tattered/fg/{a}.png"))],
        "cape_trim": [(90, "gold", "body", _s("cape/trim/{a}.png"))],
        "quiver": [(2, "leather", "body", _s("quiver/{a}/quiver.png", fallback_walk=True))],
        # weapons
        "dagger_iron": dagger("blade"),
        "dagger_gold": dagger("gold"),
        "sword_iron": ex._sword("blade", "iron"),
        "sword_steel": ex._sword("blade", "steel"),
        "bow": bow("medium"),
        "arrow": [(150, "blade", "weapon", arrow)],
    }

    def frame_specs():
        frames, stems = [], {}

        def clip(name, seq):
            stems[name] = []
            for spec in seq:
                stems[name].append(len(frames))
                frames.append(spec)

        wf = ("walk", 0, 0, 0)
        clip("idle", [S("idle", 0), S("idle", 1)])
        clip("walk", [S("walk", f) for f in range(1, 9)])
        clip("attack", [S("slash", f) for f in range(6)])
        # draw (1-3), aim and hold (4-8), loose (9-12)
        clip("attack_ranged", [S("shoot", f) for f in (1, 2, 4, 5, 7, 8, 9, 10, 11, 12)])
        # guard: blade drawn in close (thrust arms, weapon kept low)
        clip("block", [S("thrust", 1, weapon_from=wf), S("thrust", 2, weapon_from=wf),
                       S("thrust", 3, weapon_from=wf, dy=1), S("thrust", 2, weapon_from=wf),
                       S("idle", 0)])
        clip("parry", [S("slash", 1), S("slash", 2, dx=-1),
                       S("slash", 2, dx=-2, fx="spark", spark_at=(48, 62)),
                       S("slash", 1, dx=-1), S("idle", 0)])
        # rogues dodge further and twice ghosted
        clip("dodge", [S("walk", 2, dx=-4, lean=-1, fx="ghost"), S("walk", 3, dx=-9, lean=-2, fx="ghost"),
                       S("walk", 4, dx=-12, lean=-2, fx="ghost"), S("walk", 6, dx=-6, lean=-1),
                       S("walk", 8, dx=-2), S("idle", 0)])
        clip("hurt", [S("hurt", 0, fx="flash"), S("hurt", 1, dx=1), S("hurt", 0), S("idle", 0)])
        clip("death", [S("hurt", f) for f in range(6)] + [S("hurt", 5)])
        return frames, stems

    materials = {m for parts in variants.values() for _z, m, _k, _s2 in parts}
    root = ex.ROOT / "assets/custom/char/rogue/lpc/layers"
    looks = {
        "bare": ["body", "off_hand", "head", "hair", "shirt", "legs_cloth", "shoes"],
        "leather_dagger": ["body", "off_hand", "head", "hair", "shirt", "legs_leather", "boots_fold",
                           "chest_leather", "belt", "bracers_leather", "hood", "cape", "dagger_iron"],
        "epic_bow": ["body", "off_hand", "head", "hair", "shirt", "legs_leather", "boots_fold", "chest_jerkin",
                     "belt", "bracers_leather", "hood_dark", "cape_tattered", "cape_trim",
                     "quiver", "bow", "arrow"],
        "mail_sword": ["body", "off_hand", "head", "hair", "shirt", "legs_mail", "boots_metal", "chest_mail",
                       "pauldrons_metal", "bracers_metal", "helm_nasal", "sword_steel"],
    }
    return dict(out=root, variants=variants, frame_specs=frame_specs,
                palette=lambda: ex.ramp_palette(materials), tiers={},
                fixture_looks=looks,
                stem_overrides={"bow": {"attack": "attack_ranged"}},
                install_off_hand=install_off_hand)
