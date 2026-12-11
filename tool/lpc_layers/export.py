#!/usr/bin/env python3
"""Export LPC hero gear as per-slot layer strips for runtime baking.

Each gear look (helm, chest, legs, boots, bracers, pauldrons, cape, sword,
shield, plus the body itself) becomes one or more *parts*. A part is one
ULPC sheet in one material, already recoloured to the Idle Party ramps, laid
out as a strip with one cell per output frame of the warrior clip set. The
game stacks the parts a hero wears, then adds the outline, rim light,
palette snap and frame effects (lib/visual/lpc/lpc_layer_bake.dart). The
same steps run here in `compose()`, and `--check` proves that stacking the
tier recipes gives exactly the shipped tier frames.

    python3 tool/lpc_layers/export.py            # write strips + manifest
    python3 tool/lpc_layers/export.py --check    # pixel-compare to tier frames

    python3 tool/lpc_layers/export.py --family rogue    # rogue / healer

Output: assets/custom/char/<family>/lpc/layers/<part>.png + layers.json

The warrior variants live in this file. Other families (rogue, healer) are
`family_<name>.py` modules next to it; each returns the same config shape
from `config(export_module)`.
"""
from __future__ import annotations

import argparse
import importlib
import json
import os
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
PROTO = ROOT / "tool/lpc_warrior/prototype"
os.environ.setdefault("LPC_SPRITESHEETS", str(ROOT / "tool/lpc_warrior/vendor/ulpc/spritesheets"))
sys.path.insert(0, str(PROTO))
import lpclib  # noqa: E402
import restyle  # noqa: E402
import build as proto  # noqa: E402

OUT = ROOT / "assets/custom/char/warrior/lpc/layers"
SHIPPED = ROOT / "assets/custom/char/warrior/lpc/frames"


def _shipped_palette():
    """The palette the shipped tier frames were snapped to.

    The prototype snapped to the colours of a baked warrior that is not in
    this repo. Every colour it picked for the none/low tiers is in those
    frames, so their colour set gives the same nearest-colour answers.
    Frames with a flash or a spark are skipped (those colours come after the
    snap). High tier frames were brightened afterwards and are skipped too.
    """
    cols = set()
    for f in sorted(SHIPPED.glob("*.png")):
        name = f.stem
        if name.startswith("high_") or name.endswith("hurt_0") or "parry_2" in name:
            continue
        for p in Image.open(f).convert("RGBA").get_flattened_data():
            if p[3]:
                cols.add(p[:3])
    return sorted(cols)


_PALETTE = []
restyle.game_palette = lambda: _PALETTE


def set_palette(cols):
    _PALETTE[:] = sorted(set(map(tuple, cols)))


def ramp_palette(materials):
    """Palette for a family without shipped frames: its ramps + outline."""
    cols = {restyle.OUTLINE}
    for m in materials:
        cols.update(restyle.RAMPS[m])
        sub = restyle.SUB_WARM.get(m)
        if sub:
            cols.update(restyle.RAMPS[sub])
    return sorted(cols)

# --------------------------------------------------------------------------
# Parts. A variant is a list of parts; each part: (z, material, kind, sheet).
# `sheet(anim)` returns (rel, cell) or None. Insertion order breaks z ties the
# same way lpclib.items_for does, so the order below matters.
# --------------------------------------------------------------------------


def _s(tpl, cell=64, fallback_walk=False):
    def f(a):
        rel = tpl.format(a=a)
        if lpclib.load(rel) is not None:
            return rel, cell, a
        if fallback_walk:
            rel = tpl.format(a="walk")
            if lpclib.load(rel) is not None:
                return rel, cell, "walk"
        return None
    return f


def _sword_part(side, metal, slash):
    """Arming sword: the slash clip uses its own 128 px sheet at another z."""
    def f(a):
        if (a == "slash") != slash:
            return None
        if slash:
            rel = f"weapon/sword/arming/attack_slash/{side}/{metal}.png"
            return (rel, 128, a) if lpclib.load(rel) is not None else None
        rel = f"weapon/sword/arming/universal/{side}/{a}/{metal}.png"
        return (rel, 64, a) if lpclib.load(rel) is not None else None
    return f


def _cell_cut(cell):
    """Paste offset of a `cell` px LPC cell on the 128 canvas (body centred)."""
    return (128 - cell) // 2


def _sword(mat, metal):
    return [(8, mat, "weapon", _sword_part("bg", metal, True)),
            (9, mat, "weapon", _sword_part("bg", metal, False)),
            (140, mat, "weapon", _sword_part("fg", metal, False)),
            (150, mat, "weapon", _sword_part("fg", metal, True))]


