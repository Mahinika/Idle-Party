#!/usr/bin/env python3
"""Point shipped LPC part links at OGA host pages (license field lists OGA-BY / CC-BY / CC0)."""
from __future__ import annotations

import csv
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PARTS = ROOT / "assets/credits/lpc_parts_credits.csv"
PROTO = ROOT / "tool/lpc_warrior/prototype/credits.csv"

PRIMARY: dict[str, str] = {
    "feet/boots/basic": "https://opengameart.org/content/lpc-clothes-and-hair",
    "hair/plain": "https://opengameart.org/content/ponytail-and-plain-hairstyles",
    "legs/pants/male": "https://opengameart.org/content/lpc-expanded-pants",
    "torso/armour/leather": "https://opengameart.org/content/lpc-medieval-fantasy-character-sprites",
    "shoulders/pauldrons": "https://opengameart.org/content/lpc-medieval-fantasy-character-sprites",
    "shoulders/pauldrons/male": "https://opengameart.org/content/lpc-medieval-fantasy-character-sprites",
    "hat/helmet/maximus": "https://opengameart.org/content/lpc-helmets",
    "body/bodies/male": "https://opengameart.org/content/lpc-expanded-sit-run-jump-more",
    "head/heads/human/male": "https://opengameart.org/content/lpc-expanded-sit-run-jump-more",
    "shield/heater/revised/paint": "https://opengameart.org/content/lpc-shields",
    "shield/heater/revised/pattern": "https://opengameart.org/content/lpc-shields",
    "shield/heater/revised/trim": "https://opengameart.org/content/lpc-shields",
    "shield/heater/revised/wood": "https://opengameart.org/content/lpc-shields",
}

DROP_URL_FRAGMENTS = (
    "lpc-roman-armor",
    "lpc-clothing-updates",
    "lpc-expanded-armour",
    "liberated-pixel-cup-lpc-base-assets-sprites-map-tiles",
)


def pick_link(key: str, urls: str) -> str:
    if key in PRIMARY:
        return PRIMARY[key]
    for u in urls.split():
        if any(d in u for d in DROP_URL_FRAGMENTS):
            continue
        if u.startswith("https://opengameart.org/"):
            return u
    parts = [u for u in urls.split() if u]
    return parts[0] if parts else ""


def patch_prototype() -> None:
    rows = list(csv.DictReader(PROTO.open(newline="", encoding="utf-8")))
    for row in rows:
        row["urls"] = pick_link(row["credit_key"], row.get("urls", ""))
    with PROTO.open("w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=rows[0].keys())
        w.writeheader()
        w.writerows(rows)


def patch_shipped_parts() -> None:
    rows = list(csv.DictReader(PARTS.open(newline="", encoding="utf-8")))
    fieldnames = ["part", "credit_key", "authors", "licence", "link"]
    for row in rows:
        row["link"] = pick_link(row["credit_key"], row.get("link", ""))
    with PARTS.open("w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=fieldnames, extrasaction="ignore")
        w.writeheader()
        w.writerows(rows)


def main() -> None:
    if PROTO.is_file():
        patch_prototype()
    if PARTS.is_file():
        patch_shipped_parts()


if __name__ == "__main__":
    main()