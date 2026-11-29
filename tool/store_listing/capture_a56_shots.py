#!/usr/bin/env python3
"""Phone screenshots for the Play listing, from the Samsung A56.

Shots 1–3 use the new-save Sandy crawl (first_minute_save.json).
Shots 4–8 use the AL3 showcase hub (showcase_save.json).
The emulator save is restored when this finishes, including on failure.

  py -3 tool/store_listing/capture_a56_shots.py

Raw PNGs land in tool/store_listing/raw/ at 1080x2340.
"""

from __future__ import annotations

import json
import re
import subprocess
import sys
import time
from pathlib import Path

from capture_preview_beats import (
    backup_prefs,
    restore_prefs,
    screen_text,
    tap_contains,
    tap_desc,
    tap_save_one,
    wait_fight,
    wait_hub,
)
from capture_shorts_shots import SERIAL, adb, inject

ROOT = Path(__file__).resolve().parents[2]
LISTING = Path(__file__).resolve().parent
RAW = LISTING / "raw"
FIRST = LISTING / "first_minute_save.json"
SHOWCASE = LISTING / "showcase_save.json"
STABLE = LISTING / "showcase_stable.json"


def tap_low(xml: str, label: str) -> bool:
    """Tap near the bottom of the largest node that contains this label.

    Patch Notes exposes one Dismiss node for the whole card. Its center is
    the body text, and GOT IT sits at the bottom of that card.
    """
    best: tuple[int, int, int, int, int] | None = None
    for node in re.findall(r"<node\b[^>]*>", xml):
        blob = " ".join(re.findall(r'(?:text|content-desc)="([^"]*)"', node))
        if label not in blob:
            continue
        bounds = re.search(
            r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',
            node,
        )
        if bounds is None:
            continue
        x1, y1, x2, y2 = (int(v) for v in bounds.groups())
        area = max(0, x2 - x1) * max(0, y2 - y1)
        if area < 8000:
            continue
        if best is None or area > best[0]:
            best = (area, x1, y1, x2, y2)
    if best is None:
        return False
    _, x1, y1, x2, y2 = best
    x = (x1 + x2) // 2
    y = y1 + int((y2 - y1) * 0.86)
    adb("shell", "input", "tap", str(x), str(y), check=False)
    print("tap low", label, x, y)
    return True


