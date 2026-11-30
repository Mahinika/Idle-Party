# Warrior prototype (innkeeper style)

Render-only sample: a warrior authored in the same 96×112 cell and ink
outline as the innkeeper woman (folk row 1 on the town art branch). The
live 128×128 chibi HeroRigPainter is not used and is not hooked up.

## Regenerating

From the repo root:

```bash
# Rebuild 96×112 cells from high-res concepts (optional; not in git):
python3 tool/hero_warrior_art.py --from-concepts --concepts /path/to/concepts

# Rebuild layers, assets and preview sheets from the authored cells:
python3 tool/hero_warrior_art.py --out out
```

`frames/` holds the authored 96×112 cells (idle none / low / high, attack,
block, hit, plus a female idle pair). `ref/innkeeper_idle.png` is the style
reference. Town and fight A56 goldens in `ref/` are used only to composite
preview shots.

## Palette and scale

Cells sit on the innkeeper baseline (feet at y = 108, figure height 106).
The innkeeper's 61 colours are reserved; steel / gold / enamel are added
for a shared ~80–90 colour set. Ink is always (32, 22, 18). Body-only
frames land around 53 colours; dressed frames around 70–80.

## Layers

Idle low / high frames are split into body + helm, chest, shoulders,
cloak (high only), main-hand weapon and off-hand shield. Cuts are
automatic from region boxes and colour gates, and they recompose to the
authored frame. Greaves and gauntlets stay on the body. Pose frames
(attack, block, hit) are full baked shots, not layered.

## What this is not

No economy, save, or stat changes. No live hero swap. DODGE / BLOCK /
PARRY, typeScaleMax 1.45, touch targets and portrait are untouched.