# order index is assigned from this list (global insertion order)
VARIANTS: dict[str, list[tuple[int, str, str, object]]] = {
    # always worn
    "body": [(10, "skin", "body", _s("body/bodies/male/{a}.png"))],
    "head": [(100, "skin", "body", _s("head/heads/human/male/{a}.png"))],
    "beard": [(110, "hair", "body", _s("beards/beard/medium/{a}.png"))],
    # legs
    "legs_cloth": [(20, "cloth_dark", "body", _s("legs/pants/male/{a}.png"))],
    "legs_metal": [(20, "metal", "body", _s("legs/pants/male/{a}.png"))],
    "legs_metal_dull": [(20, "metal_dull", "body", _s("legs/pants/male/{a}.png"))],
    "legs_leather": [(20, "leather_dark", "body", _s("legs/pants/male/{a}.png"))],
    # feet
    "shoes": [(15, "leather_dark", "body", _s("feet/shoes/basic/male/{a}.png"))],
    "boots_low": [(25, "leather_dark", "body", _s("feet/boots/basic/male/{a}.png"))],
    "boots_high": [(15, "leather_dark", "body", _s("feet/boots/basic/male/{a}.png"))],
    "boots_plate": [(25, "metal", "body", _s("feet/armour/plate/male/{a}.png"))],
    # shirt under everything
    "shirt": [(35, "cloth_light", "body", _s("torso/clothes/longsleeve/longsleeve/male/{a}.png"))],
    # chest
    "chest_leather": [(60, "leather", "body", _s("torso/armour/leather/male/{a}.png"))],
    "chest_metal": [(60, "metal", "body", _s("torso/armour/leather/male/{a}.png"))],
    "chest_mail": [(60, "metal_dull", "body", _s("torso/armour/leather/male/{a}.png"))],
    "chest_tabard": [(55, "shield_mark", "body", _s("torso/jacket/tabard/male/{a}/white.png", fallback_walk=True))],
    # wrists / hands
    "bracers_leather": [(70, "leather_dark", "body", _s("arms/bracers/male/{a}.png"))],
    "bracers_metal": [(70, "metal", "body", _s("arms/bracers/male/{a}.png"))],
    # shoulders
    "pauldrons_metal": [(62, "metal", "body", _s("shoulders/pauldrons/male/{a}.png"))],
    "pauldrons_gold": [(62, "gold", "body", _s("shoulders/pauldrons/male/{a}.png"))],
    # hair (under helms)
    "hair": [(120, "hair", "body", _s("hair/plain/adult/{a}.png"))],
    # helms
    "helm_nasal": [(130, "metal_dull", "body", _s("hat/helmet/nasal/adult/{a}.png"))],
    "helm_maximus": [(130, "metal", "body", _s("hat/helmet/maximus/adult/{a}.png"))],
    "helm_norman": [(130, "metal_dull", "body", _s("hat/helmet/norman/adult/{a}.png"))],
    "helm_spangen": [(130, "gold", "body", _s("hat/helmet/spangenhelm/adult/{a}.png"))],
    "helm_hood": [(130, "cloth_dark", "body", _s("hat/cloth/hood/adult/{a}.png"))],
    # cape
    "cape": [(3, "shield_mark", "body", _s("cape/solid/bg/{a}.png")),
             (85, "shield_mark", "body", _s("cape/solid/fg/{a}.png"))],
    "cape_trim": [(90, "gold", "body", _s("cape/trim/{a}.png"))],
    # swords
    "sword_iron": _sword("blade", "iron"),
    "sword_steel": _sword("blade", "steel"),
    "sword_gold": _sword("gold", "gold"),
    # shields
    "shield_wood": [(4, "wood", "shield", _s("shield/heater/revised/wood/bg/{a}.png")),
                    (110, "wood", "shield", _s("shield/heater/revised/wood/fg/{a}.png")),
                    (6, "metal_dull", "shield", _s("shield/heater/revised/trim/bg/{a}.png")),
                    (115, "metal_dull", "shield", _s("shield/heater/revised/trim/fg/{a}.png"))],
    "shield_paint": [(4, "shield_paint", "shield", _s("shield/heater/revised/paint/bg/{a}.png")),
                     (110, "shield_paint", "shield", _s("shield/heater/revised/paint/fg/{a}.png")),
                     (5, "shield_mark", "shield", _s("shield/heater/revised/pattern/cross/bg/{a}.png")),
                     (112, "shield_mark", "shield", _s("shield/heater/revised/pattern/cross/fg/{a}.png")),
                     (6, "gold", "shield", _s("shield/heater/revised/trim/bg/{a}.png")),
                     (115, "gold", "shield", _s("shield/heater/revised/trim/fg/{a}.png"))],
}

