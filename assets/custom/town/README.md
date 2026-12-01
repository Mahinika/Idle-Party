# Town assets

Owned Idle Party pixel art for the out-of-dungeon town.

## Provenance / license

| Field | Value |
|-------|--------|
| Author | Idle Party (this repository) |
| Tool | `tool/generate_town_art.py` |
| Method | Hand-placed pixel materials (stone courses, tile rows, cloth folds, chibi townsfolk). No foreign packs. Authored overrides (AI-assisted concept with the game's own sprites as reference, downscaled to a per-sprite palette with the ink contour, then pixel-edited) come from `tool/art_src/town/`: the three folk walker rows, static townsfolk and big decor, every building facade tier (`forge/market/inn/guild_t0..t2`), the well, both vault states and `cozy_props.png`. |
| External packs | None |
| License | Same as the rest of `assets/custom/` — original game art |

Three painted facade tiers (timber / plaster or ashlar / banners). AL10
pennants and AL20 lanterns are owned pixel strips. Townsfolk frames share
one sheet. `TownFolkSheet` in Dart uses the same 96×112 cells and
draws them beside the party with nearest-neighbor.

Deterministic: no RNG. Regenerate:

```
python3 tool/generate_town_art.py
```

## Style

| Rule | Choice |
|------|--------|
| Ink (32, 22, 18), 1 px contour | Same warm ink as the heroes |
| Light | Dusk. Upper-left key, plum sky, warm horizon, lamp windows |
| Ground | Dark saturated lawn, 128×128, seamless tufts. Cobble flower beds stay on path tiles only |
| Roofs | Individual tiles. Guild slate, houses terracotta, market a folded awning |
| Windows | Hot amber glass, wood mullions, light stays inside the frame |
| People | Smith, innkeeper and gardener, all authored rows. Smith: stand + 6-frame walk; innkeeper and gardener: stand + 4 walk frames |
| Scale | `FilterQuality.none`. Folk are authored for the 48×56 yard |

## Files

| File | Use |
|------|-----|
| backdrop.png | Dusk sky, moon, low sun, ridge, distant roof |
| ground.png | Dusk lawn, 128×128, edges meet |
| path.png / path_b.png | Cobble street with kerbs, 360×36, wraps in x (`tool/town_street_art.py`) |
| approach.png | Cobble spur with kerbs, 36×192, wraps in y (`tool/town_street_art.py`) |
| alert.png | Claim spark on guild and vault |
| tree_round.png / tree_tall.png | Leaf clumps, blossoms, fruit |
| shrub.png / wild.png / herbs.png | Edge plantings |
| meadow.png / thicket.png / scuff.png | Unique lawn clumps, placed once |
| worn.png | Doorstep cobbles that thin out into the lawn (`tool/town_street_art.py`) |
| contact.png | Dark grass under a building |
| folk.png | 3 rows × 7 cells (smith 7, others 5), 96×112 cells (rows from `tool/art_src/town/folk_smith_row.png`, `folk_innkeeper_row.png`, `folk_gardener_row.png`) |
| well.png | Stone well |
| forge / market / inn / guild `_t0..t2` | Facades, all authored in `tool/art_src/town/` |
| vault_shut.png / vault_open.png | Ironbound chest on a plinth |
| cozy_props.png | Street lantern, crates, flower planter, bench (src rects in `TownCozyProps`) |
| yard_props.png | Laundry line, 56×26, 1:1 (`tool/town_street_art.py`, `TownCozyProps.laundry`) |
| decor.png | Beds, bushes, tufts, barrel, sacks, crate, fence, wheelbarrow, signpost, hay, cat, hens, bird; 1:1 (`tool/town_decor_art.py`, rects in `TownDecorCells`) |
| decor_big.png | Woodpile, cart, pond, fountain, rose arch, vegetable bed, barrels, crates, sacks, apple tree, white bush, bunting fence; 1:1 (`tool/art_src/town/decor_big.png`, rects in `TownBigDecorCells`) |
| townsfolk.png | Static townsfolk (blacksmith, vendor, guard, hen keeper, two children, washerwoman, seated bard) and animals (dog, hens, rooster, ducks, cat, bird) at 4 px per logical px (`tool/art_src/town/townsfolk.png`, rects in `TownFolkCells`) |
