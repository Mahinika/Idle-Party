#!/usr/bin/env python3
"""Emit lib/visual/rig/rig_ability_clips_warlock.dart — owned poses per warlock AbilityId."""
from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "lib/visual/rig/rig_ability_clips_warlock.dart"

# Each tuple: abilityId, length, peak t, bones dict at peak, optional root at peak.
# Bones are mage-body cast poses (no sword); tuned per spec silhouette.
POSES: dict[str, tuple[float, float, dict[str, float], tuple[float, float]]] = {
    # —— Affliction: lean channel, left hand leads ——
    "corruption": (0.62, 0.38, {"torso": -5, "head": -3, "upper_l": 42, "fore_l": 22, "upper_r": -28, "fore_r": -12}, (0, -3)),
    "unstableAffliction": (0.68, 0.4, {"torso": -8, "head": -5, "upper_l": 48, "fore_l": 26, "upper_r": -22, "fore_r": -10}, (-1, -4)),
    "haunt": (0.7, 0.35, {"torso": -10, "head": -8, "upper_l": 38, "fore_l": 18, "upper_r": -34, "fore_r": -16}, (0, -2)),
    "drainLife": (0.75, 0.45, {"torso": 4, "head": 2, "upper_l": 28, "fore_l": 32, "upper_r": 26, "fore_r": 28}, (0, 2)),
    "curseOfAgony": (0.64, 0.42, {"torso": -6, "head": -4, "upper_l": 36, "fore_l": 14, "upper_r": -38, "fore_r": -20}, (0, -3)),
    "seedOfCorruption": (0.8, 0.32, {"torso": 6, "head": 4, "upper_l": 44, "fore_l": 8, "upper_r": -44, "fore_r": -8, "thigh_l": 6, "thigh_r": -6}, (0, 4)),
    "hauntBurst": (0.72, 0.3, {"torso": -12, "head": -6, "upper_l": 52, "fore_l": 20, "upper_r": -18, "fore_r": -8}, (0, -5)),
    "soulburn": (0.85, 0.5, {"torso": 8, "head": 6, "upper_l": -32, "fore_l": -24, "upper_r": -28, "fore_r": -18, "thigh_l": 10, "thigh_r": -10}, (0, 6)),
    "darkSoul": (0.9, 0.45, {"torso": -8, "head": -10, "upper_l": 22, "fore_l": 28, "upper_r": 22, "fore_r": 28}, (0, -6)),
    "howlOfTerror": (0.78, 0.4, {"torso": -14, "head": -12, "upper_l": 34, "fore_l": 6, "upper_r": -34, "fore_r": -6}, (0, -3)),
    # —— Demonology: wider fel channel, stomps ——
    "shadowBolt": (0.58, 0.4, {"torso": -4, "head": -2, "upper_l": 34, "fore_l": 16, "upper_r": -40, "fore_r": -18}, (0, -4)),
    "handOfGuldan": (0.76, 0.35, {"torso": 10, "head": 8, "upper_l": 46, "fore_l": 10, "upper_r": -46, "fore_r": -10, "thigh_l": 12, "thigh_r": -8}, (0, 5)),
    "hellfire": (0.82, 0.38, {"torso": 12, "head": 6, "upper_l": 28, "fore_l": 12, "upper_r": -28, "fore_r": -12, "thigh_l": 16, "thigh_r": -16}, (0, 6)),
    "immolateDemo": (0.64, 0.4, {"torso": -6, "head": -4, "upper_l": 40, "fore_l": 20, "upper_r": -30, "fore_r": -14}, (0, -3)),
    "metamorphosis": (0.95, 0.42, {"torso": -16, "head": -8, "upper_l": 18, "fore_l": 24, "upper_r": 18, "fore_r": 24, "thigh_l": -8, "thigh_r": 8}, (0, -8)),
    "demonCharge": (0.55, 0.28, {"torso": -12, "head": -4, "upper_l": -20, "fore_l": -8, "upper_r": 24, "fore_r": 10, "thigh_l": 22, "shin_l": -18}, (2, 2)),
    "chaosBoltDemo": (0.74, 0.32, {"torso": -10, "head": -6, "upper_l": 44, "fore_l": 18, "upper_r": -20, "fore_r": -6}, (0, -5)),
    "sacrifice": (0.88, 0.48, {"torso": 6, "head": 4, "upper_l": -36, "fore_l": -30, "upper_r": -36, "fore_r": -30}, (0, 5)),
    "callDreadstalkers": (0.92, 0.4, {"torso": -8, "head": -12, "upper_l": 50, "fore_l": 12, "upper_r": -50, "fore_r": -12}, (0, -7)),
    "soulFireDemo": (0.7, 0.3, {"torso": 8, "head": 6, "upper_l": 32, "fore_l": -6, "upper_r": -38, "fore_r": -22}, (0, 4)),
    # —— Destruction: fire punch and overhead rain ——
    "incinerate": (0.56, 0.38, {"torso": -4, "head": -2, "upper_l": 30, "fore_l": 14, "upper_r": -36, "fore_r": -16}, (0, -4)),
    "conflagrate": (0.5, 0.32, {"torso": 6, "head": 4, "upper_l": 22, "fore_l": 20, "upper_r": -28, "fore_r": -24}, (1, 2)),
    "immolateDestro": (0.66, 0.41, {"torso": -7, "head": -5, "upper_l": 38, "fore_l": 18, "upper_r": -32, "fore_r": -14}, (0, -3)),
    "rainOfFire": (0.84, 0.36, {"torso": -6, "head": -10, "upper_l": 52, "fore_l": 8, "upper_r": -52, "fore_r": -8}, (0, -8)),
    "shadowfury": (0.76, 0.34, {"torso": 4, "head": 2, "upper_l": 40, "fore_l": 4, "upper_r": -40, "fore_r": -4, "thigh_l": 10, "thigh_r": -10}, (0, 3)),
    "backdraft": (0.7, 0.44, {"torso": -10, "head": -6, "upper_l": 26, "fore_l": 22, "upper_r": 26, "fore_r": 22}, (0, -4)),
    "chaosBolt": (1.0, 0.5, {"torso": -14, "head": -8, "upper_l": 48, "fore_l": 24, "upper_r": 48, "fore_r": 24}, (0, -6)),
    "shadowWard": (0.86, 0.46, {"torso": 4, "head": 2, "upper_l": -40, "fore_l": -36, "upper_r": 40, "fore_r": 36}, (0, 4)),
    "summonInfernal": (0.98, 0.38, {"torso": 10, "head": 12, "upper_l": 56, "fore_l": 6, "upper_r": -56, "fore_r": -6, "thigh_l": 14, "thigh_r": -14}, (0, 8)),
    "shadowburn": (0.68, 0.33, {"torso": -8, "head": -4, "upper_l": 34, "fore_l": 26, "upper_r": -26, "fore_r": -18}, (0, -4)),
}


