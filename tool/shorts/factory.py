"""Shorts clip factory: record in the capture build, cut, caption, queue.

Nothing here publishes. Clips land in tool/out/shorts/queue/<clip>/ as
`draft`; only `approve` (after the owner says yes) lets upload_youtube.py
touch them.

    py -3 tool/shorts/factory.py recipes                 # list recipes
    py -3 tool/shorts/factory.py make lv1-vs-lv100       # record + build + queue
    py -3 tool/shorts/factory.py make --all              # every recipe
    py -3 tool/shorts/factory.py build lv1-vs-lv100 --take RAW.mp4 [--take ...]
    py -3 tool/shorts/factory.py list                    # queue with status
    py -3 tool/shorts/factory.py approve 20261214-lv1-vs-lv100
    py -3 tool/shorts/factory.py tiktok 20261214-lv1-vs-lv100   # caption to paste

Needs the capture APK on the emulator (docs/film-mode.md), running and on
the cave screen, plus adb and ffmpeg on PATH.
"""

from __future__ import annotations

import argparse
import json
import time
from pathlib import Path

import make_clip
import shorts_lib as L

RECIPES = L.SHORTS / "recipes.json"
CHANNELS = ("youtube", "tiktok")


def recipes() -> dict:
    data = json.loads(RECIPES.read_text(encoding="utf-8"))
    return {r["id"]: r for r in data["recipes"]}


def captions(recipe: dict, clip_id: str) -> dict:
    tags = L.check_tags(recipe["tags"])
    out = {}
    for ch in CHANNELS:
        link = L.play_link(ch, clip_id)
        if ch == "youtube":
            title = recipe["title"]
            if "#shorts" not in title.lower():
                title = f"{title} #Shorts"
            if len(title) > 100:
                raise ValueError(f"YouTube title over 100 chars: {title}")
            desc = (
                f"{recipe['line']}\n\n"
                f"Idle Party is a free idle RPG for Android: a pixel art party "
                f"that fights while you're away.\n"
                f"Play free: {link}\n\n" + " ".join(tags)
            )
            out[ch] = {"title": title, "description": desc, "tags": [t[1:] for t in tags]}
        else:
            # TikTok has no clickable links in captions; the bio link carries
            # utm_source=tiktok. Keep the text short.
            text = f"{recipe['line']} Idle RPG, free on Google Play. " + " ".join(tags)
            out[ch] = {"caption": text, "bio_link": link}
    return out


def clip_dir(clip_id: str) -> Path:
    return L.QUEUE / clip_id


def record_recipe(recipe: dict) -> list[Path]:
    takes = []
    for t in recipe["takes"]:
        print(f"  recording {t['preset']} ...", flush=True)
        take = L.record_take(
            t["preset"],
            wait_payoff=t.get("wait_payoff", True),
            fixed=t.get("fixed", 10.0),
            slow=t.get("slow", 0.5),
        )
        if t.get("wait_payoff", True) and take.payoff_sec is None:
            print(f"  ! no boss kill seen in {t['preset']}; cutting from 2 s")
        takes.append(take.path)
    return takes


