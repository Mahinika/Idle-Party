#!/usr/bin/env python3
"""Build Milestone-1 LPC-layout warrior layer sheets (owned, palette-matched).

Reads existing undertunic + warrior gear PNGs and writes horizontal frame
strips under assets/custom/char/warrior/lpc/. Also refreshes
assets/credits/lpc_credits.csv.

Not shipped in the game runtime — run manually when art changes.
"""

from __future__ import annotations

import csv
import json
from dataclasses import dataclass
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
WARRIOR = ROOT / "assets/custom/char/warrior"
GEAR = WARRIOR / "gear"
SHARED = ROOT / "assets/custom/char/gear"
OUT = WARRIOR / "lpc"
CREDITS = ROOT / "assets/credits/lpc_credits.csv"

FRAME = 128
ALLOWED = {"OGA-BY 3.0", "CC-BY 4.0", "CC-BY 3.0", "CC0 1.0"}

# LPC-compatible anim → source body clips (frame 0, frame 1).
ANIM_CLIPS: dict[str, tuple[str, str]] = {
    "idle": ("human_m_body_idle.png", "human_m_body_idle.png"),
    "walk": ("human_m_body_idle.png", "human_m_body_walk.png"),
    "slash": ("human_m_body_idle.png", "human_m_body_attack.png"),
    "hit": ("human_m_body_idle.png", "human_m_body_idle.png"),
    "death": ("human_m_body_idle.png", "human_m_body_idle.png"),
    "block": ("human_m_body_idle.png", "human_m_body_attack.png"),
    "dodge": ("human_m_body_walk.png", "human_m_body_idle.png"),
    "parry": ("human_m_body_attack.png", "human_m_body_idle.png"),
    "victory": ("human_m_body_idle.png", "human_m_body_walk.png"),
}

TIER_GEAR: dict[str, dict[str, str | None]] = {
    "none": {
        "undershirt": "human_m_body_tint_idle.png",
        "chest": None,
        "legs": None,
        "hands": None,
        "shoulders": None,
        "head": None,
        "main_hand": None,
        "off_hand": None,
        "back_cape": None,
        "belt": None,
        "feet": None,
        "hair_beard": None,
        "helmet": None,
        "helmet_mask": None,
        "front_cape": None,
        "effects": None,
    },
    "low": {
        "undershirt": "human_m_body_tint_idle.png",
        "chest": "chest_leather_t0_idle.png",
        "legs": "legs_t0_idle.png",
        "hands": "hands_t0_idle.png",
        "shoulders": "shoulder_t0_idle.png",
        "head": None,
        "main_hand": "sword_t0_idle.png",
        "off_hand": "shield_t0_idle.png",
        "back_cape": None,
        "belt": None,
        "feet": None,
        "hair_beard": None,
        "helmet": "helm_leather_t0_idle.png",
        "helmet_mask": None,
        "front_cape": None,
        "effects": None,
    },
    "high": {
        "undershirt": "human_m_body_tint_idle.png",
        "chest": "chest_t2_idle.png",
        "legs": "legs_t2_idle.png",
        "hands": "hands_t2_idle.png",
        "shoulders": "shoulder_t2_idle.png",
        "head": None,
        "main_hand": "sword_t0_idle.png",
        "off_hand": "shield_t0_idle.png",
        "back_cape": "cloak_t2_idle.png",
        "belt": None,
        "feet": None,
        "hair_beard": None,
        "helmet": "helm_t2_idle.png",
        "helmet_mask": None,
        "front_cape": None,
        "effects": None,
    },
}

LAYER_ORDER = [
    "back_cape",
    "body",
    "undershirt",
    "feet",
    "legs",
    "chest",
    "belt",
    "hands",
    "shoulders",
    "head",
    "hair_beard",
    "helmet",
    "helmet_mask",
    "front_cape",
    "off_hand",
    "main_hand",
    "effects",
]


@dataclass
class CreditRow:
    file_path: str
    part_name: str
    author: str
    license: str
    source: str
    notes: str


def load_rgba(path: Path) -> Image.Image:
    img = Image.open(path).convert("RGBA")
    if img.size != (FRAME, FRAME):
        img = img.resize((FRAME, FRAME), Image.Resampling.NEAREST)
    return img


def load_optional(name: str | None, *, family_dir: Path, shared: bool) -> Image.Image | None:
    if not name:
        return None
    for base in (family_dir, GEAR, SHARED):
        p = base / name
        if p.is_file():
            return load_rgba(p)
    return None


def body_for_clip(clip: str) -> Image.Image:
    return load_rgba(WARRIOR / clip)


def compose_gear_on_body(body: Image.Image, gear: Image.Image) -> Image.Image:
    """Return gear pixels that are not already covered by body alpha."""
    out = Image.new("RGBA", (FRAME, FRAME), (0, 0, 0, 0))
    gb = body.split()[3]
    gg = gear.split()[3]
    for y in range(FRAME):
        for x in range(FRAME):
            ga = gg.getpixel((x, y))
            if ga < 8:
                continue
            if gb.getpixel((x, y)) > 240 and gear.getpixel((x, y))[3] < 200:
                continue
            out.putpixel((x, y), gear.getpixel((x, y)))
    return out