# Tier recipes = the shipped prototype tiers (lpclib.items_for), for --check.
TIER_RECIPES = {
    "none": ["body", "shoes", "legs_cloth", "shirt", "head", "beard", "hair"],
    "low": ["body", "legs_cloth", "boots_low", "shirt", "chest_leather", "bracers_leather",
            "head", "beard", "hair", "helm_nasal", "sword_iron", "shield_wood"],
    "high": ["body", "boots_high", "legs_metal", "shirt", "chest_metal", "pauldrons_metal",
             "bracers_metal", "head", "beard", "helm_maximus", "sword_steel", "shield_paint"],
}

# --------------------------------------------------------------------------
# Output frames: the warrior clips, armed and unarmed block/parry.
# --------------------------------------------------------------------------


def frame_specs():
    armed = proto.anims("low")
    unarmed = proto.anims("none")
    frames, stems = [], {}
    order = [("idle", armed), ("walk", armed), ("attack", armed), ("dodge", armed),
             ("hurt", armed), ("death", armed), ("block", armed), ("parry", armed),
             ("block_unarmed", unarmed), ("parry_unarmed", unarmed)]
    for stem, src in order:
        seq = src[stem.replace("_unarmed", "")]
        stems[stem] = []
        for spec, _ms in seq:
            stems[stem].append(len(frames))
            frames.append(spec)
    return frames, stems


def _shift(im, dx, dy):
    o = Image.new("RGBA", im.size, (0, 0, 0, 0))
    o.paste(im, (dx, dy), im)
    return o


def part_layer(part, spec):
    """128x128 recoloured layer of one part for one output frame, or None."""
    z, mat, kind, sheet = part
    anim, frame, dx, dy = spec["anim"], spec["frame"], 0, 0
    if kind == "weapon" and "weapon_from" in spec:
        anim, frame, dx, dy = spec["weapon_from"]
    if kind == "shield" and "shield" in spec:
        dx, dy = spec["shield"]
    got = sheet(anim)
    if got is None:
        return None
    rel, cell, used_anim = got
    if used_anim != anim:
        frame = 0
    im = lpclib.cell_of(lpclib.load(rel), cell, lpclib.ROW[proto.DIR], frame)
    im = restyle.recolor_layer(im, mat, rel)
    lay = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    off = _cell_cut(cell)
    if off < 0:  # oversize (192 px) weapon cells: keep the centre 128
        im = im.crop((-off, -off, -off + 128, -off + 128))
        off = 0
    lay.alpha_composite(im, (off, off))
    if dx or dy:
        lay = _shift(lay, dx, dy)
    return lay


def all_parts(variants=None):
    out = []
    for vid, parts in (variants or VARIANTS).items():
        for i, p in enumerate(parts):
            out.append((f"{vid}.{i}", vid, p))
    return out


def compose(part_ids, layers_by_part, frames, fi, order_of):
    """Reference baker: identical steps to the Dart LpcLayerBake."""
    spec = frames[fi]
    raised = "shield" in spec
    stack = []
    for pid in part_ids:
        z, kind = order_of[pid][1], order_of[pid][2]
        im = layers_by_part[pid][fi]
        if im is None:
            continue
        zz = z + 200 if (raised and kind == "shield" and z > 50) else z
        # weapon_from re-appends weapon layers after the rest (proto.render)
        tail = 1 if (kind == "weapon" and "weapon_from" in spec) else 0
        stack.append((zz, tail, order_of[pid][0], im))
    stack.sort(key=lambda t: (t[0], t[1], t[2]))
    can = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    for *_k, im in stack:
        can.alpha_composite(im)
    return finish(can, spec)


def finish(can, spec):
    lean = spec.get("lean", 0)
    if lean:
        bb = can.getbbox()
        if bb:
            out = Image.new("RGBA", can.size, (0, 0, 0, 0))
            hip = bb[1] + int((bb[3] - bb[1]) * 0.55)
            for y in range(128):
                s = 0 if y >= hip else int(round(lean * (hip - y) / max(1, hip - bb[1])))
                out.paste(can.crop((0, y, 128, y + 1)), (s, y))
            can = out
    can = restyle.outline_and_light(can)
    can = restyle.quantize_to_game(can)
    can = _shift(can, spec.get("dx", 0), spec.get("dy", 0))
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
        g.putalpha(g.getchannel("A").point(lambda v: v * 0.35))
        base = Image.new("RGBA", can.size, (0, 0, 0, 0))
        base.alpha_composite(_shift(g, -spec.get("dx", 0) + spec.get("ghost_dx", 0), 0))
        base.alpha_composite(can)
        can = base
    if fx == "spark":
        d = ImageDraw.Draw(can)
        sx, sy = spec.get("spark_at", (52, 66))
        for (ax, ay, bx, by) in ((-4, 0, 4, 0), (0, -4, 0, 4), (-3, -3, 3, 3), (-3, 3, 3, -3)):
            d.line((sx + ax, sy + ay, sx + bx, sy + by), fill=(255, 240, 200, 255))
        d.point((sx, sy), fill=(255, 255, 255, 255))
    return can


