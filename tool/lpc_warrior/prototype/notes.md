# LPC warrior restyled to Idle Party: prototype

Date: 2026-12-01 (Europe/Stockholm). Prototype only. No game-repo changes, no PR, no APK, nothing paid.
LPC source: sparse clone of the [Universal LPC Spritesheet Character Generator](https://github.com/LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator)
at commit `86a3719e` (2026-11-20), in `/workspace/lpc-src/ulpc`, outside the repo.

## What was built

- **Body:** LPC male body + human male head + plain hair + medium beard, front view.
- **Tiers:** three tiers, each made only by swapping layers on the same body.
  - none: longsleeve shirt, pants, shoes. No weapon.
  - low: adds leather armour, bracers, boots, a nasal helm, an iron arming sword and a wooden heater shield.
  - high: plate torso, plate arms, pauldrons, plate legs and plate boots, a barbuta helm, a steel arming sword, and a slate heater shield with an orange cross and a rim.
- **Restyle (`restyle.py`):**
  - Each layer is remapped by material (skin, hair, cloth, leather, metal, blade, wood, paint, mark, gold). Each LPC tone goes by rank onto a colour ramp sampled from our baked warrior (`assets/custom/hero_proto/warrior/baked/*`).
  - The darkest LPC line becomes our warm outline `#201612`. The silhouette gets a single warm outline, and interior lines are softened toward the local colour (the selective-outline look).
  - Shading: a warm rim light from the top left, and a slight warm darkening toward the feet.
  - Finally, every pixel is snapped to the exact colour set used by our baked warrior frames.
- **Animations (`build.py`):**
  - idle (2 frames), walk (8), attack/slash (6), hurt (4), death (7).
  - **BLOCK:** the shield arm comes from the LPC `thrust` frames. The shield layer is lifted and pulled 2 to 4 px over the chest. The sword is kept in the walk-stand grip.
  - **DODGE:** a sidestep built from walk frames, with a horizontal offset of up to 9 px, a 1 to 2 px upper-body lean (row shear) and an afterimage.
  - **PARRY:** the slash wind-up, then the blade-across frame held with a spark, then recovery.
  - Every gear layer uses the same LPC frame index as the body, so gear stays planted in every frame. You can check this in `all_frames_all_tiers.png`.
- **Scale:** when one LPC pixel is 0.5 px of the 360-wide `fight_a56` screenshot (about 1.5 device px on the A56), the warrior stands at the same height as the current party dolls (about 25 px at 1x, about 75 device px). At 2 device px per pixel it would be about 30% taller.

## Files

| File | What |
| --- | --- |
| `contact_sheet_phone.png` | 1080 px wide; tiers (columns) x 8 animations (rows), key frame, 4x |
| `warrior_none.gif`, `warrior_low.gif`, `warrior_high.gif` | idle → walk → attack → block → dodge → parry → hurt, 5x |
| `fight_map_ingame_scale.png` | Same fight screen: the three LPC tiers next to the current party, and LPC high in the warrior slot, at the same scale |
| `style_compare.png` | LPC original vs restyled vs current baked high warrior |
| `all_frames_all_tiers.png` | Every frame of every animation, all tiers (planting check) |
| `frames/` | 1x PNGs per tier/anim/frame (128x128 canvas) |
| `credits.csv` | Every LPC sheet used: authors, listed licences, chosen licence |
| `lpclib.py`, `restyle.py`, `build.py`, `sheets.py`, `deliver.py`, `credits.py` | Reproducible pipeline (`python3 build.py && python3 deliver.py && python3 credits.py`) |

## What looked good

- **Gear swapping works.** Helm, armour, sword and shield stay locked to the body in walk, slash, thrust, hurt and fall, with no drift. Our own attempts never managed this.
- **Palette.** After the remap, it sits in the same warm brown, grey and orange world as our heroes and the fight map. It no longer looks like a different game's colours.
- **Fight map.** At in-game size the LPC warrior reads clearly, arguably more clearly than the current dolls. The silhouettes of the three tiers are obviously different.
- **Licences.** Every part used is available under OGA-BY 3.0 (the arming sword and heater shield are OGA-BY only). There is no CC-BY-SA-only or GPL-only part.
- **Pipeline cost.** It is cheap. The whole pipeline is about 500 lines of Python, and a full rebuild takes about 3 s.

## What is weak

- **Proportions and resolution.** LPC is chibi (head about 1/3 of the height) and has half our pixel density (about 51 px figure vs our 103 px). Next to our baked heroes, it still looks like a simpler, cuter game. A recolour cannot fix this.
- **One facing.** The prototype is front view only. In LPC's side views the shield hangs behind the body, so blocking reads badly from the side.
- **The composed poses are approximations.**
  - Block: the sword hand pops slightly because the sword comes from another animation.
  - Parry: the blade is held at waist height, not a high guard.
  - Dodge: this is a slide, not a real leap.
  - A real artist would draw 2 to 3 frames for each of these.
- **Hurt and death.** LPC `hurt` is a full knock-down fall. Our light "hit" flinch is approximated with a white flash plus the first fall frame. The last death frame is the back of the helmet seen from above, which reads oddly ("beetle").
- **High helm.** The barbuta reads as a dark hood at 1x. An open-faced helm such as a nasal or Norman helm would read better as "hero".
- **Gear variety.** It is limited to LPC's forms (for example one plate torso). Most of our 339 item looks would become recolours of a few LPC shapes.

## Work per extra class or item (rough)

- **Extra item that exists in LPC:** about 0.5 to 1 h. Pick the sheet, check its licence and animations, assign the material ramp, and review.
- **Extra class from existing LPC parts:** about 0.5 to 1 day for three tiers plus composed block, dodge and parry and a review. Exceptions:
  - Casters lose the SA-only robe and wizard hat.
  - Hunter has no gun.
  - Priest, Mage and Warlock have no tome.
  - Druid forms do not exist.
- **Items or poses LPC lacks:** new pixel art for every frame. Front only, that is about 31 frames per item (idle 2, walk 9, slash 6, thrust 8, hurt 6), or about 4x that for all directions. This needs an artist.
- **Game integration:** a new layered 64 px sprite renderer to replace the baked 96x168 cells. As earlier estimated, about 1 to 2 weeks of engineering. Not started.

## Honest verdict

It reaches a **clean, consistent mid-quality indie look**, and it solves the core problem: per-item gear that follows every animation. It does **not** reach the high quality of our baked warrior. The chibi proportions, half resolution and composed block, dodge and parry give it away. Restyling gets the colours to match, not the drawing.

If per-item gear in motion matters more than top-end art, LPC plus this restyle is a workable free base. If top-end hero art is the goal, the realistic routes are a commissioned pixel artist (who could use LPC's layer method and frame grid as the spec) or keeping the three baked looks.

## Licence caveats

- **Licence choice.** Every part is multi-licensed or OGA-BY only, and **OGA-BY 3.0 was chosen** for each (see `credits.csv`, 22 parts and about 19 author names). OGA-BY has no anti-DRM clause, so it is suitable for Google Play, but it **requires attribution**. Shipping would need a credits screen or credits file listing the authors and linking the sources.
- **Recolouring.** The restyle is a derivative work, which OGA-BY allows. Attribution still applies.
- **Credit data.** Authors come from the generator's `sheet_definitions` credits. One author string, "walk and down by JaidynReiman", is a data artefact from that source. Clean up the list before shipping, and get a quick legal read.
- **Avoided parts.** These are SA- or GPL-only and were not used: the kite shield, robes, the wizard hat, the horned helm, the great bow, several hair styles and the **muscular body**.