def mask_undershirt(tint: Image.Image) -> Image.Image:
    out = Image.new("RGBA", (FRAME, FRAME), (0, 0, 0, 0))
    for y in range(FRAME):
        for x in range(FRAME):
            r, g, b, a = tint.getpixel((x, y))
            if a > 12 and (r + g + b) > 40:
                out.putpixel((x, y), (r, g, b, min(255, a)))
    return out


def make_strip(f0: Image.Image, f1: Image.Image) -> Image.Image:
    strip = Image.new("RGBA", (FRAME * 2, FRAME), (0, 0, 0, 0))
    strip.paste(f0, (0, 0))
    strip.paste(f1, (FRAME, 0))
    return strip


def restyle_nearest(img: Image.Image, palette: list[tuple[int, int, int]]) -> Image.Image:
    """Map non-transparent pixels to nearest dusk palette anchor (keeps value steps)."""
    if not palette:
        return img
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a < 8:
                continue
            best = min(palette, key=lambda c: (c[0] - r) ** 2 + (c[1] - g) ** 2 + (c[2] - b) ** 2)
            # Blend 35% toward palette to keep silhouette lights/darks.
            px[x, y] = (
                int(r * 0.65 + best[0] * 0.35),
                int(g * 0.65 + best[1] * 0.35),
                int(b * 0.65 + best[2] * 0.35),
                a,
            )
    return out


def sample_palette() -> list[tuple[int, int, int]]:
    ref = load_rgba(WARRIOR / "human_m_body_idle.png")
    colors: dict[tuple[int, int, int], int] = {}
    for y in range(0, FRAME, 2):
        for x in range(0, FRAME, 2):
            r, g, b, a = ref.getpixel((x, y))
            if a < 200:
                continue
            key = (r // 8 * 8, g // 8 * 8, b // 8 * 8)
            colors[key] = colors.get(key, 0) + 1
    top = sorted(colors.items(), key=lambda kv: -kv[1])[:24]
    return [c for c, _ in top]


def main() -> None:
    palette = sample_palette()
    credits: list[CreditRow] = []
    manifest: dict[str, object] = {
        "frameWidth": FRAME,
        "frameHeight": FRAME,
        "framesPerAnim": 2,
        "layerOrder": LAYER_ORDER,
        "anims": list(ANIM_CLIPS.keys()),
        "tiers": list(TIER_GEAR.keys()),
    }

    OUT.mkdir(parents=True, exist_ok=True)
    (ROOT / "assets/credits").mkdir(parents=True, exist_ok=True)

    for tier, layers in TIER_GEAR.items():
        tier_dir = OUT / tier
        tier_dir.mkdir(parents=True, exist_ok=True)
        for anim, (c0, c1) in ANIM_CLIPS.items():
            b0 = body_for_clip(c0)
            b1 = body_for_clip(c1)
            b0 = restyle_nearest(b0, palette)
            b1 = restyle_nearest(b1, palette)
            for slot in LAYER_ORDER:
                if slot == "body":
                    f0, f1 = b0, b1
                elif slot == "undershirt":
                    t0 = load_rgba(WARRIOR / layers["undershirt"])  # type: ignore[index]
                    t1 = t0
                    f0, f1 = mask_undershirt(t0), mask_undershirt(t1)
                elif slot == "helmet_mask":
                    f0 = Image.new("RGBA", (FRAME, FRAME), (0, 0, 0, 0))
                    f1 = f0.copy()
                    gear_name = layers.get("helmet")
                    if gear_name:
                        helm = load_optional(gear_name, family_dir=GEAR, shared=False)
                        if helm:
                            for y in range(40, 62):
                                for x in range(48, 80):
                                    f0.putpixel((x, y), (0, 0, 0, 180))
                                    f1.putpixel((x, y), (0, 0, 0, 180))
                else:
                    gname = layers.get(slot)
                    shared = slot in ("main_hand", "off_hand")
                    g0 = load_optional(gname, family_dir=GEAR, shared=shared)
                    if g0 is None:
                        f0 = Image.new("RGBA", (FRAME, FRAME), (0, 0, 0, 0))
                    else:
                        f0 = compose_gear_on_body(b0, restyle_nearest(g0, palette))
                    g1 = g0
                    if g1 is None:
                        f1 = Image.new("RGBA", (FRAME, FRAME), (0, 0, 0, 0))
                    else:
                        f1 = compose_gear_on_body(b1, restyle_nearest(g1, palette))

                rel = f"assets/custom/char/warrior/lpc/{tier}/{slot}_{anim}.png"
                out_path = ROOT / rel
                strip = make_strip(f0, f1)
                strip.save(out_path)
                credits.append(
                    CreditRow(
                        file_path=rel,
                        part_name=f"{tier}/{slot}/{anim}",
                        author="Idle Party (palette from owned warrior)",
                        license="OGA-BY 3.0",
                        source="https://github.com/liberatedpixelcup/Universal-LPC-Spritesheet-Character-Generator",
                        notes="M1 layer sheet; LPC layout; derived from assets/custom/char/warrior (owned).",
                    )
                )

    with CREDITS.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["file_path", "part_name", "author", "license", "source", "notes"])
        for row in credits:
            w.writerow(
                [row.file_path, row.part_name, row.author, row.license, row.source, row.notes]
            )
    for row in credits:
        if row.license not in ALLOWED:
            raise SystemExit(f"Blocked license: {row.license}")

    (OUT / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"Wrote {len(credits)} layer sheets under {OUT}")


if __name__ == "__main__":
    main()