def build_layers(frames, variants=None):
    parts = all_parts(variants)
    layers = {}
    order_of = {}
    for idx, (pid, _vid, p) in enumerate(parts):
        order_of[pid] = (idx, p[0], p[2], p[1])
        layers[pid] = [part_layer(p, spec) for spec in frames]
    return parts, layers, order_of


def check(frames, stems, parts, layers, order_of):
    bad = 0
    total = 0
    by_vid = {}
    for pid, vid, _p in parts:
        by_vid.setdefault(vid, []).append(pid)
    for tier, recipe in TIER_RECIPES.items():
        pids = [pid for v in recipe for pid in by_vid[v]]
        for stem, idxs in stems.items():
            if stem.endswith("_unarmed") and tier != "none":
                continue
            if tier == "none" and stem in ("block", "parry"):
                continue
            ship_stem = stem.replace("_unarmed", "")
            for k, fi in enumerate(idxs):
                got = compose(pids, layers, frames, fi, order_of)
                want = proto.render(tier, frames[fi])
                total += 1
                if got.tobytes() != want.tobytes():
                    # compare visible pixels only (alpha 0 rgb may differ)
                    a = [p if p[3] else (0, 0, 0, 0) for p in got.get_flattened_data()]
                    b = [p if p[3] else (0, 0, 0, 0) for p in want.get_flattened_data()]
                    if a != b:
                        bad += 1
                        n = sum(1 for x, y in zip(a, b) if x != y)
                        print(f"MISMATCH {tier} {ship_stem} {k}: {n} px")
    print(f"checked {total} frames, {bad} mismatches")
    return bad == 0


def export(frames, stems, parts, layers, order_of, fam=None):
    fam = fam or warrior_config()
    out_dir = fam["out"]
    out_dir.mkdir(parents=True, exist_ok=True)
    for f in out_dir.glob("*.png"):
        f.unlink()
    manifest_parts = []
    for pid, vid, p in parts:
        ims = layers[pid]
        boxes = [im.getbbox() for im in ims if im is not None]
        boxes = [b for b in boxes if b]
        if not boxes:
            continue
        x0 = min(b[0] for b in boxes); y0 = min(b[1] for b in boxes)
        x1 = max(b[2] for b in boxes); y1 = max(b[3] for b in boxes)
        w, h = x1 - x0, y1 - y0
        strip = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
        present = []
        for fi, im in enumerate(ims):
            if im is None or not im.getbbox():
                present.append(0)
                continue
            present.append(1)
            strip.alpha_composite(im.crop((x0, y0, x1, y1)), (fi * w, 0))
        name = pid.replace(".", "_")
        strip.save(out_dir / f"{name}.png", optimize=True)
        idx, z, kind, mat = order_of[pid]
        manifest_parts.append(dict(id=pid, variant=vid, file=f"{name}.png", z=z, order=idx,
                                   kind=kind, x=x0, y=y0, w=w, h=h, present=present,
                                   sheet=_sheet_key(p)))
    frames_out = []
    for spec in frames:
        frames_out.append({k: v for k, v in dict(
            dx=spec.get("dx", 0), dy=spec.get("dy", 0), lean=spec.get("lean", 0),
            fx=spec.get("fx"), ghost_dx=spec.get("ghost_dx", 0),
            spark=list(spec.get("spark_at", (52, 66))) if spec.get("fx") == "spark" else None,
            raise_shield="shield" in spec,
            weapon_tail="weapon_from" in spec,
        ).items() if v not in (None, 0, False)})
    manifest = dict(
        version=1,
        cell=128,
        outline=list(restyle.OUTLINE),
        palette=[list(c) for c in restyle.game_palette()],
        stems=stems,
        frames=frames_out,
        parts=manifest_parts,
        tiers=fam["tiers"],
    )
    if fam.get("stem_overrides"):
        manifest["stem_overrides"] = fam["stem_overrides"]
    (out_dir / "layers.json").write_text(json.dumps(manifest, separators=(",", ":")), encoding="utf-8")
    size = sum(f.stat().st_size for f in out_dir.iterdir())
    print(f"wrote {len(manifest_parts)} parts, {len(frames)} frames, {size // 1024} KB to {out_dir}")