def build_recipe(recipe: dict, takes: list[Path], clip_id: str) -> Path:
    d = clip_dir(clip_id)
    d.mkdir(parents=True, exist_ok=True)
    out = d / f"{clip_id}.mp4"
    tpl = recipe["template"]
    if tpl == "payoff":
        total = make_clip.build_payoff(
            takes[0], recipe["hook"], out,
            seconds=recipe.get("seconds", 9.0), start=recipe.get("start"))
    elif tpl == "versus":
        total = make_clip.build_versus(
            takes, recipe["labels"], recipe["hook"], out,
            seconds=recipe.get("seconds", 9.0))
    elif tpl == "montage":
        total = make_clip.build_montage(
            takes, recipe["hook"], out, beat=recipe.get("beat", 0.7))
    else:
        raise SystemExit(f"unknown template {tpl}")
    # Poster frame for review: the payoff moment.
    L.run_ffmpeg(["-ss", "0.5", "-i", str(out.resolve()), "-frames:v", "1",
                  "-vf", "scale=540:-1", str((d / "poster.png").resolve())])
    meta = {
        "id": clip_id,
        "recipe": recipe["id"],
        "status": "draft",
        "seconds": round(total, 2),
        "hook": recipe["hook"],
        "takes": [str(p) for p in takes],
        "captions": captions(recipe, clip_id),
        "ai_content": False,  # real gameplay capture, no synthetic media
        "created": time.strftime("%Y-%m-%d %H:%M"),
        "published": {},
    }
    (d / "clip.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
    write_caption_md(d, meta)
    print(f"  -> {out} ({total:.1f}s), status draft")
    return out


def write_caption_md(d: Path, meta: dict) -> None:
    yt, tt = meta["captions"]["youtube"], meta["captions"]["tiktok"]
    (d / "captions.md").write_text(
        f"# {meta['id']}\n\nHook: {meta['hook']} ({meta['seconds']} s)\n\n"
        f"## YouTube\n\n**{yt['title']}**\n\n{yt['description']}\n\n"
        f"## TikTok\n\n{tt['caption']}\n\nBio link: {tt['bio_link']}\n",
        encoding="utf-8",
    )


def load_meta(clip_id: str) -> dict:
    return json.loads((clip_dir(clip_id) / "clip.json").read_text(encoding="utf-8"))


def save_meta(meta: dict) -> None:
    (clip_dir(meta["id"]) / "clip.json").write_text(
        json.dumps(meta, indent=2), encoding="utf-8")


def cmd_make(a) -> None:
    rs = recipes()
    ids = list(rs) if a.all else a.recipe
    for rid in ids:
        r = rs[rid]
        clip_id = f"{time.strftime('%Y%m%d')}-{rid}"
        print(f"{clip_id}")
        build_recipe(r, record_recipe(r), clip_id)


def cmd_build(a) -> None:
    r = recipes()[a.recipe[0]]
    clip_id = a.id or f"{time.strftime('%Y%m%d')}-{r['id']}"
    build_recipe(r, a.take, clip_id)


def cmd_list(_a) -> None:
    if not L.QUEUE.exists():
        print("queue empty")
        return
    for d in sorted(L.QUEUE.iterdir()):
        f = d / "clip.json"
        if f.exists():
            m = json.loads(f.read_text(encoding="utf-8"))
            pub = ", ".join(f"{k}:{v}" for k, v in m.get("published", {}).items())
            print(f"{m['id']:40} {m['status']:10} {m['seconds']:5}s  {pub}")


def cmd_approve(a) -> None:
    for cid in a.clip:
        m = load_meta(cid)
        m["status"] = "approved"
        m["approved_at"] = time.strftime("%Y-%m-%d %H:%M")
        save_meta(m)
        print(f"{cid} approved")


def cmd_tiktok(a) -> None:
    m = load_meta(a.clip[0])
    if m["status"] not in ("approved", "published"):
        raise SystemExit(f"{m['id']} is {m['status']}, not approved")
    print(m["captions"]["tiktok"]["caption"])


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("recipes")
    p = sub.add_parser("make")
    p.add_argument("recipe", nargs="*")
    p.add_argument("--all", action="store_true")
    p = sub.add_parser("build")
    p.add_argument("recipe", nargs=1)
    p.add_argument("--take", action="append", type=Path, required=True)
    p.add_argument("--id")
    sub.add_parser("list")
    p = sub.add_parser("approve")
    p.add_argument("clip", nargs="+")
    p = sub.add_parser("tiktok")
    p.add_argument("clip", nargs=1)
    a = ap.parse_args()
    if a.cmd == "recipes":
        for rid, r in recipes().items():
            print(f"{rid:20} {r['template']:8} {r['hook']}")
        return
    L.need_ffmpeg()
    {"make": cmd_make, "build": cmd_build, "list": cmd_list,
     "approve": cmd_approve, "tiktok": cmd_tiktok}[a.cmd](a)


if __name__ == "__main__":
    main()
