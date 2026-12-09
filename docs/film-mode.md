# Film mode (capture flavor)

Debug-only tooling for recording real combat for YouTube Shorts. It never
ships in the Play `prod` release and is gated at compile time.

## Build

### Android (Shorts on device)

```bash
flutter build apk --debug \
  --flavor capture \
  -t lib/main_capture.dart \
  --dart-define=CAPTURE=true
```

(`FILM_CAPTURE=true` is accepted too.)

### Web (recording robot)

The repo already builds for web. Use the same compile gate and capture entry:

```bash
flutter run -d chrome \
  -t lib/main_capture.dart \
  --dart-define=CAPTURE=true
```

- Isolated `icap_` SharedPreferences / localStorage; production save keys are not used.
- Firebase and cloud save stay off (same hooks as Android).
- Localhost HTTP is **not** available on web (no `dart:io`); drive the robot through
  `WebClickBridge` / semantics and the SETTINGS capture panel.

- Package: `com.idleparty.app.capture` (isolated save prefix `icap_`).
- Firebase Analytics and Crashlytics are not initialized.
- Cloud save does not run.

Play release continues to use:

```bash
flutter build appbundle --release --flavor prod
```

## Open the panel

1. Install the capture APK on a device/emulator.
2. MORE → SETTINGS — scroll to **CAPTURE (isolated save)** (only with the define above).
3. Optional: long-press the settings sheet title elsewhere in dev builds is unchanged;
   the capture block is always in SETTINGS when active.

## Recording tips

- **START BOSS SCENE** — pick zone + layout seed, drops you on the zone boss floor
  with a max-level party (in-memory only; no durable save while the scene runs).
- **ARM BURST ON NEXT KILL** — uses real loot rolls and ground drops at the chosen rarity.
- Speed slider: **0.25×** slow-mo through **4×** fast-forward (sim dt; real VFX/SFX).
- **Hide HUD** / **Lock camera on boss** / zoom slider (up to 2× in, crisp pixel scaling).
- **Crit display** — hide gutter CRIT spam or keep large crit payoffs only.

## HTTP (localhost only)

With `adb forward tcp:9473 tcp:9473` (the server runs on the device):

| Method | Path | Body (JSON) |
|--------|------|-------------|
| `POST` | `/scene` | `zone`, `seed`, `invulnerable`, `winnable` |
| `POST` | `/burst` | `rarity`, `count` |
| `POST` | `/speed` | `scale` |
| `POST` | `/hud` | `hidden` |
| `POST` | `/crit` | `mode` (0 hide, 1 big only) |
| `POST` | `/camera` | `lockBoss`, `zoomCols` |
| `GET` | `/zones` | zone id list |
| `POST` | `/preset` | `name` (see `lib/capture/film_presets.dart`) |
| `GET` | `/presets` | preset list as JSON |
| `GET` | `/status` | `bossAlive`, `enemiesAlive`, `zone`, `preset`, … |

`/scene` also takes `heroLevel` (null = max level) for the weak half of a
before/after clip. Scenes open the chosen zone in memory, so a fresh capture
save can film any cave.

## Shorts presets and the clip factory

A preset sets zone, seed, party level, speed, HUD, crit mode, camera and an
optional loot burst in one call (also SETTINGS → **Shorts preset** →
**PLAY PRESET**). With **Hide HUD** on, the home layout shows only the cave:
no top bar, seam, gold panel, prompts or nav. Coach and tutorial lines never
show in a capture build.

`tool/shorts/` turns presets into finished clips; see `tool/shorts/README.md`.

Binding is `127.0.0.1:9473` only.

## Safety

- No economy, save-format, or Remote Config hooks.
- `FilmPersistGate` blocks durable writes during a scene; production `idle_party_*` keys
  are not used by `CaptureGameStorage`.