def _bones_literal(bones: dict[str, float]) -> str:
    inner = ", ".join(f"'{k}': {v}" for k, v in sorted(bones.items()))
    return f"{{{inner}}}"


def emit_clip(name: str, length: float, peak_t: float, bones: dict, root: tuple[float, float]) -> str:
    rx, ry = root
    b = _bones_literal(bones)
    return f"""  static const {name} = RigClip(
    name: '{name}',
    length: {length},
    keys: [
      RigKey(0.0),
      RigKey({peak_t}, rootX: {rx}, rootY: {ry}, bones: {b}),
      RigKey(1.0, rootX: {rx}, rootY: {ry}, bones: {b}),
    ],
  );
"""


def main() -> None:
    lines = [
        "// GENERATED by tool/generate_warlock_rig_clips.py — warlock-only owned cast poses.",
        "",
        "part of 'rig_ability_clips.dart';",
        "",
        "abstract final class _WarlockRigClips {",
        "  _WarlockRigClips._();",
        "",
    ]
    for name in sorted(POSES.keys()):
        length, peak, bones, root = POSES[name]
        lines.append(emit_clip(name, length, peak, bones, root))
        lines.append("")

    lines.append("  static RigClip? forName(String? name) => switch (name) {")
    for name in sorted(POSES.keys()):
        lines.append(f"    '{name}' => {name},")
    lines.append("    _ => null,")
    lines.append("  };")
    lines.append("}")
    lines.append("")

    OUT.write_text("\n".join(lines), encoding="utf-8")
    print(f"Wrote {OUT} ({len(POSES)} clips)")


if __name__ == "__main__":
    main()