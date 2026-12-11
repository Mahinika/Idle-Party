#!/usr/bin/env python3
"""Add boltStyle to kit abilities that fail ClassAuditCoverage.abilityVfxWired."""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
KITS = ROOT / "lib/models/kits"

# abilityId -> SpellBoltStyle name
BOLT: dict[str, str] = {
    "soulburn": "shadow",
    "mutilate": "poison",
    "rupture": "poison",
    "coldBlood": "poison",
    "cloakOfShadows": "shadow",
    "barkskinBal": "nature",
    "barkskinGuard": "nature",
    "barkskinResto": "nature",
    "survivalInstincts": "nature",
    "survivalInstinctsGuard": "nature",
    "frenziedRegen": "nature",
    "tigersFury": "nature",
    "feignDeath": "arrow",
    "intimidation": "arrow",
    "deterrence": "arrow",
    "rapidFire": "arrow",
    "disengage": "arrow",
    "iceboundFortitude": "frost",
    "frostDkIbf": "frost",
    "unholyIbf": "frost",
    "pillarOfFrost": "frost",
    "vampiricBlood": "shadow",
    "demonCharge": "demon",
    "sacrifice": "demon",
    "backdraft": "fire",
    "shadowWard": "shadow",
    "astralShift": "lightning",
    "enhancementAstral": "lightning",
    "elementalMastery": "lightning",
    "icyVeins": "frost",
    "sacredShield": "holy",
    "desperatePrayer": "holy",
    "divineProtection": "holy",
    "holyShield": "holy",
    "divineShield": "holy",
    "zealotry": "holy",
    "dispersion": "shadow",
    "premeditation": "weapon",
    "preparation": "weapon",
}

MARKER = "boltStyle: SpellBoltStyle."

def patch_file(path: Path) -> int:
    text = path.read_text(encoding="utf-8")
    changed = 0
    for aid, style in BOLT.items():
        pattern = (
            rf"(id: AbilityId\.{aid},\n)"
            rf"((?!.*{MARKER})[\s\S]*?)"
            rf"(gearAffinity: HeroRole\.\w+,\n)"
        )

        def repl(m: re.Match[str], _style=style) -> str:
            return (
                f"{m.group(1)}      boltStyle: SpellBoltStyle.{_style},\n"
                f"{m.group(2)}{m.group(3)}"
            )

        new_text, n = re.subn(pattern, repl, text, count=1)
        if n:
            text = new_text
            changed += n
    if changed:
        path.write_text(text, encoding="utf-8")
    return changed


def main() -> None:
    total = 0
    for path in sorted(KITS.glob("*.dart")):
        if path.name == "warrior.dart":
            continue
        n = patch_file(path)
        if n:
            print(f"{path.name}: {n}")
            total += n
    print(f"patched {total} abilities")


if __name__ == "__main__":
    main()