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
- **Rebuild:** copy prototype → `tool/lpc_warrior/import_prototype_frames.sh`,
  then `python3 tool/lpc_warrior/build_shipped_credits.py`.

## TODO

- In-game credits screen (MORE → INFO or SETTINGS) listing LPC authors.