def _sheet_key(part):
    sheet = part[3]
    for a in ("walk", "idle", "slash", "hurt", "thrust", "shoot", "spellcast"):
        got = sheet(a)
        if got:
            return got[0]
    return ""


def warrior_config():
    return dict(out=OUT, variants=VARIANTS, frame_specs=frame_specs,
                palette=_shipped_palette, tiers=TIER_RECIPES,
                fixture_looks=FIXTURE_LOOKS, stem_overrides={})


def load_family(name):
    if name == "warrior":
        return warrior_config()
    sys.path.insert(0, str(Path(__file__).parent))
    return importlib.import_module(f"family_{name}").config(sys.modules[__name__])


def preview(fam, frames, stems, parts, layers, order_of, path, scale=2):
    """Contact sheet: one row per look in fixture_looks, every frame."""
    by_vid = {}
    for pid, vid, _p in parts:
        by_vid.setdefault(vid, []).append(pid)
    looks = fam["fixture_looks"]
    s = 128 * scale
    sheet = Image.new("RGBA", (s * len(frames), s * len(looks)), (58, 48, 40, 255))
    for r, (look, recipe) in enumerate(looks.items()):
        pids = [pid for v in recipe for pid in by_vid[v]]
        for fi in range(len(frames)):
            im = compose(pids, layers, frames, fi, order_of)
            sheet.alpha_composite(im.resize((s, s), Image.NEAREST), (fi * s, r * s))
    sheet.save(path)
    print(f"wrote preview {path}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--family", default="warrior")
    ap.add_argument("--preview", default=None, help="write a contact sheet PNG here")
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--fixtures", default=None,
                    help="write reference frames for the Dart bake test here")
    args = ap.parse_args()
    if not lpclib.SS.is_dir():
        raise SystemExit(f"Missing ULPC spritesheets at {lpclib.SS}")
    fam = load_family(args.family)
    set_palette(fam["palette"]())
    frames, stems = fam["frame_specs"]()
    parts, layers, order_of = build_layers(frames, fam["variants"])
    install = fam.get("install_off_hand")
    if install:
        parts, layers, order_of = install(parts, layers, order_of)
    if args.preview:
        preview(fam, frames, stems, parts, layers, order_of, Path(args.preview))
        return
    if args.check:
        if args.family != "warrior":
            raise SystemExit("--check compares to shipped warrior tier frames only")
        sys.exit(0 if check(frames, stems, parts, layers, order_of) else 1)
    if args.fixtures:
        write_fixtures(Path(args.fixtures), frames, stems, parts, layers, order_of)
        return
    export(frames, stems, parts, layers, order_of, fam)
    if args.family == "healer":
        # Spellcast frames stay. The mace has no spellcast pose, so seat the
        # ready mace into the raised fist after the strips are written.
        sys.path.insert(0, str(Path(__file__).resolve().parent))
        import seat_healer_mace_grip
        seat_healer_mace_grip.seat_shipped(fam["out"])


FIXTURE_LOOKS = {
    "low": TIER_RECIPES["low"],
    "high": TIER_RECIPES["high"],
    "mixed": ["body", "boots_plate", "legs_leather", "shirt", "chest_tabard", "pauldrons_gold",
              "bracers_leather", "head", "beard", "helm_spangen", "cape", "cape_trim",
              "sword_gold", "shield_paint"],
}


def write_fixtures(out, frames, stems, parts, layers, order_of):
    """One frame per effect: plain, lean+ghost, flash, spark, raised shield."""
    out.mkdir(parents=True, exist_ok=True)
    by_vid = {}
    for pid, vid, _p in parts:
        by_vid.setdefault(vid, []).append(pid)
    picks = {"idle": stems["idle"][0], "attack": stems["attack"][3],
             "dodge": stems["dodge"][1], "hurt": stems["hurt"][0],
             "parry": stems["parry"][2], "block": stems["block"][2]}
    for look, recipe in FIXTURE_LOOKS.items():
        pids = [pid for v in recipe for pid in by_vid[v]]
        for name, fi in picks.items():
            compose(pids, layers, frames, fi, order_of).save(out / f"{look}_{name}_{fi}.png")
    (out / "looks.json").write_text(json.dumps(FIXTURE_LOOKS, indent=1), encoding="utf-8")
    print(f"wrote fixtures to {out}")


if __name__ == "__main__":
    main()
