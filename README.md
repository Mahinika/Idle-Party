# Idle Party

[![CI](https://github.com/Mahinika/Idle-Party/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/Mahinika/Idle-Party/actions/workflows/ci.yml)
[![Google Play](https://img.shields.io/badge/Google_Play-com.idleparty.app-34A853?logo=googleplay&logoColor=white)](https://play.google.com/store/apps/details?id=com.idleparty.app)
[![Flutter 3.47.9](https://img.shields.io/badge/Flutter-3.47.9-02569B?logo=flutter&logoColor=white)](.flutter-version)
[![Code: MIT](https://img.shields.io/badge/code-MIT-blue)](LICENSE)
[![Art: all rights reserved](https://img.shields.io/badge/art-all_rights_reserved-lightgrey)](LICENSE-ASSETS.md)

**Your party walks real dungeon floors and keeps fighting while the app is closed.**

Idle Party is a portrait Android idle RPG. Install from Google Play — not from GitHub.

**[Get it on Google Play](https://play.google.com/store/apps/details?id=com.idleparty.app)** · `com.idleparty.app`

**Latest Play release: 1.16.0 (254)**, sent to production on 2026-12-06 (tag [`v1.16.0`](https://github.com/Mahinika/Idle-Party/releases/tag/v1.16.0)). Play status and history: [docs/PLAY_STORE.md](docs/PLAY_STORE.md). `pubspec.yaml` and `ChangelogCatalog.currentVersion` in `lib/core/changelog.dart` carry the version on `main`. In-game What's New is that catalog (`MENU → INFO → PATCH NOTES`); Play's notes are in `.github/play/`. Merge notes are in [CHANGELOG.md](CHANGELOG.md).

<p align="center">
  <img src="tool/art_backups/app_icon.png" alt="Idle Party app icon" width="160" />
</p>

### Screenshots (A56 goldens)

Current phone frames from the test suite (`360×780`):

<p align="center">
  <img src="test/goldens/after/home_shell_fight_a56.png" alt="Home fight on Samsung A56 (5 heroes)" width="220" />
  <img src="test/goldens/after/home_shell_split_a56.png" alt="Home shell on A56" width="220" />
  <img src="test/goldens/after/welcome_back_a56.png" alt="Welcome Back on A56" width="220" />
</p>

<p align="center">
  <img src="assets/custom/heroes/knight.png" alt="Warrior" height="64" />
  <img src="assets/custom/heroes/rogue.png" alt="Rogue" height="64" />
  <img src="assets/custom/heroes/wizard.png" alt="Mage" height="64" />
  <img src="assets/custom/heroes/healer.png" alt="Healer" height="64" />
</p>

Art in the game is owned and lives under `assets/custom/`. In-game text is English.

Orientation for contributors: [docs/game-intelligence/PROJECT_ARCHITECTURE.md](docs/game-intelligence/PROJECT_ARCHITECTURE.md) · [ROADMAP.md](ROADMAP.md) · [docs/TESTING.md](docs/TESTING.md).

## What you do

- **Fight on the floor.** The party walks the hall, opens gates, and clears chambers. The fight is the live sim, including while the app is closed in a cave.
- **One party.** A new game starts with 3 heroes. The fourth joins at the first Ascend. A fifth slot unlocks at AL2. Ten classes, 31 specs. Race locks after New Game START.
- **Fifteen caves.** Sandy Caverns through Mothveil Hollow. The hub map is PATH.
- **Come back.** The cave keeps fighting while the app is closed. The hub pays gold. Welcome Back shows what the absence earned. An optional watch **triples** that trip’s loot (×3, with a floor and a cap). Ad-free pays the same without the video. Scroll of Rest is a separate ×3 gold ticket.
- **Gear and gold.** HEROES wears budget upgrades (AUTO EQUIP, on by default). TRAIN, CAMP, and MARKET sit under the fight. Town MARKET opens the listings.
- **Endgame when every active hero is Lv100.** KEY, Gauntlet, Farm Rift, Ranked Greater Rift, and Ashen Crown. Craft Trial is under MENU → CRAFT, not a hub hunt.
- **Ascend.** Hero levels, open caves, essence, relics, pets, and shop buys stay. Wallet gold, worn drops, and floor progress reset. Cap is AL20.
- **Optional ads and shop.** Rewarded ads are opt-in buttons (SCROLLS tickets, WISP gold, Welcome Back, CAMP, quest reroll, wipe revive). SHOP sells Ad-free, Long Away, and Supporter, plus Cinder pouch and Season pass premium once Play lists them.

Tabs on the phone: HEROES, ESSENCE, FIGHT, MAP, and SHOP. MENU is the top button. Early on, only HEROES and FIGHT show; ESSENCE, MAP, and SHOP appear after the first boss. God Hand is a long-press on the fight, or the fist.

Next priorities: [ROADMAP.md](ROADMAP.md). The year plan is [docs/YEAR_ROADMAP.md](docs/YEAR_ROADMAP.md). Week jobs are in `docs/weeks/`.

## Build, run, test

Portrait Android is the product. Web is a fallback, not a release.
Flutter **3.47.9** is pinned in `.flutter-version`. Cloud agents and a fresh
machine install that SDK with `tool/ci/install_flutter_pinned.sh`.

```bash
bash tool/ci/install_flutter_pinned.sh
flutter pub get
flutter analyze lib test --no-fatal-infos
```

**Agents and local dev** run analyze plus **targeted** tests for the batch they touch. **CI** runs the full suite:

```bash
flutter test --exclude-tags sim
```

The `sim` tag is the nightly balance run (`sim-nightly.yml`), not a missing check. See [docs/TESTING.md](docs/TESTING.md).

Phone look is the Samsung A56 (1080×2340 at 480 dpi, so 360×780):

```bash
flutter emulators --launch Samsung_A56
flutter run
```

Use the device id from `flutter devices` when it is not `emulator-5554`.

A local release APK, debug-signed when `android/key.properties` is absent:

```bash
flutter build apk --release
```

Do not upload an AAB unless you mean to ship that build. Signing for Play is in [docs/PLAY_STORE.md](docs/PLAY_STORE.md).

Saves are on-device (`SharedPreferences`, five slots). Package `com.idleparty.app`.

Privacy: [docs/PRIVACY.md](docs/PRIVACY.md).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Agents also read [AGENTS.md](AGENTS.md).

## License

Game code is [MIT](LICENSE). Art, audio, and other assets are covered by
[LICENSE-ASSETS.md](LICENSE-ASSETS.md): Idle Party's own art under
`assets/custom/` is all rights reserved, and the few third-party parts (LPC
sprite layers, OFL fonts) keep their own licenses. Do not add sprites, audio,
or code from other games.
