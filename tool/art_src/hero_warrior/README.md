# Innkeeper-style warrior (art proto)

96×112 cells, 1 px warm ink `(32, 22, 18)`, reserved innkeeper palette plus steel / gold / enamel.

The shared body is `body/m_idle.png` (also `frames/m_idle_none.png`): a cream undertunic, never punched for gear. Low and high gear are additive overlays. Sword is on the viewer's right, shield on the left, on every frame.

## Layout

- `body/m_*.png` — posed undertunic (idle, walk_0–3, attack, block, dodge, parry, hit, death, victory).
- `layers/low/` and `layers/high/` — idle-aligned helm, chest, shoulders, cloak (high), legs (high greaves), weapon, shield.
- `layers/pose/` — attack and block sword / shield, plus high recolors.
- `anchors.json` — per-frame head / torso / main_hand / off_hand. Helm follows the head; chest, shoulders, cloak and greaves follow the torso; idle weapons follow the hands unless a pose layer is set.
- `frames/` — dressed previews (body + layers) for review. Not the live rig.

Regenerate with `python3 tool/hero_warrior_v2_art.py`. Review sheets land in `out2/`. High-res concepts stay in `/ref/` (gitignored).

The earlier female idle (`f_idle_*`) is from the first proto and is unchanged. The live `HeroRigPainter` is not hooked up; other classes are untouched.

## Known gaps

- Walk is a right-foot contact plus sheared recovery frames; it is not a full opposite long stride (thighs still lean with the original step).
- Attack and block bodies have leftover holes or rims where the baked-in shield was stripped; the geared poses hide most of this.
- Low pauldrons are thin; high greaves are incomplete; raised-arm attack does not get a dedicated pauldron.
- Female art was not rebuilt in this pass.
