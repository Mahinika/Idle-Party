#!/usr/bin/env python3
"""Credit the LPC layer strips of one family (run after export.py).

    python3 tool/lpc_layers/credits.py [--family warrior|rogue|healer]

Adds one row per strip in assets/credits/lpc_credits.csv and any new part
to assets/credits/lpc_parts_credits.csv (in-game Credits list). A part the
warrior or mage already credits keeps that verified row. A new part must
offer CC0 / OGA-BY / CC-BY, must not credit bigbeargames or Napsio, and must
link to a host page that is not share-alike only (same rules as
tool/lpc_mage/credits.py).
"""
from __future__ import annotations

import argparse
import csv
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tool/lpc_mage"))
import credits as mage_credits  # noqa: E402

FRAME_CSV = ROOT / "assets/credits/lpc_credits.csv"
PARTS_CSV = ROOT / "assets/credits/lpc_parts_credits.csv"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--family", default="warrior")
    family = ap.parse_args().family
    LAYERS = ROOT / f"assets/custom/char/{family}/lpc/layers"
    PREFIX = f"assets/custom/char/{family}/lpc/layers/"
    manifest = json.loads((LAYERS / "layers.json").read_text(encoding="utf-8"))
    creds = mage_credits.load_defs()
    parts_rows = list(csv.DictReader(PARTS_CSV.open(encoding="utf-8")))
    known = {r["credit_key"]: r for r in parts_rows}

    rows, new_parts = [], {}
    for part in manifest["parts"]:
        rel = part["sheet"]
        row = next((r for k, r in known.items() if rel.startswith(k + "/")), None)
        # A known row still has to pass the licence rules for this sheet.
        mage_credits.resolve(rel, creds)
        if row is None:
            info = mage_credits.resolve(rel, creds)
            row = dict(part=info["part"], credit_key=info["credit_key"], authors=info["authors"],
                       licence=info["licence"], link=info["link"])
            new_parts.setdefault(row["credit_key"], row)
            known[row["credit_key"]] = row
        rows.append(dict(
            file_path=PREFIX + part["file"], lpc_items=row["part"], authors=row["authors"],
            licence_chosen=row["licence"], source_urls=row["link"],
            notes=f"Idle Party palette restyle of {rel.rsplit('/', 1)[0]} "
                  "(tool/lpc_layers/export.py), one cell per fight frame.",
        ))

    old = [r for r in csv.DictReader(FRAME_CSV.open(encoding="utf-8")) if not r["file_path"].startswith(PREFIX)]
    fields = ["file_path", "lpc_items", "authors", "licence_chosen", "source_urls", "notes"]
    with FRAME_CSV.open("w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=fields, lineterminator="\r\n")
        w.writeheader()
        w.writerows(old + rows)
    pfields = ["part", "credit_key", "authors", "licence", "link"]
    merged = parts_rows + [{k: v[k] for k in pfields} for v in new_parts.values()]
    merged.sort(key=lambda r: r["credit_key"])
    with PARTS_CSV.open("w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=pfields, lineterminator="\r\n")
        w.writeheader()
        w.writerows(merged)
    print(f"{len(rows)} layer rows; new parts: {sorted(new_parts)}")
    for k, v in sorted(new_parts.items()):
        print(f"  {k:40s} {v['licence']:12s} {v['link']}")


if __name__ == "__main__":
    main()
