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