#!/usr/bin/env python3
"""Map shipped composite frames to LPC part attributions (from prototype credits.csv)."""
from __future__ import annotations

import csv
import json
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROTO = ROOT / "tool/lpc_warrior/prototype"
FRAMES = ROOT / "assets/custom/char/warrior/lpc/frames"
OUT = ROOT / "assets/credits/lpc_credits.csv"
PARTS_OUT = ROOT / "assets/credits/lpc_parts_credits.csv"

ALLOWED = {"OGA-BY 3.0", "CC-BY 4.0", "CC-BY 3.0", "CC0 1.0"}
DROP_URL_FRAGMENTS = (
    "lpc-roman-armor",
    "lpc-clothing-updates",
    "lpc-expanded-armour",
)


def load_part_credits() -> dict[str, dict]:
    path = PROTO / "credits.csv"
    if not path.is_file():
        raise SystemExit(f"Missing {path}")
    parts: dict[str, dict] = {}
    with path.open(newline="", encoding="utf-8") as fh:
        for row in csv.DictReader(fh):
            key = row["credit_key"]
            if key not in parts:
                parts[key] = row
    return parts


def _load_prototype_modules():
    import importlib.util

    for name in ("lpclib", "build"):
        path = PROTO / f"{name}.py"
        spec = importlib.util.spec_from_file_location(name, path)
        mod = importlib.util.module_from_spec(spec)
        sys.modules[name] = mod
        assert spec.loader is not None
        spec.loader.exec_module(mod)
    lpclib = sys.modules["lpclib"]
  # credits build: layer list only, no spritesheets on disk.
    lpclib.load = lambda _rel: True  # type: ignore[method-assign]
    return sys.modules["build"], lpclib


def parts_for_frame(tier: str, anim: str) -> set[str]:
    build, lpclib = _load_prototype_modules()
    used: set[str] = set()
    seq = build.anims(tier).get(anim, [])
    for spec, _ in seq:
        anims = {spec["anim"]}
        if "weapon_from" in spec:
            anims.add(spec["weapon_from"][0])
        for an in anims:
            for _z, _mat, rel, _cell in lpclib.items_for(tier, an):
                used.add(rel)
    keys: set[str] = set()
    for rel in used:
        base = rel.rsplit("/", 1)[0]
        while base:
            keys.add(base)
            if "/" not in base:
                break
            base = base.rsplit("/", 1)[0]
    return keys


def main() -> None:
    part_rows = load_part_credits()
    shipped_rows: list[dict[str, str]] = []
    union_keys: set[str] = set()
    for png in sorted(FRAMES.glob("*.png")):
        rel = f"assets/custom/char/warrior/lpc/frames/{png.name}"
        stem = png.stem
        tier, anim, _idx = stem.split("_", 2)
        part_keys = parts_for_frame(tier, anim)
        union_keys |= part_keys
        authors: list[str] = []
        licences: list[str] = []
        urls: list[str] = []
        notes: list[str] = []
        items: list[str] = []
        for key in sorted(part_keys):
            row = part_rows.get(key)
            if row is None:
                continue
            items.append(row["item"] or key)
            for a in row["authors"].split(";"):
                a = a.strip()
                if a and a not in authors:
                    authors.append(a)
            lic = row["licence_chosen"].strip()
            if lic and lic not in licences:
                licences.append(lic)
            for u in row["urls"].split():
                if not u or any(d in u for d in DROP_URL_FRAGMENTS):
                    continue
                if u not in urls:
                    urls.append(u)
            n = (row.get("notes") or "").strip()
            if n:
                notes.append(f"{key}: {n}")
        if not licences or not all(l in ALLOWED for l in licences):
            raise SystemExit(f"Blocked licence on {rel}: {licences}")
        shipped_rows.append(
            {
                "file_path": rel,
                "lpc_items": "; ".join(items),
                "authors": "; ".join(authors),
                "licence_chosen": "; ".join(licences),
                "source_urls": " ".join(urls),
                "notes": "Idle Party palette restyle of Universal LPC layers (prototype build.py). "
                + " | ".join(notes[:3]),
            }
        )
    OUT.parent.mkdir(parents=True, exist_ok=True)
    fields = ["file_path", "lpc_items", "authors", "licence_chosen", "source_urls", "notes"]
    with OUT.open("w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=fields)
        w.writeheader()
        w.writerows(shipped_rows)
    print(f"Wrote {len(shipped_rows)} rows to {OUT}")

    part_fields = ["part", "credit_key", "authors", "licence", "link"]
    part_shipped: list[dict[str, str]] = []
    for key in sorted(union_keys):
        row = part_rows.get(key)
        if row is None:
            continue
        urls = row["urls"].split()
        part_shipped.append(
            {
                "part": (row["item"] or key).strip(),
                "credit_key": key,
                "authors": row["authors"].strip(),
                "licence": row["licence_chosen"].strip(),
                "link": urls[0] if urls else "",
            }
        )
    with PARTS_OUT.open("w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=part_fields)
        w.writeheader()
        w.writerows(part_shipped)
    print(f"Wrote {len(part_shipped)} part rows to {PARTS_OUT}")


if __name__ == "__main__":
    main()