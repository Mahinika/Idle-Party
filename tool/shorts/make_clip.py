"""Turn raw capture takes into finished 9:16 Shorts.

Templates (all 1080x1920, 30 fps, 7-12 s, loopable, CTA in the last 2 s):

  payoff   one take, starts 0.3 s before the boss dies
  versus   two takes stacked (weak party on top, max party below)
  montage  one short beat from each take (zone tour)

    py -3 tool/shorts/make_clip.py payoff  --take RAW.mp4 --hook "One hit boss" --out clip.mp4
    py -3 tool/shorts/make_clip.py versus  --take A.mp4 --take B.mp4 --labels "LEVEL 1" "LEVEL 100" ...
    py -3 tool/shorts/make_clip.py montage --take a.mp4 --take b.mp4 ... --beat 0.7

A take is a raw recording from `factory.py record` (it has a .json sidecar
with the payoff time). Without a sidecar, --start picks the cut.
"""

from __future__ import annotations

import argparse
import json
import tempfile
from pathlib import Path

import shorts_lib as L

LEAD = 0.3  # seconds of build-up before the payoff frame
LOOP_FADE = 0.3
BG = "0x14110f"

ZONE_NAMES = {
    "sandy": "Sandy Caverns",
    "goblin": "Goblin's Hideout",
    "king": "King's Fort",
    "underworld": "Underworld",
    "dead": "City of Dead",
    "hell": "Hell's Gate",
    "crystal": "Crystal Spire",
    "tide": "Sunken Tidehold",
    "ember": "Ashen Vault",
    "grove": "Hollow Grove",
    "storm": "Stormwake Hollow",
    "rime": "Rimeglass Rift",
    "fen": "Blightfen Mire",
    "brass": "Brassvault Deep",
    "veil": "Mothveil Hollow",
}


def take_meta(path: Path) -> dict:
    meta = path.with_suffix(".json")
    return json.loads(meta.read_text()) if meta.exists() else {}


def take_slow(path: Path) -> float:
    """Game speed factor the take was recorded at (0.5 = half speed, played
    back 2x so the emulator's dropped frames don't show)."""
    return float(take_meta(path).get("slow") or 1.0)


def take_start(path: Path, fallback: float, lead: float = LEAD) -> float:
    """Raw-file second to cut from: [lead] output seconds before the payoff."""
    payoff = take_meta(path).get("payoff_sec")
    if payoff is not None:
        return max(0.0, float(payoff) - lead / take_slow(path))
    return fallback


def seg(i: int, path: Path, start_raw: float, out_len: float, tail: str) -> str:
    """One input cut to [out_len] output seconds at normal game speed."""
    slow = take_slow(path)
    return (f"[{i}:v]trim=start={start_raw:.3f}:duration={out_len / slow:.3f},"
            f"setpts=(PTS-STARTPTS)*{slow:.4f},fps={L.FPS},{tail}")


def usable(path: Path, start_raw: float) -> float:
    """Output seconds available after [start_raw]."""
    return (L.probe_duration(path) - start_raw) * take_slow(path)


def fit(w: int, h: int) -> str:
    """Scale to width, centre-crop or pad to w x h."""
    return (
        f"scale={w}:-2:flags=neighbor,"
        f"crop={w}:'min(ih,{h})':0:'(ih-min(ih,{h}))/2',"
        f"pad={w}:{h}:0:'({h}-ih)/2':color={BG},setsar=1"
    )


class Text:
    """drawtext lines via textfile= so no escaping of user text is needed."""

    def __init__(self, tmp: Path):
        self.tmp = tmp
        self.n = 0

    def line(self, text, *, y, size, font=L.FONT_HOOK, color="white",
             enable=None, border=6, box=False):
        self.n += 1
        f = self.tmp / f"t{self.n}.txt"
        f.write_text(text, encoding="utf-8")
        parts = [
            f"fontfile='{L.ff_path(font)}'",
            f"textfile='{L.ff_path(f)}'",
            f"fontsize={size}",
            f"fontcolor={color}",
            "x=(w-text_w)/2",
            f"y={y}",
            f"borderw={border}",
            "bordercolor=black",
        ]
        if box:
            parts += ["box=1", "boxcolor=black@0.55", "boxborderw=24"]
        if enable:
            parts.append(f"enable='{enable}'")
        return "drawtext=" + ":".join(parts)


HOOK_CHARS = 15  # Press Start 2P at 64 px is ~64 px a glyph on 1080 px


