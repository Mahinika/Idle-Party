#!/usr/bin/env python3
"""Emit per-spell Shaman rig clips (not shared hitMage / hitRogue / hitHealer)."""
from __future__ import annotations

import hashlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "lib/visual/rig/rig_ability_clips_shaman.dart"

# abilityId -> preset key
SPELLS: dict[str, str] = {
    # Elemental
    "lightningBolt": "eleBolt",
    "flameShock": "eleFire",
    "lavaBurst": "eleFire",
    "chainLightning": "eleChain",
    "thunderstorm": "eleRain",
    "earthquake": "eleGround",
    "elementalMastery": "eleBuff",
    "earthShock": "eleShock",
    "astralShift": "eleDefend",
    "fireElemental": "eleSummon",
    # Enhancement
    "stormstrike": "enhStrike",
    "lavaLash": "enhStrike",
    "fireNova": "enhNova",
    "magmaTotem": "enhTotem",
    "feralSpirit": "enhSummon",
    "frostShock": "enhPoint",
    "shamanisticRage": "enhBuff",
    "enhancementAstral": "enhDefend",
    "crashLightning": "enhCrash",
    "healingSurge": "enhHeal",
    # Restoration
    "riptide": "restHoT",
    "healingWave": "restWave",
    "chainHeal": "restChain",
    "earthShield": "restShield",
    "healingRain": "restRain",
    "spiritLink": "restLink",
    "natureSwiftness": "restEmergency",
    "healingTideTotem": "restTotem",
    "earthbindTotem": "restTotem",
    "manaTideTotem": "restMana",
}

