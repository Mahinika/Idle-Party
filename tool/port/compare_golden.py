#!/usr/bin/env python3
"""Compare port artifacts: Dart vs Godot, or two Dart runs.

Usage:
  python3 tool/port/compare_golden.py EXPECTED ACTUAL [--tol 1e-9] [--max 20]

EXPECTED and ACTUAL are two JSON files or two directories. Directories are
compared file by file (same relative paths). Ints, strings and bools must be
equal. Floats may differ by --tol, relative to the larger value (absolute
below 1.0). For golden combat traces the report names the first step that
differs, because everything after it usually differs too.

Exit code 0 = same, 1 = differences, 2 = missing files or bad input.
Only the standard library; no network.
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path


def _close(a: float, b: float, tol: float) -> bool:
    if math.isnan(a) and math.isnan(b):
        return True
    scale = max(1.0, abs(a), abs(b))
    return abs(a - b) <= tol * scale


def diff(a, b, path: str, tol: float, out: list, limit: int) -> None:
    if len(out) >= limit:
        return
    # JSON has one number type. Godot writes whole floats as 2.0 where Dart
    # writes ints as 2, so treat int/float pairs as numbers.
    num = (int, float)
    if isinstance(a, bool) or isinstance(b, bool):
        if a is not b:
            out.append((path, a, b))
        return
    if isinstance(a, num) and isinstance(b, num):
        if isinstance(a, int) and isinstance(b, int):
            if a != b:
                out.append((path, a, b))
        elif not _close(float(a), float(b), tol):
            out.append((path, a, b))
        return
    if type(a) is not type(b):
        out.append((path, a, b))
        return
    if isinstance(a, dict):
        for k in sorted(set(a) | set(b)):
            if k not in a:
                out.append((f"{path}.{k}", "<missing>", b[k]))
            elif k not in b:
                out.append((f"{path}.{k}", a[k], "<missing>"))
            else:
                diff(a[k], b[k], f"{path}.{k}", tol, out, limit)
            if len(out) >= limit:
                return
        return
    if isinstance(a, list):
        if len(a) != len(b):
            out.append((f"{path}.length", len(a), len(b)))
        for i, (x, y) in enumerate(zip(a, b)):
            diff(x, y, f"{path}[{i}]", tol, out, limit)
            if len(out) >= limit:
                return
        return
    if a != b:
        out.append((path, a, b))


def first_frame_diff(exp: dict, act: dict, tol: float):
    """Index of the first combat frame that differs, or None."""
    fe, fa = exp.get("frames"), act.get("frames")
    if not isinstance(fe, list) or not isinstance(fa, list):
        return None
    for i, (x, y) in enumerate(zip(fe, fa)):
        found: list = []
        diff(x, y, f"frames[{i}]", tol, found, 1)
        if found:
            return i, found[0]
    if len(fe) != len(fa):
        n = min(len(fe), len(fa))
        return n, (f"frames.length", len(fe), len(fa))
    return None


def short(v) -> str:
    s = json.dumps(v, ensure_ascii=False)
    return s if len(s) <= 80 else s[:77] + "..."


def compare_file(exp_path: Path, act_path: Path, tol: float, limit: int) -> bool:
    exp = json.loads(exp_path.read_text(encoding="utf-8"))
    act = json.loads(act_path.read_text(encoding="utf-8"))
    out: list = []
    # Golden traces: check the setup first, then name the first bad step.
    if isinstance(exp, dict) and "frames" in exp:
        for key in ("scenario", "map", "frame0", "buildRngDraws"):
            if key in exp or key in act:
                diff(exp.get(key), act.get(key), key, tol, out, limit)
        hit = first_frame_diff(exp, act, tol)
        if hit:
            i, (p, x, y) = hit
            step = exp["frames"][i].get("step") if i < len(exp["frames"]) else i + 1
            out.append((f"FIRST DIFFERENT STEP {step}: {p}", x, y))
        for key in ("result",):
            diff(exp.get(key), act.get(key), key, tol, out, limit)
    else:
        diff(exp, act, "$", tol, out, limit)
    name = exp_path.name
    if not out:
        print(f"OK    {name}")
        return True
    print(f"DIFF  {name}")
    for p, x, y in out[:limit]:
        print(f"  {p}\n    expected {short(x)}\n    actual   {short(y)}")
    return False


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("expected")
    ap.add_argument("actual")
    ap.add_argument("--tol", type=float, default=1e-9)
    ap.add_argument("--max", type=int, default=20, help="differences per file")
    args = ap.parse_args(argv)
    exp, act = Path(args.expected), Path(args.actual)
    if exp.is_file() and act.is_file():
        return 0 if compare_file(exp, act, args.tol, args.max) else 1
    if not (exp.is_dir() and act.is_dir()):
        print("both arguments must be files or both directories", file=sys.stderr)
        return 2
    ok, missing = True, False
    for e in sorted(exp.rglob("*.json")):
        rel = e.relative_to(exp)
        a = act / rel
        if not a.exists():
            print(f"MISS  {rel}")
            missing = True
            continue
        ok = compare_file(e, a, args.tol, args.max) and ok
    for a in sorted(act.rglob("*.json")):
        if not (exp / a.relative_to(act)).exists():
            print(f"EXTRA {a.relative_to(act)}")
    if missing:
        return 2
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