def wrap_hook(hook: str) -> list[str]:
    """Greedy wrap so no line is wider than the frame."""
    lines: list[str] = []
    for word in hook.upper().split():
        if lines and len(lines[-1]) + 1 + len(word) <= HOOK_CHARS:
            lines[-1] += " " + word
        else:
            lines.append(word)
    return lines


def hook_size(lines: list[str]) -> int:
    longest = max(len(ln) for ln in lines)
    return min(64, (L.W - 80) // max(longest, 1))


def finish(fc: list[str], base: str, length: float, hook: str, txt: Text,
           hook_y: int = 170, extra: list[str] | None = None) -> tuple[str, float]:
    """Loop seam + hook + CTA on [base] of [length] s. Returns (graph, total)."""
    total = length - LOOP_FADE
    cta_at = total - L.CTA_SEC
    fc += [
        f"[{base}]split[la][lb]",
        f"[la]trim={LOOP_FADE}:{length},setpts=PTS-STARTPTS[body]",
        f"[lb]trim=0:{LOOP_FADE},setpts=PTS-STARTPTS[head]",
        f"[body][head]xfade=transition=fade:duration={LOOP_FADE}:"
        f"offset={length - 2 * LOOP_FADE:.3f}[looped]",
    ]
    draws = []
    lines = wrap_hook(hook)
    size = hook_size(lines)
    for i, ln in enumerate(lines):
        draws.append(txt.line(ln, y=hook_y + i * int(size * 1.45), size=size,
                              enable=f"lt(t,{cta_at:.3f})"))
    draws += extra or []
    cta = f"gte(t,{cta_at:.3f})"
    draws += [
        f"drawbox=x=0:y=0:w=iw:h=ih:color=black@0.55:t=fill:enable='{cta}'",
        txt.line("IDLE PARTY", y="(h/2)-170", size=88, enable=cta, border=8),
        txt.line("Free on Google Play", y="(h/2)-20", size=96,
                 font=L.FONT_BODY, color="0xffd27a", enable=cta),
        txt.line("Search: Idle Party", y="(h/2)+90", size=64,
                 font=L.FONT_BODY, enable=cta),
    ]
    fc.append("[looped]" + ",".join(draws) + "[vout]")
    return ";".join(fc), total


def music_args(n_inputs: int, total: float, music_start: float) -> tuple[list[str], str]:
    a = n_inputs
    graph = (
        f"[{a}:a]atrim=start={music_start:.3f}:duration={total:.3f},"
        f"asetpts=PTS-STARTPTS,afade=t=in:d=0.05,"
        f"afade=t=out:st={max(0, total - 0.5):.3f}:d=0.5,"
        f"loudnorm=I=-14:TP=-1:LRA=11,aresample=48000[aout]"
    )
    return ["-i", L.MUSIC], graph


def render(inputs: list[Path], graph: str, total: float, out: Path,
           music: bool, music_start: float) -> None:
    args: list[str] = []
    for p in inputs:
        args += ["-i", str(Path(p).resolve())]
    out = Path(out).resolve()
    maps = ["-map", "[vout]"]
    if music:
        margs, agraph = music_args(len(inputs), total, music_start)
        args += margs
        graph = graph + ";" + agraph
        maps += ["-map", "[aout]"]
    out.parent.mkdir(parents=True, exist_ok=True)
    L.run_ffmpeg(
        args
        + ["-filter_complex", graph, *maps, "-t", f"{total:.3f}",
           "-r", str(L.FPS), "-c:v", "libx264", "-preset", "slow", "-crf", "18",
           "-pix_fmt", "yuv420p", "-movflags", "+faststart",
           "-c:a", "aac", "-b:a", "192k", "-shortest", str(out)]
    )


def clamp_len(want: float, avail: float) -> float:
    length = min(want, avail) + LOOP_FADE
    if length - LOOP_FADE < L.MIN_SEC:
        raise SystemExit(
            f"take too short: {avail:.1f}s usable, need {L.MIN_SEC}s")
    return min(length, L.MAX_SEC + LOOP_FADE)


def build_payoff(take: Path, hook: str, out: Path, *, seconds=9.0,
                 start=None, music=True) -> float:
    L.check_hook(hook)
    s = start if start is not None else take_start(take, 2.0)
    length = clamp_len(seconds, usable(take, s))
    with tempfile.TemporaryDirectory(dir=L.ROOT / "tool" / "out") as tmp:
        txt = Text(Path(tmp))
        fc = [seg(0, take, s, length, f"{fit(L.W, L.H)}[base]")]
        graph, total = finish(fc, "base", length, hook, txt)
        render([take], graph, total, out, music, L.MUSIC_DROP_SEC - LEAD)
    return total


def build_versus(takes: list[Path], labels: list[str], hook: str, out: Path,
                 *, seconds=9.0, music=True) -> float:
    L.check_hook(hook)
    if len(takes) != 2 or len(labels) != 2:
        raise SystemExit("versus needs exactly two takes and two labels")
    starts = [take_start(t, 1.5) for t in takes]
    avail = min(usable(t, s) for t, s in zip(takes, starts))
    length = clamp_len(seconds, avail)
    half = L.H // 2
    with tempfile.TemporaryDirectory(dir=L.ROOT / "tool" / "out") as tmp:
        txt = Text(Path(tmp))
        fc = []
        for i, (t, s) in enumerate(zip(takes, starts)):
            fc.append(seg(i, t, s, length, f"{fit(L.W, half)}[v{i}]"))
        fc.append("[v0][v1]vstack=inputs=2,"
                  f"drawbox=x=0:y={half - 4}:w=iw:h=8:color=0xffd27a:t=fill[base]")
        labels_draw = [
            txt.line(labels[0], y=half - 120, size=56, color="0xff8a7a", box=True),
            txt.line(labels[1], y=L.H - 150, size=56, color="0x9cff8a", box=True),
        ]
        graph, total = finish(fc, "base", length, hook, txt, hook_y=120,
                              extra=labels_draw)
        render(takes, graph, total, out, music, L.MUSIC_DROP_SEC - 1.0)
    return total


def build_montage(takes: list[Path], hook: str, out: Path, *, beat=0.7,
                  music=True) -> float:
    L.check_hook(hook)
    n = len(takes)
    length = n * beat + LOOP_FADE
    if not L.MIN_SEC <= length - LOOP_FADE <= L.MAX_SEC:
        raise SystemExit(
            f"{n} takes x {beat}s = {n * beat:.1f}s, must be "
            f"{L.MIN_SEC}-{L.MAX_SEC}s; change --beat or the take count")
    with tempfile.TemporaryDirectory(dir=L.ROOT / "tool" / "out") as tmp:
        txt = Text(Path(tmp))
        fc = []
        for i, t in enumerate(takes):
            s = take_start(t, 2.0, lead=beat * 0.6)
            zone = json.loads(t.with_suffix(".json").read_text())["preset"] \
                if t.with_suffix(".json").exists() else ""
            name = ZONE_NAMES.get(zone.removeprefix("tour_"), "")
            label = txt.line(name.upper(), y=L.H - 260, size=44, box=True) \
                if name else "null"
            fc.append(seg(i, t, s, beat, f"{fit(L.W, L.H)},{label}[m{i}]"))
        # first beat again at the end so the loop seam has frames to fade into
        fc.append("".join(f"[m{i}]" for i in range(n))
                  + f"concat=n={n}:v=1:a=0[cat]")
        fc.append(f"[cat]tpad=stop_mode=clone:stop_duration={LOOP_FADE}[base]")
        graph, total = finish(fc, "base", length, hook, txt)
        render(takes, graph, total, out, music, L.MUSIC_DROP_SEC - LEAD)
    return total


def main() -> None:
    L.need_ffmpeg()
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("template", choices=["payoff", "versus", "montage"])
    ap.add_argument("--take", action="append", type=Path, required=True)
    ap.add_argument("--hook", required=True)
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument("--labels", nargs=2, default=["LEVEL 1", "LEVEL 100"])
    ap.add_argument("--seconds", type=float, default=9.0)
    ap.add_argument("--start", type=float)
    ap.add_argument("--beat", type=float, default=0.7)
    ap.add_argument("--no-music", action="store_true")
    a = ap.parse_args()
    (L.ROOT / "tool" / "out").mkdir(parents=True, exist_ok=True)
    music = not a.no_music
    if a.template == "payoff":
        t = build_payoff(a.take[0], a.hook, a.out, seconds=a.seconds,
                         start=a.start, music=music)
    elif a.template == "versus":
        t = build_versus(a.take, a.labels, a.hook, a.out, seconds=a.seconds,
                         music=music)
    else:
        t = build_montage(a.take, a.hook, a.out, beat=a.beat, music=music)
    print(f"{a.out} ({t:.1f}s)")


if __name__ == "__main__":
    main()