def tap_exact(xml: str, label: str) -> bool:
    """Tap the largest node whose own text is this label, not a longer one."""
    best: tuple[int, int, int] | None = None
    for node in re.findall(r"<node\b[^>]*>", xml):
        texts = re.findall(r'(?:text|content-desc)="([^"]*)"', node)
        if label not in texts and not any(t.startswith(f"{label} ") for t in texts):
            continue
        bounds = re.search(
            r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',
            node,
        )
        if bounds is None:
            continue
        x1, y1, x2, y2 = (int(v) for v in bounds.groups())
        area = max(0, x2 - x1) * max(0, y2 - y1)
        if area < 2000:
            continue
        if best is None or area > best[0]:
            best = (area, (x1 + x2) // 2, (y1 + y2) // 2)
    if best is None:
        return False
    adb(
        "shell",
        "input",
        "tap",
        str(best[1]),
        str(best[2]),
        check=False,
    )
    print("tap", label, best[1], best[2])
    return True


def tap_node(xml: str, label: str) -> bool:
    for node in re.findall(r"<node\b[^>]*>", xml):
        if f'content-desc="{label}"' not in node and f'text="{label}"' not in node:
            continue
        bounds = re.search(
            r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',
            node,
        )
        if bounds is None:
            continue
        x1, y1, x2, y2 = (int(v) for v in bounds.groups())
        adb(
            "shell",
            "input",
            "tap",
            str((x1 + x2) // 2),
            str((y1 + y2) // 2),
            check=False,
        )
        print("tap", label)
        return True
    return False


def dismiss(xml: str) -> bool:
    labels = ("SKIP", "CONTINUE", "GOT IT", "NOT NOW", "MAYBE LATER", "SKIP ALL TIPS")
    if not any(f'"{label}"' in xml for label in labels):
        return False
    # Cards slide in. Read the bounds again once they have settled, or the
    # tap lands on the button above (the Play Games card's SIGN IN).
    time.sleep(1.0)
    xml = screen_text() or xml
    for label in labels:
        if tap_node(xml, label):
            return True
    return False


def on_hub(xml: str) -> bool:
    """Town hub with its action card (1.15 bar: HEROES · ESSENCE · FIGHT · MAP · SHOP)."""
    return (
        ("ENTER DUNGEON" in xml or "GEAR" in xml or "Next job" in xml)
        and "CHOOSE SAVE" not in xml
        and "Return to town?" not in xml
        and "Back up your save?" not in xml
    )


def wait_any(labels: tuple[str, ...], timeout: float = 40) -> str:
    deadline = time.time() + timeout
    last = ""
    while time.time() < deadline:
        xml = screen_text()
        if not xml:
            time.sleep(0.4)
            continue
        last = xml
        if any(label in xml for label in labels):
            return xml
        if dismiss(xml):
            time.sleep(0.7)
            continue
        time.sleep(0.4)
    print("wait missed", labels)
    _print_labels(last)
    return ""


def _print_labels(xml: str) -> None:
    found: list[str] = []
    for node in re.findall(r"<node\b[^>]*>", xml):
        for key in ("content-desc", "text"):
            match = re.search(rf'{key}="([^"]+)"', node)
            if match and match.group(1) not in found:
                found.append(match.group(1))
    print("screen:", " | ".join(found[:20]))


def screencap(name: str) -> None:
    RAW.mkdir(parents=True, exist_ok=True)
    dest = RAW / name
    raw = subprocess.run(
        ["adb", "-s", SERIAL, "exec-out", "screencap", "-p"],
        check=True,
        capture_output=True,
    ).stdout
    # A clean exec-out PNG already has the real signature. Only undo a
    # Windows CRLF translation, then put the signature's CR back.
    if not raw.startswith(b"\x89PNG\r\n\x1a\n"):
        raw = raw.replace(b"\r\n", b"\n")
        if raw.startswith(b"\x89PNG\n\x1a\n"):
            raw = b"\x89PNG\r\n\x1a\n" + raw[len(b"\x89PNG\n\x1a\n") :]
    if not raw.startswith(b"\x89PNG"):
        raise SystemExit(f"screencap was not a PNG ({len(raw)} bytes) for {name}")
    dest.write_bytes(raw)
    print("wrote", dest.name, dest.stat().st_size)


def open_played_slot(timeout: float = 35) -> None:
    """Title → CONTINUE → SAVE 1. The hub animates, so the dump often goes blank."""
    deadline = time.time() + timeout
    opened = False
    while time.time() < deadline:
        xml = screen_text()
        if opened and not xml:
            time.sleep(2.0)
            return
        if not xml:
            time.sleep(0.4)
            continue
        if "Welcome back" in xml or 'text="NICE"' in xml or 'content-desc="NICE"' in xml:
            return
        if on_hub(xml):
            return
        if "CHOOSE SAVE" in xml:
            if tap_save_one(xml):
                opened = True
                time.sleep(2.0)
            continue
        if dismiss(xml):
            time.sleep(1.0)
            continue
        time.sleep(0.4)
    if not opened:
        raise SystemExit("could not open SAVE 1")


def shoot_first_minute() -> None:
    print("inject first minute")
    inject(FIRST)
    if not wait_fight():
        raise SystemExit("first-minute save never reached a fight")
    time.sleep(0.8)
    screencap("01_combat_a.png")
    time.sleep(3.0)
    screencap("02_combat_b.png")
    # Shot 3 is the chase line on the same fight. Stay in the cave: no
    # LEAVE, no hub, no ENTER DUNGEON in the lead.
    time.sleep(4.0)
    screencap("03_hub_today.png")


def showcase_for_shoot(bosses: int, stay_in_town: bool = False) -> Path:
    """Hub save that survives a second phone load without moving the clock.

    showcase_stable.json was already passed through stateFromJson, so opening
    it does not add heroes or restamp lastUpdated. Boss kills are the only
    knob: 0 keeps Ascend off the gear and map shots, 4 makes Ascend real.
    """
    if not STABLE.exists():
        raise SystemExit(
            "missing showcase_stable.json — run: "
            "flutter test tool/store_listing/export_showcase_save_test.dart "
            "--name \"export load-stable\""
        )
    data = json.loads(STABLE.read_text(encoding="utf-8"))
    data["bossVictories"] = bosses
    depth = data.get("metaDepth")
    if isinstance(depth, dict):
        depth["pendingHeroReveals"] = []
        data["metaDepth"] = depth
    if stay_in_town:
        # Away time on the hub walks into the last cave by default, and a
        # live fight is never calm enough for Welcome Back (its summary
        # expires after 14 s). Stay in town so the card opens on the hub.
        data["autoCaveOnLeave"] = False
    dest = LISTING / "preview" / "_showcase_shoot.json"
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_text(json.dumps(data, separators=(",", ":")), encoding="utf-8")
    return dest


def shoot_showcase() -> None:
    # Flutter still animates, but system scales stop the dump from waiting forever.
    for key in (
        "animator_duration_scale",
        "transition_animation_scale",
        "window_animation_scale",
    ):
        adb("shell", "settings", "put", "global", key, "0", check=False)
    print("inject showcase hub")
    inject(showcase_for_shoot(0), ahead_minutes=30)
    open_played_slot()
    time.sleep(1.0)
    # HEROES opens the gear sheet (GEAR · BAG · MERGE · ROSTER tabs).
    xml = screen_text()
    if not tap_exact(xml, "HEROES"):
        adb("shell", "input", "tap", "108", "2202", check=False)
        print("tap HEROES fallback")
    time.sleep(1.6)
    screencap("04_gear.png")
    xml = screen_text()
    if not tap_exact(xml, "ROSTER"):
        adb("shell", "input", "tap", "896", "505", check=False)
        print("tap ROSTER fallback")
    time.sleep(1.2)
    screencap("05_party.png")
    adb("shell", "input", "keyevent", "4", check=False)
    time.sleep(1.2)
    # World Path is the MAP tab (PATH · ENDGAME).
    xml = screen_text()
    if not tap_exact(xml, "MAP"):
        adb("shell", "input", "tap", "756", "2202", check=False)
        print("tap MAP fallback")
    time.sleep(2.0)
    screencap("06_path.png")
    adb("shell", "input", "keyevent", "4", check=False)
    time.sleep(1.0)

    print("inject showcase welcome-back")
    inject(showcase_for_shoot(4, stay_in_town=True), ahead_minutes=-180)
    # Three hours of offline replay keeps "Loading" up for a while.
    xml = wait_any(("WELCOME BACK", "Welcome back"), timeout=120)
    if not xml:
        raise SystemExit("Welcome Back never opened")
    time.sleep(1.2)
    screencap("07_return.png")

    # Welcome Back's main button is ENTER DUNGEON, so dismissing it walks
    # into a fight. Load the same hub a minute ahead so the card is gone,
    # then open ASCEND on the hub.
    print("inject showcase ascend")
    inject(showcase_for_shoot(4), ahead_minutes=30)
    open_played_slot()
    time.sleep(0.8)
    xml = screen_text()
    # 1.15 reads "ASCEND. Ascend 4/4" on the hub card.
    if not (tap_exact(xml, "ASCEND") or tap_exact(xml, "ASCEND.")):
        adb("shell", "input", "tap", "799", "1860", check=False)
        print("tap ASCEND fallback")
    time.sleep(1.4)
    screencap("08_ascend.png")


def main() -> int:
    if not FIRST.exists() or not SHOWCASE.exists() or not STABLE.exists():
        raise SystemExit(
            "missing save json — run: "
            "flutter test tool/store_listing/export_showcase_save_test.dart"
        )
    backup_prefs()
    try:
        shoot_first_minute()
        shoot_showcase()
    finally:
        restore_prefs()
    return 0


if __name__ == "__main__":
    sys.exit(main())
