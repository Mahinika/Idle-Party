"""Shared pieces for the Shorts clip factory (see tool/shorts/README.md).

Stdlib only. ffmpeg and adb must be on PATH. Runs on the owner's Windows PC
(`py -3`) next to the `Samsung_A56` AVD, and on Linux for template tests.
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import time
import urllib.parse
import urllib.request
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SHORTS = ROOT / "tool" / "shorts"
OUT = ROOT / "tool" / "out" / "shorts"
QUEUE = OUT / "queue"
RAW = OUT / "raw"

PACKAGE = "com.idleparty.app.capture"
PLAY_ID = "com.idleparty.app"
CAPTURE_PORT = 9473
DEFAULT_SERIAL = os.environ.get("ANDROID_SERIAL", "emulator-5554")

FONT_HOOK = "assets/fonts/PressStart2P-Regular.ttf"
FONT_BODY = "assets/fonts/VT323-Regular.ttf"
# CC0 boss track, already used by the Play preview film (docs/TRAILER.md).
MUSIC = "assets/custom/audio/music/boss_fairy.ogg"
MUSIC_DROP_SEC = 15.57

W, H = 1080, 1920
FPS = 30

# Rules from the strategy doc ("Regler för varje klipp").
MAX_HOOK_WORDS = 6
MIN_SEC, MAX_SEC = 7.0, 12.0
CTA_SEC = 2.0
MAX_HASHTAGS = 5
BANNED_TAGS = {"#fyp", "#foryou", "#foryoupage", "#viral"}
CTA_TEXT = "IDLE PARTY\nFree on Google Play"


# ---------------------------------------------------------------- links


def play_link(channel: str, clip_id: str) -> str:
    """Play Store link with an install referrer, so GA4 / Play Console can
    tell which channel and clip brought the install."""
    ref = urllib.parse.urlencode(
        {
            "utm_source": channel,
            "utm_medium": "shorts",
            "utm_campaign": clip_id,
        }
    )
    return (
        f"https://play.google.com/store/apps/details?id={PLAY_ID}"
        f"&referrer={urllib.parse.quote(ref, safe='')}"
    )


# ---------------------------------------------------------------- rules


def check_hook(hook: str) -> None:
    words = hook.split()
    if not words:
        raise ValueError("hook is empty")
    if len(words) > MAX_HOOK_WORDS:
        raise ValueError(f"hook has {len(words)} words (max {MAX_HOOK_WORDS}): {hook!r}")


def check_tags(tags: list[str]) -> list[str]:
    out = []
    for t in tags:
        t = t if t.startswith("#") else f"#{t}"
        if t.lower() in BANNED_TAGS:
            raise ValueError(f"tag {t} is not allowed")
        if t.lower() not in [o.lower() for o in out]:
            out.append(t)
    if not 3 <= len(out) <= MAX_HASHTAGS:
        raise ValueError(f"need 3-{MAX_HASHTAGS} hashtags, got {len(out)}")
    return out


# ---------------------------------------------------------------- capture HTTP


def capture_call(method: str, path: str, body: dict | None = None, timeout=5.0):
    data = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(
        f"http://127.0.0.1:{CAPTURE_PORT}{path}",
        data=data,
        method=method,
        headers={"Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=timeout) as r:
        raw = r.read().decode()
    try:
        return json.loads(raw)
    except json.JSONDecodeError:
        return raw


# ---------------------------------------------------------------- adb


def adb(*args: str, serial: str = DEFAULT_SERIAL, check=True, **kw):
    return subprocess.run(
        ["adb", "-s", serial, *args], check=check, capture_output=True, text=True, **kw
    )


def adb_popen(*args: str, serial: str = DEFAULT_SERIAL):
    return subprocess.Popen(
        ["adb", "-s", serial, *args], stdout=subprocess.PIPE, stderr=subprocess.PIPE
    )


@dataclass
class Take:
    """One raw screen recording plus when the payoff happened in it."""

    preset: str
    path: Path
    payoff_sec: float | None
    duration_sec: float
    slow: float = 1.0
    status_log: list = field(default_factory=list)

    def save_meta(self) -> Path:
        meta = self.path.with_suffix(".json")
        meta.write_text(
            json.dumps(
                {
                    "preset": self.preset,
                    "payoff_sec": self.payoff_sec,
                    "duration_sec": self.duration_sec,
                    "slow": self.slow,
                    "status_log": self.status_log[-40:],
                },
                indent=2,
            )
        )
        return meta


def record_take(
    preset: str,
    *,
    serial: str = DEFAULT_SERIAL,
    wait_payoff: bool = True,
    max_wait: float = 90.0,
    tail: float = 10.0,
    fixed: float = 10.0,
    start_lag: float = 0.4,
    slow: float = 0.5,
) -> Take:
    """Applies [preset] in the capture build and screen-records it.

    With [wait_payoff] the take ends [tail] seconds after the boss dies
    (`/status` bossAlive true -> false). Otherwise it records [fixed] seconds.
    [start_lag] is how long `screenrecord` takes to write its first frame.
    [slow] runs the game at that fraction of the preset speed; the clip
    builder speeds it back up, so the emulator's dropped frames don't show.
    """
    tail = tail / slow
    fixed = fixed / slow
    RAW.mkdir(parents=True, exist_ok=True)
    # The capture server listens on the device; forward the host port to it.
    # (`adb reverse` would claim the device port and the app could not bind.)
    adb("forward", f"tcp:{CAPTURE_PORT}", f"tcp:{CAPTURE_PORT}", serial=serial)
    stamp = time.strftime("%Y%m%d-%H%M%S")
    remote = f"/sdcard/shorts_{stamp}.mp4"
    local = RAW / f"{stamp}_{preset}.mp4"
    limit = int(max_wait + tail + 5) if wait_payoff else int(fixed + 3)
    rec = adb_popen(
        "shell",
        "screenrecord",
        "--bit-rate",
        "16000000",
        "--time-limit",
        str(min(limit, 180)),
        remote,
        serial=serial,
    )
    t0 = time.monotonic()
    time.sleep(0.8)
    def kills() -> int | None:
        try:
            st = capture_call("GET", "/status", timeout=2)
        except OSError:
            return None
        return st.get("bossKills") if isinstance(st, dict) else None

    base = kills()
    if base is None:
        raise SystemExit("capture server not reachable on :9473 (app running? adb forward?)")
    capture_call("POST", "/preset", {"name": preset})
    if slow != 1.0:
        speed = next((p.get("speed", 1.0) for p in capture_call("GET", "/presets")
                      if p.get("name") == preset), 1.0)
        capture_call("POST", "/speed", {"scale": max(0.25, speed * slow)})
        slow = max(0.25, speed * slow) / speed
    log = []
    payoff = None
    end_at = t0 + (max_wait if wait_payoff else fixed + 0.8)
    while time.monotonic() < end_at:
        try:
            st = capture_call("GET", "/status", timeout=2)
        except OSError:
            st = {}
        now = time.monotonic() - t0
        log.append({"t": round(now, 2), **(st if isinstance(st, dict) else {})})
        if wait_payoff and payoff is None and isinstance(st, dict):
            if (st.get("bossKills") or 0) > base:
                payoff = now - start_lag
                end_at = time.monotonic() + tail
        time.sleep(0.1)
    adb("shell", "pkill", "-INT", "screenrecord", serial=serial, check=False)
    try:
        rec.wait(timeout=10)
    except subprocess.TimeoutExpired:
        rec.kill()
    time.sleep(1.0)
    adb("pull", remote, str(local), serial=serial)
    adb("shell", "rm", remote, serial=serial, check=False)
    take = Take(preset, local, payoff, probe_duration(local), slow, log)
    take.save_meta()
    return take


def load_take(path: Path) -> Take:
    meta = json.loads(path.with_suffix(".json").read_text())
    return Take(meta["preset"], path, meta.get("payoff_sec"), meta["duration_sec"])


# ---------------------------------------------------------------- ffmpeg


def need_ffmpeg() -> None:
    if not shutil.which("ffmpeg") or not shutil.which("ffprobe"):
        raise SystemExit("ffmpeg/ffprobe not on PATH")


def probe_duration(path: Path) -> float:
    out = subprocess.run(
        [
            "ffprobe",
            "-v",
            "error",
            "-show_entries",
            "format=duration",
            "-of",
            "default=nk=1:nw=1",
            str(path),
        ],
        capture_output=True,
        text=True,
        check=True,
    ).stdout.strip()
    return float(out)


def ff_path(p: Path | str) -> str:
    """Path for use inside an ffmpeg filter string (relative to ROOT, forward
    slashes, colons escaped) so Windows drive letters don't break filters."""
    p = Path(p)
    if not p.is_absolute():
        p = ROOT / p
    try:
        p = p.resolve().relative_to(ROOT)
    except ValueError:
        pass
    return p.as_posix().replace(":", r"\:").replace("'", r"\'")


def run_ffmpeg(args: list[str]) -> None:
    cmd = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", *args]
    subprocess.run(cmd, check=True, cwd=ROOT)