# preset -> (length, list of key dicts with t, optional rootX/Y, bones)
PRESETS: dict[str, tuple[float, list[dict]]] = {
    "eleBolt": (
        0.65,
        [
            {"t": 0.0},
            {
                "t": 0.38,
                "rootY": -3,
                "bones": {
                    "torso": -4,
                    "head": -2,
                    "upper_l": 22,
                    "fore_l": 12,
                    "upper_r": -48,
                    "fore_r": -24,
                },
            },
            {
                "t": 1.0,
                "rootY": -2,
                "bones": {
                    "torso": -2,
                    "upper_l": 18,
                    "fore_l": 8,
                    "upper_r": -42,
                    "fore_r": -20,
                },
            },
        ],
    ),
    "eleFire": (
        0.7,
        [
            {"t": 0.0},
            {
                "t": 0.32,
                "bones": {"torso": 6, "upper_r": -38, "fore_r": -18, "upper_l": 14},
            },
            {
                "t": 0.55,
                "rootY": 1,
                "bones": {"torso": -10, "upper_r": -52, "fore_r": -28, "head": -4},
            },
            {"t": 1.0},
        ],
    ),
    "eleChain": (
        0.75,
        [
            {"t": 0.0},
            {
                "t": 0.35,
                "bones": {"upper_l": 40, "upper_r": -40, "fore_l": 16, "fore_r": -16},
            },
            {
                "t": 0.6,
                "rootY": -2,
                "bones": {"torso": -6, "upper_l": 28, "upper_r": -28},
            },
            {"t": 1.0},
        ],
    ),
    "eleRain": (
        0.8,
        [
            {"t": 0.0},
            {
                "t": 0.4,
                "rootY": -5,
                "bones": {"torso": -8, "upper_l": 44, "upper_r": -44, "head": -6},
            },
            {
                "t": 0.65,
                "rootY": 3,
                "bones": {"torso": 8, "upper_l": 12, "upper_r": -12},
            },
            {"t": 1.0},
        ],
    ),
    "eleGround": (
        0.85,
        [
            {"t": 0.0},
            {
                "t": 0.35,
                "rootY": 2,
                "bones": {"upper_l": 24, "upper_r": -24, "thigh_l": 12, "thigh_r": -12},
            },
            {
                "t": 0.55,
                "rootY": 6,
                "bones": {"torso": 10, "thigh_l": 18, "thigh_r": -18, "shin_l": -14},
            },
            {"t": 1.0},
        ],
    ),
    "eleBuff": (
        0.75,
        [
            {"t": 0.0},
            {
                "t": 0.45,
                "rootY": -4,
                "bones": {"torso": -8, "upper_l": 46, "upper_r": -46, "head": -6},
            },
            {
                "t": 1.0,
                "rootY": -3,
                "bones": {"upper_l": 38, "upper_r": -38},
            },
        ],
    ),
    "eleShock": (
        0.55,
        [
            {"t": 0.0},
            {
                "t": 0.35,
                "bones": {"torso": 4, "upper_r": -32, "fore_r": -22, "upper_l": 20},
            },
            {"t": 1.0},
        ],
    ),
    "eleDefend": (
        0.9,
        [
            {"t": 0.0},
            {
                "t": 0.4,
                "rootY": 4,
                "bones": {
                    "torso": 8,
                    "upper_l": -36,
                    "fore_l": -22,
                    "upper_r": -36,
                    "fore_r": -22,
                },
            },
            {
                "t": 1.0,
                "rootY": 4,
                "bones": {"upper_l": -32, "upper_r": -32, "fore_l": -18, "fore_r": -18},
            },
        ],
    ),
    "eleSummon": (
        0.8,
        [
            {"t": 0.0},
            {
                "t": 0.4,
                "rootY": -3,
                "bones": {"torso": -6, "upper_l": 36, "upper_r": -36, "fore_l": 20, "fore_r": -20},
            },
            {"t": 1.0},
        ],
    ),
    "enhStrike": (
        0.6,
        [
            {"t": 0.0},
            {
                "t": 0.3,
                "bones": {"torso": 8, "upper_r": 20, "fore_r": -18, "sword": -10},
            },
            {
                "t": 0.5,
                "rootY": 1,
                "bones": {"torso": -12, "upper_r": -16, "fore_r": -6, "sword": -38},
            },
            {"t": 1.0},
        ],
    ),
    "enhNova": (
        0.75,
        [
            {"t": 0.0},
            {
                "t": 0.35,
                "bones": {"upper_l": 38, "upper_r": -38, "torso": -2},
            },
            {
                "t": 0.55,
                "rootY": 4,
                "bones": {"torso": 8, "thigh_l": 10, "thigh_r": -10},
            },
            {"t": 1.0},
        ],
    ),
    "enhTotem": (
        0.7,
        [
            {"t": 0.0},
            {
                "t": 0.4,
                "rootY": 2,
                "bones": {"upper_l": 28, "fore_l": 24, "torso": 4, "thigh_l": 8},
            },
            {"t": 1.0},
        ],
    ),
    "enhSummon": (
        0.85,
        [
            {"t": 0.0},
            {
                "t": 0.4,
                "rootY": -3,
                "bones": {"upper_l": 32, "upper_r": -32, "head": -4},
            },
            {
                "t": 0.7,
                "bones": {"torso": -6, "upper_l": 20, "upper_r": -20},
            },
            {"t": 1.0},
        ],
    ),
    "enhPoint": (
        0.5,
        [
            {"t": 0.0},
            {
                "t": 0.35,
                "bones": {"torso": -4, "upper_r": -40, "fore_r": -20, "upper_l": 8},
            },
            {"t": 1.0},
        ],
    ),
    "enhBuff": (
        0.75,
        [
            {"t": 0.0},
            {
                "t": 0.4,
                "rootY": -2,
                "bones": {"torso": -10, "head": -6, "upper_l": 24, "upper_r": -24, "sword": 8},
            },
            {"t": 1.0},
        ],
    ),
    "enhDefend": (
        0.9,
        [
            {"t": 0.0},
            {
                "t": 0.4,
                "rootY": 3,
                "bones": {"torso": 6, "upper_l": -30, "upper_r": -14, "sword": -6},
            },
            {"t": 1.0},
        ],
    ),
    "enhCrash": (
        0.7,
        [
            {"t": 0.0},
            {
                "t": 0.28,
                "bones": {"torso": 10, "upper_l": 18, "upper_r": 22, "sword": 12},
            },
            {
                "t": 0.5,
                "bones": {"torso": -14, "upper_l": -8, "upper_r": -26, "sword": -44},
            },
            {"t": 1.0},
        ],
    ),
    "enhHeal": (
        0.6,
        [
            {"t": 0.0},
            {
                "t": 0.4,
                "bones": {"torso": 2, "upper_l": -32, "upper_r": 28, "fore_l": -20, "fore_r": 16},
            },
            {"t": 1.0},
        ],
    ),
    "restHoT": (
        0.65,
        [
            {"t": 0.0},
            {
                "t": 0.4,
                "bones": {"torso": 2, "upper_l": -38, "upper_r": 36, "fore_l": -32, "fore_r": 28},
            },
            {"t": 1.0},
        ],
    ),
    "restWave": (
        0.8,
        [
            {"t": 0.0},
            {
                "t": 0.45,
                "rootY": -4,
                "bones": {
                    "torso": -6,
                    "upper_l": -44,
                    "upper_r": 44,
                    "fore_l": -40,
                    "fore_r": 40,
                },
            },
            {"t": 1.0},
        ],
    ),
    "restChain": (
        0.75,
        [
            {"t": 0.0},
            {
                "t": 0.35,
                "bones": {"upper_l": -36, "upper_r": 36, "fore_l": -28, "fore_r": 28},
            },
            {
                "t": 0.6,
                "bones": {"torso": 4, "upper_l": -28, "upper_r": 32},
            },
            {"t": 1.0},
        ],
    ),
    "restShield": (
        0.7,
        [
            {"t": 0.0},
            {
                "t": 0.4,
                "bones": {"torso": 4, "upper_l": -42, "fore_l": -28, "upper_r": 20},
            },
            {"t": 1.0, "bones": {"upper_l": -38, "fore_l": -24}},
        ],
    ),
    "restRain": (
        0.8,
        [
            {"t": 0.0},
            {
                "t": 0.4,
                "rootY": -4,
                "bones": {"upper_l": -40, "upper_r": 40, "head": -4},
            },
            {
                "t": 0.65,
                "rootY": 2,
                "bones": {"torso": 6, "upper_l": -24, "upper_r": 24},
            },
            {"t": 1.0},
        ],
    ),
    "restLink": (
        0.85,
        [
            {"t": 0.0},
            {
                "t": 0.4,
                "bones": {"upper_l": -46, "upper_r": 46, "fore_l": -36, "fore_r": 36, "torso": -4},
            },
            {
                "t": 0.7,
                "rootY": -2,
                "bones": {"head": -6, "upper_l": -38, "upper_r": 38},
            },
            {"t": 1.0},
        ],
    ),
    "restEmergency": (
        0.7,
        [
            {"t": 0.0},
            {
                "t": 0.35,
                "rootY": -3,
                "bones": {"torso": -8, "upper_l": -48, "upper_r": 48, "head": -6},
            },
            {"t": 1.0},
        ],
    ),
    "restTotem": (
        0.75,
        [
            {"t": 0.0},
            {
                "t": 0.4,
                "rootY": 3,
                "bones": {"upper_l": 30, "fore_l": 28, "torso": 6, "thigh_l": 10},
            },
            {"t": 1.0},
        ],
    ),
    "restMana": (
        0.8,
        [
            {"t": 0.0},
            {
                "t": 0.45,
                "rootY": -3,
                "bones": {"upper_l": -34, "upper_r": 34, "fore_l": -26, "fore_r": 26},
            },
            {
                "t": 1.0,
                "rootY": -2,
                "bones": {"upper_l": -30, "upper_r": 30},
            },
        ],
    ),
}


