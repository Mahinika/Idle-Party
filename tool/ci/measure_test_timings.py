#!/usr/bin/env python3
"""Aggregate per-file wall time from `flutter test --reporter json` (JSONL)."""

from __future__ import annotations

import json
import re
import sys
from collections import defaultdict
from pathlib import Path

_LOADING = re.compile(r"^loading\s+(.+?_test\.dart)")


def main() -> int:
    if len(sys.argv) < 2:
        print("usage: measure_test_timings.py <jsonl-log> [out.md]", file=sys.stderr)
        return 2
    log = Path(sys.argv[1])
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else None

    id_to_file: dict[int, str] = {}
    per_file_ms: dict[str, int] = defaultdict(int)
    counts: dict[str, int] = defaultdict(int)

    for line in log.read_text(encoding="utf-8", errors="replace").splitlines():
        line = line.strip()
        if not line.startswith("{"):
            continue
        try:
            ev = json.loads(line)
        except json.JSONDecodeError:
            continue
        t = ev.get("type")
        if t == "testStart":
            test = ev.get("test") or {}
            tid = test.get("id")
            name = test.get("name", "")
            m = _LOADING.match(name)
            if tid is not None and m:
                id_to_file[int(tid)] = m.group(1)
        elif t == "testDone" and ev.get("result") == "success":
            tid = ev.get("testID")
            if tid is None:
                continue
            path = id_to_file.get(int(tid))
            if path is None:
                continue
            per_file_ms[path] += int(ev.get("time", 0))
            counts[path] += 1

    rows = sorted(per_file_ms.items(), key=lambda x: x[1], reverse=True)

    def category(path: str) -> str:
        p = path.lower()
        if "golden" in p or "/goldens/" in p:
            return "golden"
        if any(
            x in p
            for x in (
                "save",
                "economy",
                "purchase",
                "shop_billing",
                "coupon",
                "migration",
                "compat",
                "cloud_save",
            )
        ):
            return "save/economy"
        if "/visual/" in p or "artifact" in p or "shot" in p:
            return "widget/visual"
        if "widget" in p or "shell" in p or "screen" in p or "audit" in p:
            return "widget"
        return "unit"

    by_cat: dict[str, int] = defaultdict(int)
    for path, ms in rows:
        by_cat[category(path)] += ms

    lines: list[str] = []
    total_ms = sum(per_file_ms.values())
    lines.append(f"# Test timing (sum of per-test ms, {len(rows)} files)\n")
    lines.append(f"Total attributed: {total_ms / 1000:.1f}s\n")
    lines.append("## By category\n")
    lines.append("| category | seconds | share |")
    lines.append("|---|---:|---:|")
    for cat in sorted(by_cat, key=by_cat.get, reverse=True):
        sec = by_cat[cat] / 1000
        share = 100 * by_cat[cat] / total_ms if total_ms else 0
        lines.append(f"| {cat} | {sec:.1f} | {share:.1f}% |")
    lines.append("\n## Slowest 30 files\n")
    lines.append("| seconds | tests | category | file |")
    lines.append("|---:|---:|---|---|")
    for path, ms in rows[:30]:
        rel = path
        repo = Path.cwd()
        try:
            rel = str(Path(path).resolve().relative_to(repo.resolve()))
        except ValueError:
            pass
        lines.append(
            f"| {ms / 1000:.2f} | {counts[path]} | {category(path)} | `{rel}` |"
        )

    text = "\n".join(lines) + "\n"
    if out:
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(text, encoding="utf-8")
        print(f"wrote {out}")
    else:
        print(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())