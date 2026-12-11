"""LPC healer gear layers (see export.py). Robe, hood, mantle, staff, mace.

    python3 tool/lpc_layers/export.py --family healer [--preview out.png]

The classic LPC robe and wizard hat are CC-BY-SA/GPL only, so the robe is a
longsleeve plus the plain skirt (as the LPC mage does). The simple staff is
CC0; the mace is OGA-BY 3.0 and swings on its 192 px slash sheet.
"""
from __future__ import annotations

# Healer ramps (dark -> light), picked from assets/custom/char/healer/_src.
RAMPS = {
    "robe_white": [(98, 88, 74), (140, 128, 108), (180, 170, 150), (212, 204, 186), (236, 230, 214), (250, 246, 234)],
    "healer_hair": [(98, 64, 26), (150, 104, 44), (196, 150, 70), (226, 190, 110), (244, 220, 150)],
    "holy_gold": [(96, 60, 18), (150, 100, 30), (200, 150, 50), (234, 192, 84), (252, 226, 140)],
}


def config(ex):
    import restyle
    restyle.RAMPS.update(RAMPS)
    restyle.SUB_WARM.update({"robe_white": "holy_gold", "holy_gold": "holy_gold"})
    _s = ex._s
    S = ex.proto.S
    load = ex.lpclib.load

    def mace(mat):
        def fg(a):
            if a == "slash":
                return ("weapon/blunt/mace/attack_slash/mace.png", 192, a)
            a2 = a if a in ("walk", "hurt") else "walk"
            return (f"weapon/blunt/mace/{a2}/mace.png", 64, a2)

        def bg(a):
            if a == "slash":
                return ("weapon/blunt/mace/attack_slash/behind/mace.png", 192, a)
            a2 = a if a in ("walk", "hurt") else "walk"
            return (f"weapon/blunt/mace/universal_behind/{a2}/mace.png", 64, a2)
        return [(9, mat, "weapon", bg), (140, mat, "weapon", fg)]

    def staff(mat):
        def side(name, cast):
            def f(a):
                if a == "spellcast" and not cast:
                    return None  # the front half runs across the face
                a2 = a if a in ("walk", "hurt", "spellcast", "thrust") else "walk"
                rel = f"weapon/magic/simple/{name}/{a2}/simple.png"
                return (rel, 64, a2) if load(rel) is not None else None
            return f
        return [(9, mat, "weapon", side("background", True)),
                (140, mat, "weapon", side("foreground", False))]

    variants = {
        "body": [(10, "skin", "body", _s("body/bodies/male/{a}.png"))],
        "head": [(100, "skin", "body", _s("head/heads/human/male/{a}.png"))],
        "hair": [(120, "healer_hair", "body", _s("hair/plain/adult/{a}.png"))],
        "shirt": [(35, "cloth_light", "body", _s("torso/clothes/longsleeve/longsleeve/male/{a}.png"))],
        # legs
        "legs_cloth": [(20, "cloth_dark", "body", _s("legs/pants/male/{a}.png"))],
        "legs_robe": [(20, "robe_white", "body", _s("legs/pants/male/{a}.png"))],
        "legs_leather": [(20, "leather_dark", "body", _s("legs/pants/male/{a}.png"))],
        "legs_mail": [(20, "metal_dull", "body", _s("legs/pants/male/{a}.png"))],
        # feet
        "shoes": [(15, "leather_dark", "body", _s("feet/shoes/basic/male/{a}.png"))],
        "sandals": [(15, "leather", "body", _s("feet/sandals/male/{a}.png", fallback_walk=True))],
        "boots": [(25, "leather_dark", "body", _s("feet/boots/basic/male/{a}.png"))],
        # chest: cloth = white robe (longsleeve + skirt)
        "chest_robe": [(36, "robe_white", "body", _s("torso/clothes/longsleeve/longsleeve/male/{a}.png")),
                       (40, "robe_white", "body", _s("legs/skirts/plain/male/{a}.png"))],
        "chest_leather": [(60, "leather", "body", _s("torso/armour/leather/male/{a}.png"))],
        "chest_mail": [(60, "metal", "body", _s("torso/armour/leather/male/{a}.png"))],
        "tabard": [(55, "robe_white", "body", _s("torso/jacket/tabard/male/{a}/white.png", fallback_walk=True))],
        "belt": [(70, "leather", "body", _s("torso/waist/belt_robe/male/{a}/white.png", fallback_walk=True))],
        "belt_gold": [(70, "holy_gold", "body", _s("torso/waist/belt_robe/male/{a}/white.png", fallback_walk=True))],
        "cuffs": [(70, "holy_gold", "body", _s("arms/wrists/cuffs/male/{a}.png", fallback_walk=True))],
        "bracers_metal": [(70, "metal", "body", _s("arms/bracers/male/{a}.png"))],
        "mantle": [(62, "robe_white", "body", _s("shoulders/mantal/male/{a}.png"))],
        "mantle_gold": [(62, "holy_gold", "body", _s("shoulders/mantal/male/{a}.png"))],
        "amulet": [(75, "holy_gold", "body", _s("neck/amulet/cross/male/{a}/gold_blue.png", fallback_walk=True))],
        # head
        "hood": [(130, "robe_white", "body", _s("hat/cloth/hood/adult/{a}.png"))],
        "hood_gold": [(130, "holy_gold", "body", _s("hat/cloth/hood/adult/{a}.png"))],
        "helm_nasal": [(130, "metal_dull", "body", _s("hat/helmet/nasal/adult/{a}.png"))],
        # cloak
        "cape": [(3, "robe_white", "body", _s("cape/solid/bg/{a}.png")),
                 (85, "robe_white", "body", _s("cape/solid/fg/{a}.png"))],
        "cape_trim": [(90, "holy_gold", "body", _s("cape/trim/{a}.png"))],
        # weapons
        "staff_wood": staff("wood"),
        "staff_gold": staff("holy_gold"),
        "mace_iron": mace("blade"),
        "mace_gold": mace("holy_gold"),
        "shield_wood": ex.VARIANTS["shield_wood"],
        "shield_paint": ex.VARIANTS["shield_paint"],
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
        # heal / smite: the 7-frame spellcast, light on the raise
        clip("attack", [S("spellcast", f, fx="spark", spark_at=(64, 36)) if f in (4, 5)
                        else S("spellcast", f) for f in range(7)])
        # Same spellcast clip as attack. The mace is seated into the raised
        # fist afterwards (seat_healer_mace_grip.py); these frames are not redrawn.
        stems["cast"] = stems["attack"]
        clip("attack_melee", [S("slash", f) for f in range(6)])
        clip("block", [S("thrust", 1, weapon_from=wf), S("thrust", 2, weapon_from=wf, shield=(2, -2)),
                       S("thrust", 3, weapon_from=wf, shield=(4, -4), dy=1),
                       S("thrust", 2, weapon_from=wf, shield=(2, -2)), S("idle", 0)])
        clip("parry", [S("slash", 1), S("slash", 2, dx=-1),
                       S("slash", 2, dx=-2, fx="spark", spark_at=(48, 62)),
                       S("slash", 1, dx=-1), S("idle", 0)])
        clip("dodge", [S("walk", 2, dx=-3, lean=-1, fx="ghost"), S("walk", 3, dx=-7, lean=-2, fx="ghost"),
                       S("walk", 4, dx=-9, lean=-2), S("walk", 6, dx=-5, lean=-1),
                       S("walk", 8, dx=-2), S("idle", 0)])
        clip("hurt", [S("hurt", 0, fx="flash"), S("hurt", 1, dx=1), S("hurt", 0), S("idle", 0)])
        clip("death", [S("hurt", f) for f in range(6)] + [S("hurt", 5)])
        return frames, stems

    materials = {m for parts in variants.values() for _z, m, _k, _s2 in parts}
    root = ex.ROOT / "assets/custom/char/healer/lpc/layers"
    looks = {
        "bare": ["body", "head", "hair", "shirt", "legs_cloth", "shoes"],
        "robe_staff": ["body", "head", "hair", "shirt", "legs_robe", "sandals", "chest_robe",
                       "belt", "mantle", "hood", "staff_wood"],
        "epic_mace": ["body", "head", "hair", "shirt", "legs_robe", "sandals", "chest_robe",
                      "belt_gold", "cuffs", "mantle_gold", "amulet", "hood_gold", "cape",
                      "cape_trim", "mace_gold", "shield_paint"],
        "mail_mace": ["body", "head", "hair", "shirt", "legs_mail", "boots", "chest_mail",
                      "tabard", "bracers_metal", "helm_nasal", "mace_iron", "shield_wood"],
    }
    return dict(out=root, variants=variants, frame_specs=frame_specs,
                palette=lambda: ex.ramp_palette(materials), tiers={},
                fixture_looks=looks,
                stem_overrides={"mace_iron": {"attack": "attack_melee"},
                                "mace_gold": {"attack": "attack_melee"}})