def _jitter(spell: str, bone: str, value: float) -> float:
    digest = hashlib.sha256(f"{spell}:{bone}".encode()).digest()[0]
    return value + (digest % 5) - 2


def _fmt_bones(spell: str, bones: dict[str, float]) -> str:
    parts = [
        f"'{k}': {_jitter(spell, k, v):.0f}" if isinstance(v, int) or v == int(v) else f"'{k}': {_jitter(spell, k, v)}"
        for k, v in sorted(bones.items())
    ]
    return "{" + ", ".join(parts) + "}"


def _fmt_key(spell: str, key: dict) -> str:
    args = [f"{key['t']}"]
    if "rootX" in key:
        args.append(f"rootX: {key['rootX']}")
    if "rootY" in key:
        args.append(f"rootY: {key['rootY']}")
    if "bones" in key:
        args.append(f"bones: {_fmt_bones(spell, key['bones'])}")
    return f"RigKey({', '.join(args)})"


def emit_clip(spell: str, preset_key: str) -> str:
    length, keys = PRESETS[preset_key]
    key_lines = ",\n      ".join(_fmt_key(spell, k) for k in keys)
    return f"""  static const {spell} = RigClip(
    name: '{spell}',
    length: {length},
    keys: [
      {key_lines},
    ],
  );"""


def main() -> None:
    clip_blocks = [emit_clip(spell, preset) for spell, preset in sorted(SPELLS.items())]
    map_entries = ",\n".join(f"    '{spell}': {spell}" for spell in sorted(SPELLS))
    body = f"""// GENERATED by tool/generate_shaman_rig_clips.py — run to refresh.

part of 'rig_ability_clips.dart';

/// Per-spell Shaman casts (Elemental / Enhancement / Restoration).
abstract final class ShamanRigAbilityClips {{
{chr(10).join(clip_blocks)}

  static const Map<String, RigClip> byAbilityName = {{
{map_entries},
  }};

  static RigClip? forName(String? name) => name == null ? null : byAbilityName[name];
}}
"""
    OUT.write_text(body, encoding="utf-8")
    print(f"Wrote {len(SPELLS)} clips to {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()