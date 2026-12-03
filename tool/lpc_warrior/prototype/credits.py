"""Write credits.csv for every LPC sheet actually used, from the generator's sheet_definitions."""
import csv, json, glob, re, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import lpclib, build
import os

DEF = Path(
    os.environ.get(
        "LPC_SHEET_DEF",
        "/workspace/lpc-src/ulpc/sheet_definitions",
    )
)
creds = []
for f in glob.glob(str(DEF / "**/*.json"), recursive=True):
    d = json.load(open(f))
    for c in d.get("credits", []):
        creds.append((c["file"].rstrip("/"), d.get("name", ""), c, Path(f).relative_to(DEF).as_posix()))
used = set()
for t in build.TIERS:
    A = build.anims(t)
    for a, seq in A.items():
        for spec, _ in seq:
            for an in {spec["anim"], *( [spec["weapon_from"][0]] if "weapon_from" in spec else [])}:
                for z, mat, rel, cell in lpclib.items_for(t, an):
                    used.add(rel)
def ok_choice(lics):
    for pref in ("CC0", "OGA-BY", "CC-BY"):
        for l in lics:
            l = l.strip()
            if l.startswith(pref) and "SA" not in l:
                return l
    return None
rows, bad = [], []
for rel in sorted(used):
    best = None
    for key, name, c, df in creds:
        if rel.startswith(key + "/") and (best is None or len(key) > len(best[0])):
            best = (key, name, c, df)
    if not best:
        bad.append(rel); continue
    key, name, c, df = best
    ch = ok_choice(c["licenses"])
    if not ch:
        bad.append(rel)
    rows.append(dict(part_file=rel, item=name, credit_key=key, authors="; ".join(c["authors"]),
                     licenses_listed="; ".join(l.strip() for l in c["licenses"]), licence_chosen=ch or "NOT ALLOWED",
                     urls=" ".join(c.get("urls", [])), notes=(c.get("notes") or "").replace("\n", " ")))
out = Path(__file__).parent / "credits.csv"
with out.open("w", newline="") as fh:
    w = csv.DictWriter(fh, fieldnames=list(rows[0].keys()))
    w.writeheader(); w.writerows(rows)
print(len(rows), "rows; problems:", bad)
items = {}
for r in rows:
    items.setdefault(r["credit_key"], r)
print(len(items), "distinct credited parts")
for k, r in items.items():
    print(f"  {k:55s} {r['licence_chosen']:12s} | {r['licenses_listed']}")
authors = sorted({a.strip() for r in rows for a in r["authors"].split(";")})
print(len(authors), "authors:", ", ".join(authors))
