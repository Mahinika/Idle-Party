# Warrior pose sheets (innkeeper style)

Robert approved authoring every warrior pose as an AI image in the
innkeeper style, then cleaning each figure down to a 96-wide pixel-art
cell, for all three gear tiers (none / low / high).

## Sources

`sources/*.jpg` are the six approved 1280×720 sheets (dark background,
poses left to right):

- `high_a.jpg` / `low_a.jpg` / `none_a.jpg` — idle, walk1, walk2, windup, swing
- `high_b.jpg` / `low_b.jpg` / `none_b.jpg` — block, dodge, parry, hit, death, victory

The high-tier helm is an open nasal helm; that is intentional.

## Rebuild

```bash
python3 tool/hero_warrior_from_sheets.py
```

The tool is deterministic (no RNG). It segments each figure from the
dark background, drops specks, downscales with a consistent standing
height across poses and tiers, snaps to the innkeeper palette, and
paints a 1 px ink outline `(32, 22, 18)`.

Outputs:

- `processed/cells/{none,low,high}/<pose>.png` — one cell per pose
- `processed/sheets/warrior_{none,low,high}.png` — 11-frame strips
- `processed/manifest.json` — frame order, cell size, baseline, scales
- `out4/` — 3× review strips, a tier comparison, and idle vs innkeeper

Cell size is 96×168, not 96×112: the B-sheet victory pose has a raised
sword that would clip in a 112-tall cell if the standing body is kept
near innkeeper height (~100 px). Feet sit on y = 164. This pass does
not hook the cells into the live hero rig and does not change economy,
stats, or saves.
