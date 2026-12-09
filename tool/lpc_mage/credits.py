#!/usr/bin/env python3
"""Credit the LPC mage frames.

Run after tool/lpc_mage/build.py (and after the warrior credit build, which
rewrites both CSVs from warrior frames only):

    LPC_SPRITESHEETS=tool/lpc_warrior/vendor/ulpc/spritesheets \
    LPC_SHEET_DEF=tool/lpc_warrior/vendor/ulpc/sheet_definitions \
        python3 tool/lpc_mage/credits.py

- Resolves every ULPC sheet the mage build uses against the generator's
  sheet_definitions, and refuses any part without a CC0 / OGA-BY / CC-BY
  option (no CC-BY-SA, no GPL).
- Replaces the mage rows in assets/credits/lpc_credits.csv (one per frame).
- Adds missing parts to assets/credits/lpc_parts_credits.csv (in-game
  SETTINGS -> ACCOUNT -> Credits). Parts the warrior already credits keep
  the warrior's verified row.
"""
from __future__ import annotations

import csv
import glob
import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).parent))
import build  # noqa: E402

DEF = Path(os.environ.get("LPC_SHEET_DEF", ROOT / "tool/lpc_warrior/vendor/ulpc/sheet_definitions"))
FRAMES = ROOT / "assets/custom/char/mage/lpc/frames"
FRAME_CSV = ROOT / "assets/credits/lpc_credits.csv"
PARTS_CSV = ROOT / "assets/credits/lpc_parts_credits.csv"
PREFIX = "assets/custom/char/mage/lpc/frames/"


# Host pages whose licence field is CC-BY-SA only (same list as the warrior).
DROP_URL_FRAGMENTS = (
    "lpc-roman-armor",
    "lpc-clothing-updates",
    "lpc-expanded-armour",
    "liberated-pixel-cup-lpc-base-assets-sprites-map-tiles",
)


def ok_choice(lics):
    for pref in ("CC0", "OGA-BY", "CC-BY"):
        for lic in lics:
            lic = lic.strip()
            if lic.startswith(pref) and "SA" not in lic:
                return {"CC0": "CC0 1.0", "OGA-BY 3.0+": "OGA-BY 3.0"}.get(lic, lic)
    return None


def load_defs():
    creds = []
    for f in glob.glob(str(DEF / "**/*.json"), recursive=True):
        d = json.load(open(f, encoding="utf-8"))
        for c in d.get("credits", []):
            creds.append((c["file"].rstrip("/"), d.get("name", ""), c))
    return creds


def resolve(rel, creds):
    best = None
    for key, name, c in creds:
        if rel.startswith(key + "/") and (best is None or len(key) > len(best[0])):
            best = (key, name, c)
    if not best:
        raise SystemExit(f"no credit entry for {rel}")
    key, name, c = best
    for side in ("/bg", "/fg"):
        if key.endswith(side):
            key = key[: -len(side)]
    if any(x in " ".join(c["authors"]).lower() for x in ("bigbear", "napsio")):
        raise SystemExit(f"{rel}: credits bigbeargames/Napsio, excluded like the warrior")
    lic = ok_choice(c["licenses"])
    if not lic:
        raise SystemExit(f"{rel}: no allowed licence in {c['licenses']}")
    urls = [u for u in c.get("urls", []) if not any(d in u for d in DROP_URL_FRAGMENTS)]
    if not urls:
        raise SystemExit(f"{rel}: no host page without a share-alike-only licence")
    return dict(
        part=name,
        credit_key=key,
        authors="; ".join(a.strip() for a in c["authors"]),
        licence=lic,
        link=urls[0],
        urls=" ".join(urls),
    )


def main():
    if not build.lpclib.SS.is_dir():
        raise SystemExit(f"Missing ULPC spritesheets at {build.lpclib.SS}")
    creds = load_defs()
    parts_rows = list(csv.DictReader(PARTS_CSV.open(encoding="utf-8")))
    known = {r["credit_key"]: r for r in parts_rows}

    frame_rows = []
    new_parts = {}
    for tier in build.TIERS:
        for anim, seq in build.anims().items():
            rels = set()
            for spec in seq:
                rels.update(rel for _z, _m, rel in build.items_for(tier, spec["anim"]))
            infos = []
            for rel in sorted(rels):
                info = resolve(rel, creds)
                # Prefer the warrior's verified row for a shared part.
                for key, row in known.items():
                    if rel.startswith(key + "/") or info["credit_key"] == key:
                        info = dict(info, part=row["part"], credit_key=key,
                                    authors=row["authors"], licence=row["licence"],
                                    link=row["link"], urls=row["link"])
                        break
                else:
                    new_parts.setdefault(info["credit_key"], info)
                infos.append(info)
            n = len(seq)
            authors = "; ".join(dict.fromkeys(a.strip() for i in infos for a in i["authors"].split(";")))
            lics = "; ".join(sorted({i["licence"] for i in infos}))
            urls = " ".join(dict.fromkeys(u for i in infos for u in i["urls"].split()))
            items = "; ".join(dict.fromkeys(i["part"] for i in infos))
            for k in range(n):
                path = f"{PREFIX}{tier}_{anim}_{k}.png"
                if not (ROOT / path).exists():
                    raise SystemExit(f"missing frame {path}")
                frame_rows.append(dict(
                    file_path=path, lpc_items=items, authors=authors, licence_chosen=lics,
                    source_urls=urls,
                    notes="Idle Party palette restyle of Universal LPC layers (tool/lpc_mage/build.py).",
                ))

    old = [r for r in csv.DictReader(FRAME_CSV.open(encoding="utf-8")) if not r["file_path"].startswith(PREFIX)]
    fields = ["file_path", "lpc_items", "authors", "licence_chosen", "source_urls", "notes"]
    with FRAME_CSV.open("w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=fields, lineterminator="\r\n")
        w.writeheader()
        w.writerows(old + frame_rows)

    pfields = ["part", "credit_key", "authors", "licence", "link"]
    merged = parts_rows + [{k: v[k] for k in pfields} for k2, v in sorted(new_parts.items()) if k2 not in known]
    merged.sort(key=lambda r: r["credit_key"])
    with PARTS_CSV.open("w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=pfields, lineterminator="\r\n")
        w.writeheader()
        w.writerows(merged)
    print(f"{len(frame_rows)} mage frame rows; new parts: {sorted(new_parts)}")
    for k, v in sorted(new_parts.items()):
        print(f"  {k:45s} {v['licence']:12s} {v['link']}")


if __name__ == "__main__":
    main()
