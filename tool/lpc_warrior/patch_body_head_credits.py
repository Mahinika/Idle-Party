#!/usr/bin/env python3
"""Keep body/head attribution on LPC expanded sit-run-jump OGA-BY sources."""
from __future__ import annotations

import csv
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CREDITS = ROOT / "tool/lpc_warrior/prototype/credits.csv"
OGA = "https://opengameart.org/content/lpc-expanded-sit-run-jump-more"
ZIP = "https://opengameart.org/sites/default/files/lpc-2025-03-08-fixed-body-head-assets.zip"


def main() -> None:
    rows = list(csv.DictReader(CREDITS.open(newline="", encoding="utf-8")))
    for row in rows:
        key = row["credit_key"]
        if key == "body/bodies/male":
            row["urls"] = f"{OGA} {ZIP}"
            if "Sander Frenken" not in row["authors"]:
                row["authors"] = f"{row['authors']}; Sander Frenken (castelonia)"
        elif key == "head/heads/human/male":
            if "JaidynReiman" not in row["authors"]:
                row["authors"] = f"JaidynReiman; {row['authors']}"
            if "Sander Frenken" not in row["authors"]:
                row["authors"] = f"{row['authors']}; Sander Frenken (castelonia)"
            row["urls"] = f"{OGA} {ZIP}"
    with CREDITS.open("w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=rows[0].keys())
        w.writeheader()
        w.writerows(rows)


if __name__ == "__main__":
    main()