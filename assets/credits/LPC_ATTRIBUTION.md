# LPC warrior paperdoll (Milestone 1)

Shipped art: **restyled Universal LPC** composite frames under
`assets/custom/char/warrior/lpc/frames/` (129 PNGs, 128×128, built from the
owner-approved prototype).

- **Machine-readable credits:** `assets/credits/lpc_credits.csv` — one row per
  shipped frame, with real LPC authors, `licence_chosen` (OGA-BY 3.0 for every
  part used), and source URLs traceable to
  [Universal LPC Spritesheet Character Generator](https://github.com/liberatedpixelcup/Universal-LPC-Spritesheet-Character-Generator).
- **Part-level source:** `tool/lpc_warrior/prototype/credits.csv` (ULPC sheet
  definitions; OGA-BY chosen where multi-licensed).
- **Part list (in-game):** `assets/credits/lpc_parts_credits.csv` — one row per
  shipped LPC layer; shown in SETTINGS → ACCOUNT → **Credits**.
- **High tier kit:** metal recolor of **leather + pauldrons + maximus helm + basic boots +
  pants** (host pages with OGA-BY on page: medieval-fantasy, clothes-and-hair, lpc-helmets,
  lpc-expanded-pants). No ULPC plate sheets (bigbeargames / Napsio). Rebuild:
  `tool/lpc_warrior/rebuild_high_tier.py`.
- **Body + head provenance:** male body and human male head sheets match
  [LPC expanded sit/run/jump (JaidynReiman)](https://opengameart.org/content/lpc-expanded-sit-run-jump-more)
  and the 2025-03-08 OGA-BY fix zip; see `tool/lpc_warrior/vendor/` (gitignored)
  for sha256 notes in the PR artifact report.
- **Rebuild:** copy prototype → `tool/lpc_warrior/import_prototype_frames.sh`,
  then `python3 tool/lpc_warrior/build_shipped_credits.py`. Override sheet root with
  `LPC_SPRITESHEETS=/path/to/ulpc/spritesheets` when running `prototype/build.py`.
## Mage (debug prototype)

Frames: `assets/custom/char/mage/lpc/frames/` (132 PNGs, 128×128), built by
`tool/lpc_mage/build.py` from the same ULPC checkout and restyle code as the
warrior. Parts: male body + human head, plain hair, longsleeve, pants, plain
skirt, robe belt, cloth hood, solid cape + trim, mantal shoulders, simple staff.
Licences: OGA-BY 3.0, except the simple staff (CC0). The classic wizard hat and
robe (CC-BY-SA/GPL only) and the celestial hat (credits bigbeargames/Napsio) are
not used. Rebuild, after any warrior credit rebuild:

```bash
python3 tool/lpc_mage/build.py
python3 tool/lpc_mage/credits.py
```

## Warrior gear layers (debug prototype)

`assets/custom/char/warrior/lpc/layers/` holds one strip per LPC part (body,
helms, chest, legs, boots, bracers, pauldrons, cape, sword, shield) plus
`layers.json`. The game stacks the parts a warrior wears and bakes the fight
sheet at runtime (`lib/visual/lpc/lpc_layer_cache.dart`), so each equipped
slot shows. New parts over the tier frames: tabard, plate boots, norman helm,
spangenhelm (all OGA-BY 3.0). Rebuild:

```bash
python3 tool/lpc_layers/export.py --check   # stacks = tier frames, 0 mismatches
python3 tool/lpc_layers/export.py
python3 tool/lpc_layers/export.py --fixtures test/visual/fixtures/lpc_layers
python3 tool/lpc_layers/credits.py
```

## Rogue and healer gear layers (debug prototype)

`assets/custom/char/rogue/lpc/layers/` and `assets/custom/char/healer/lpc/layers/`
use the same per-slot layer system as the warrior, with their own palettes
and clips. The rogue adds a dagger, a bow with arrow and quiver, a laced
jerkin, folded boots, a leather cap, a tattered cape and a leather belt. The
healer adds a white robe (longsleeve + plain skirt), mantle, cuffs, sandals,
a cross amulet, the simple staff and a mace. All are OGA-BY 3.0 except the
staff and the amulet (CC0). Rebuild:

```bash
python3 tool/lpc_layers/export.py --family rogue    # --preview out.png for a contact sheet
python3 tool/lpc_layers/export.py --family healer
python3 tool/lpc_layers/credits.py --family rogue
python3 tool/lpc_layers/credits.py --family healer
```
