# Shorts clip factory

Records highlight moments in the capture build on the `Samsung_A56` emulator
and turns them into finished YouTube Shorts / TikTok clips. Nothing is
published without the owner's approval.

## Rules every clip follows

From the channel strategy (Dec 2026), enforced by the scripts:

- Payoff in the first 0.5 s: takes are cut 0.3 s before the boss dies
  (`/status` tells the recorder when).
- Hook text at most 6 words (`check_hook`), big pixel font at the top.
- 7–12 s, loopable (the last 0.3 s fades into the first frame).
- CTA in the last 2 s: "IDLE PARTY / Free on Google Play".
- 3–5 hashtags, no `#fyp` and friends. Words "idle RPG" / "pixel art" in the
  caption.
- Max one clip per day per channel (`upload_youtube.py` schedules).
- No tutorial UI: capture builds never show coach or tutorial lines, and
  presets hide the HUD.
- Real gameplay only, so `containsSyntheticMedia` is false.

Music is the CC0 boss track the Play preview already uses
(`assets/custom/audio/music/boss_fairy.ogg`), with its drop on the payoff.

## Setup (once, on the PC with the emulator)

1. Build and install the capture APK (`docs/film-mode.md`):
   `flutter build apk --debug --flavor capture -t lib/main_capture.dart --dart-define=CAPTURE=true`
   then `adb install -r build/app/outputs/flutter-apk/app-capture-debug.apk`.
2. Start it, START a save, enter any cave.
3. `ffmpeg` and `adb` on PATH.

## Make clips

```
py -3 tool/shorts/factory.py recipes            # what can be made
py -3 tool/shorts/factory.py make lv1-vs-lv100  # record + build + queue
py -3 tool/shorts/factory.py make --all
py -3 tool/shorts/factory.py list
```

Each clip lands in `tool/out/shorts/queue/<date>-<recipe>/` (git-ignored)
with the mp4, `poster.png`, `captions.md` and `clip.json` (status `draft`).
Raw takes stay in `tool/out/shorts/raw/` with a `.json` sidecar, so a clip
can be rebuilt without recording again:

```
py -3 tool/shorts/factory.py build one-hit-boss --take tool/out/shorts/raw/<take>.mp4
```

Recipes live in `recipes.json`; presets in `lib/capture/film_presets.dart`.
Templates in `make_clip.py`: `payoff`, `versus` (two takes stacked) and
`montage` (one beat per take).

## Approve and publish

```
py -3 tool/shorts/factory.py approve <clip>       # only after the owner says yes
py -3 tool/shorts/upload_youtube.py upload        # schedules one per day, 18:00
py -3 tool/shorts/factory.py tiktok <clip>        # caption to paste in TikTok
```

YouTube setup is in the docstring of `upload_youtube.py` (free OAuth client,
one-time login). Until YouTube's free API audit passes, API uploads stay
private: use `--private` and set the schedule in YouTube Studio.

TikTok has no API access yet, so clips are posted through TikTok Studio in
the browser. Captions have no links; the bio link carries
`utm_source=tiktok`.

## Tracked links

`play_link(channel, clip)` builds the Play link with an install referrer:
`utm_source=<youtube|tiktok>&utm_medium=shorts&utm_campaign=<clip id>`.
Play Console (acquisition) and GA4 (`first_open` campaign) read it.
