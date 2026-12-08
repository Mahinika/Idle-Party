# Changelog (main merges)

Short human notes for each merge to `main`. In-game What's New stays
`lib/core/changelog.dart` (`ChangelogCatalog`).

Add one bullet under `[Unreleased]` in every PR that targets `main`. CI
checks that this file changed.

## [Unreleased]

- Ads: after a rewarded ad fails to load, background retries now wait 30 seconds, doubling to 10 minutes, instead of trying again on every offer and dismiss. A tap still tries once. `rewarded_load_fail` also reports the AdMob error code.
- Analytics: TIP A FRIEND now sends `friend_invite_share`, `friend_code_apply` (typed or Play install link, with status) and `friend_invite_paid`, so invites can be counted in Firebase. No save, reward or UI change.
- Reminders: the ping card now appears once the first boss is down (it waited for a second cave visit), and an opted-in player who stops opening the game gets one reminder after 3 days and one after 7 days at 19:00, then nothing more. Opening the game cancels both. Still opt-in, max 2 a day, quiet 22:00 to 08:00.

- Tests: target strip layout tests no longer depend on the week's floor-1 layout. They wake the first pack when every pack starts dormant (failed on all PRs from 2026-12-07).

- CI: docs-only skip no longer applies when tests read the changed path (or a parent directory they scan, such as `docs/weeks`).

- CI: docs-only PRs (docs/**, Markdown, Play whatsnew / fastlane metadata text) skip Flutter analyze/test, Kotlin compile, and the PR app bundle build. `changelog-main` and `release-preflight` are unchanged; pushes to main, release, and test/combined branches still run the full suite.

- Release tooling: `play-upload.yml` upload/promote/set_fraction (halt/resume rollout), `scripts/release_preflight` (Play whatsnew diff vs last tag), CI `release-preflight` on prep PRs, `docs/RELEASE.md`, tag `release-report.md` on GitHub Releases.

## [1.16.0] — 2026-12-06

- Release prep for 1.16.0 (254): version bump, in-game patch notes, Play What's New (en-US, sv-SE), `docs/RELEASE_1.16.0_CHECKLIST.md`.

- CI: fast test tier on `test/combined-**` pushes (~3 min); full suite sharded (3 jobs) on main, release, and non-draft PRs; paper-doll classify only when art paths change; trimmed redundant golden/artifact tests.

- Guided tutorial: boss TIPs wait until TRAIN is done (≤2 modals cave→town); God Hand 5/5 completes on fist tap or ~6.5s fight time and hides on wipe/sheets; duplicate first-climb HUD line deduped.
- CI: SPLIT dock tests tap MARKET/CAMP/Flasks via semantics on 360×640; fight floater shell goldens refreshed after gutter coalesce.
- Combat gutter: pack shouts and cast names stay separate; mitigation/payoff lines still coalesce within 3s. Tutorial tip cards skip arena-sized holes when nudging off spotlight targets.

- Combat gutter: repeat lines on one side coalesce within 3s (counts or summed gold/XP), and each lane keeps the newest 12 lines.
- Tutorial tips: highlight rects follow the on-screen target (e.g. CLAIM QUESTS on the sheet) and the card no longer covers the ring.

- Guided tutorial: a first-session chain step always leaves one next-action line, including on the wrong sheet (MARKET points at TRAIN). The line does not take taps and does not cover the cave gear picture. A modal still hides on OK. No scrim on that line. No Discord prompt while the new-game guide is active.

- Guided tutorial: OK dismisses every chain step card for good (legacy skip reopen keeps `cardDismissed`); step copy names the real control (e.g. Open MARKET…); cards anchor away from the spotlight target; first walk home defers zone/boss celebrate toasts and caps lesson bursts so town square + TRAIN stay to two modals before building tips.

- CI skips draft pull requests. It still runs on pushes to `main`, `master`, `release/**`, and `test/combined-**`, and on pull requests marked ready for review.

- Guided tutorial QA: step cards use OK (dismiss without ending the guide); Skip tutorial and Restart tutorial live in SETTINGS with confirm (Restart ships on Play whenever the guide ever started, even if Remote Config turns tutorial off); legacy skipped saves reopen; contextual lessons cap at two until a floor clear or 20s; one Ascend tip card; calmer scrim; patch notes and ad consent defer during fights and tutorial cards; quiet ping asks after the second dungeon visit on a calm screen; combat numbers and mitigation words use side gutters again.

- Combined test build: Combat numbers All / Fewer / Off also filters unit-pill hits (set through the director). Nav words stay one line inside the 44 dp bar so a short phone does not overflow. No economy, pace, or reward change beyond the merged tutorial gold (55 max) and the merged density save field.

- QA: unit-pill combat labels no longer ellipsize at 1.45 text; stacked pills keep vertical separation when following the anchor; crit hit-stop is visual-only (white flash, no combat clock freeze).

- Polish 1.16 batch 2: primary CTAs use the green go face; fight pace is labelled PACE and FARM strength PACKS; LIST/BIG is UPGRADES/FIGHT; combat numbers and DODGE/BLOCK/PARRY sit on the actor with hero tints, crit punch, and collision stacking; first-pack target copy uses Floor / HP / DPS and one name case; town folk no longer overlap, party dolls have shadows and a short idle bob, the lawn tints to the night sky, and the VAULT plate stays on screen; empty market, settings padding, map letterbox, MENU tiles, sheet headers, and hero chips at large text; upgrade taps rise in pitch, gold coins fly into the HUD chip, and crits get a 1–2 frame hit-stop plus a white flash (reduced motion respected). Copy-only shop/endgame/toast/friend-invite wording. No economy, camera-tau, typeScaleMax, or save-format change.

- Fight: DoT, pet, and AOE gutter numbers merge on the credited target (0.4s merge window in sim time — widens with 2× fight speed so tick merges do not collapse under frame throttling). Gutter lane life targets ~1.2s on screen at 1× by scaling sim life with fight speed. DISPLAY adds **Combat numbers: All / Fewer / Off** (separate from VFX); default **Fewer** on new saves, legacy saves stay **All**. Fewer uses raw damage amounts (not initial-prefixed labels) and the target’s max HP cap on spawn and in `FloaterHold.sync` (merge-seed gutters included); Off keeps DODGE / BLOCK / PARRY. Enemy melee no longer paints `0` after a dodge. The same density row also filters unit-pill combat numbers.

- Visual (debug): LPC warrior paperdoll M1 — restyled Universal LPC composite frames (fight draws LPC instead of stacking rig on top; GEAR `HeroDollSprite` paints LPC idle tier only, no rig gear preload when flag on; mid-session flag toggle merges idle LPC frames into fight art + reloads dolls) (`assets/custom/char/warrior/lpc/frames/`, 129 PNGs with 25 symlink dedupes; high-tier plate lighten pass), truthful per-file `assets/credits/lpc_credits.csv` / `lpc_parts_credits.csv` / `LPC_ATTRIBUTION.md`, SETTINGS → ACCOUNT → **Credits** (always on; per-part author, licence, link; offline links show URL text), body/head attribution tied to JaidynReiman OGA expanded + 2025-03-08 fix zip, debug-only flag (release off; SETTINGS toggle or `--dart-define=LPC_WARRIOR_PAPERDOLL=true`; no Remote Config). LPC draw size matches rig skeleton (`×2` pixel span). Rig fallback when off or a frame is missing. CI tier/artifact tests with logged doll rects (≥500 px per tier pair). No save, economy, or balance changes.

- Fight: an epic or legendary drop is still added to the bag the moment it drops, and now stays visible on the ground for 1.5 seconds. A wide rarity-coloured pool and pulsing ring sit under the party (legendary orange, epic purple), with a light pillar behind the bodies and a faint continuation above the HP bars. The item icon and name sit in a chip above those bars, so the hero, the bar, and the numbers stay readable. The epic name is a lighter purple so it clears the dark chip. The glow keeps its full 1.5 seconds on its own layer when the floor leaves for town, including a drop that appears as the floor ends. The name chip sits higher so it clears the hero's head and HP bar. `loot_epic` / `loot_legendary` play when the glow appears. The green pickup spark plays when the picture ends. Common, uncommon, rare, gold, and essence still vacuum immediately. Away fights do not linger. No economy or save change.

- Guided tutorial: eight steps over the home screen (spotlight, arrow, 1/8 card, 48 dp SKIP), plus one SHOP tip and one CRAFT tip. New and existing saves both start it, on the first step that is not already done. Each step pays gold straight to the wallet (5, or 10 for TRAIN; 55 across the ten occasions) and does not count toward lifetime gold. SKIP ends the tutorial and forfeits what is left. `tutorial_enabled` remote flag defaults on. Fight-watch time is saved with the step so a pause does not count time in the background.
- Town: the smith's legs are redrawn from scratch as a 6-frame walk (contact, down, passing with the knee lifted and the foot off the ground, then the same for the other leg). The trousers and boots change silhouette every frame, the far leg is drawn darker, the legs swap front and back, and the arms swing opposite the legs. His head, torso, palette and standing pose are unchanged. `folk.png` is now 7 cells wide (only the smith uses cells 5-6). He steps every 100 ms with no code bob (the art dips 1 source px on the down frames) and paces at about 18 logical px/s so his planted foot does not skate. The innkeeper and gardener are unchanged. The three town walk goldens are regenerated.

- Town: the smith walker gets a real walk cycle (near leg forward, passing, far leg forward, passing; the near leg is drawn light and the far leg darker, and the hammer arm and free hand swing opposite the legs) and no longer hops: his 2 px passing-frame lift is dropped (the art carries a 1 source px rise). He now paces the CRAFT end of the street at about 32 logical px/s so his feet match his stride instead of skating across the whole street at 135 px/s. The innkeeper and gardener are unchanged. The three town walk goldens are regenerated.

- Town art: the smith walker now walks like the innkeeper. His four walk frames were all the same stride with the same leg forward and a drifting torso, so with the passing-frame hop he seemed to bounce and slide. The row (`tool/art_src/town/folk_smith_row.png`) is now stride, step, stride, step with the torso aligned across frames. Art only; the three town walk goldens are regenerated.

- Town art, denser decor and more townsfolk (art + town layers only): new `decor_big.png` (1:1, at the well's and lamps' scale) adds an apple tree, woodpile, vegetable bed, market cart, big barrels, crates and sacks, a white rose bush, a pond with ducks, a fountain and a rose arch; new `townsfolk.png` adds static townsfolk at the innkeeper's density (4 px per logical px, per-sprite palette, ink outline): a blacksmith by CRAFT, a vendor by MARKET, a guard by the VAULT, a hen keeper, a washerwoman at the laundry line, two children and a bard on a yard bench, plus a dog, hens, a rooster, ducks and a cat. The smith and gardener walker rows in `folk.png` are redrawn at the innkeeper's quality (`tool/art_src/town/folk_smith_row.png`, `folk_gardener_row.png`). `townDecor` places everything first-fit per tier (AL0 < AL1 < AL5; lower tiers never move when the town grows), each piece through `townDecorFits` and `townDecorOffCobbles` and clear of the pieces before it; a lawn planting under a big piece is not drawn. All static in the IgnorePointer ambient layer: no ticker, no per-frame repaint. Building rects, tap boxes and labels are unchanged; no economy or save changes. The ten town goldens are regenerated.

- Town art, premium cozy pass (art + town layers only): every building facade tier (`forge/market/guild_t0..t2`, `inn_t0..t1`), the well and both vault states are new authored pixel art in the same style as the tier-2 inn. They keep the same canvases and ground lines, so `TownSceneLayout` and every tap box are unchanged. The tiers still read timber, then stone, then banners. Each source lives in `tool/art_src/town/`, and `tool/generate_town_art.py` pastes it in. New `cozy_props.png` adds two street lamps, a bench, a flower planter and crates. These stay off name chips, the party row and each building's tap face (tested). The old yard barrel and crates are gone. The cobble street, the spur and the doorstep cobbles are redrawn in the same style (kerbed, lit upper left, wrapping tiles from `tool/town_street_art.py`), and the laundry line is a new 1:1 sprite. The laundry line now uses the same placement rule as the cozy props (`townDecorFits`: 2 px off name chips, off each tap face, above the party row), and the placement test covers both. The street now draws all the way across: `_street` repeats `path_b.png` after the x=180 joint instead of stopping about two thirds of the way along at short street heights. The tiles wrap without a seam. Bushes that overlapped the cobbles move to the kerb; the laundry line stands on the grass above the street beside the well; the second lamp and the bench move to the lower kerb. Building rects, tap boxes and labels are unchanged. More decor so the town feels lived in: new `decor.png` (`tool/town_decor_art.py`, 1:1 pixel art in the same style) adds flower beds and pots, bushes, kerb grass tufts, flowers by the well, sacks, a barrel and a crate by the market, a fence, wheelbarrow and hay bale in the back yard, a signpost at the town edge, and hens, a cat and a bird. `townDecor` adds more per painted tier (timber town sparsest, banner town richest). Every piece passes `townDecorFits` and stays off the cobbles; plantings now go through `townDecorFits` too, after the packer slides them off the tap faces. All static: drawn in the existing ambient layer, no ticker, no per-frame repaint. `TownAmbientLayer` now paints stepped foundation shadows and warm additive light pools at the doors, the forge hearth, the stall lamp and the street lamps. New `TownChimneySmoke` puffs rise from the forge chimney. Minimal VFX draws no smoke, and reduce motion holds one still frame. Colours are new `GameTheme` tokens. No economy, save or gameplay changes. The ten town goldens are regenerated because the art changed.

- Capture: debug-only film mode for Shorts recording — Android `capture` flavor (`com.idleparty.app.capture`), compile-time `CAPTURE`/`FILM_CAPTURE` gate, isolated `icap_` saves, no Firebase/cloud sync, boss scenes + real loot bursts + HUD/crit/camera/speed controls, optional localhost HTTP on Android, web robot entry via `main_capture.dart` + `--dart-define=CAPTURE=true`, CI scan that fails if prod release AAB contains capture markers. Docs: `docs/film-mode.md`.

- Town art: the near-lane walker in the town folk sheet is now an authored innkeeper (right-facing idle + 4-frame walk with arm swing, 96×112 cells, locked 64-colour palette, 1 px warm ink), and `inn_t2.png` is a new front-on timber-and-stone inn on the same 120×160 canvas and ground line. Sources live in `tool/art_src/town/` and `tool/generate_town_art.py` pastes them in, so a regen keeps them. Art only; the ten town goldens are regenerated because the folk row and the tier-2 inn changed.

- Polish batch 1 (1.16 polish week, #116):
  - Town: locked buildings keep their colours with a light dim plus a small lock badge (no more grey ghosts). Building name plates no longer truncate ("QUE…", "CR…"), because the lock glyph moved out of the text row.
  - Fight view: zoomed in so heroes are bigger (DungeonZoom close/normal/wide now 13/16/20 columns, was 16/20/24). Camera taus (0.05/0.09) and follow behaviour are unchanged. Gutter combat numbers keep their pre-zoom text size, so they stay out of the centre band.
  - Fight start: in live fights the first awake pack now starts a short walk (about 4 steps) from the party, so a fight opens with an enemy on screen. Position only: same enemies, stats, rewards, chamber and wake rules. The offline sim keeps the old layout, so away results do not change. Floors play out a little faster online because the opening walk is shorter.
  - Short phones (360x640): the FARM/PUSH dock is capped at one touch row, so the fight picture gets more height. Layout only; no camera change.
  - NEW PARTY picker: class chips scroll with the list (fixes a 22 px overflow at 360x640 and 1.45 text), and the hint names the role you still need ("Pick your tank/healer/damage dealer").
  - Start screen: PLAY, CONTINUE and NEW GAME use the green go style; "Have a save?" and the version sit on a dark plate so they read over the fire art.
  - Copy: no more "~" in player-facing text (now "about"; guarded by `test/no_tilde_copy_test.dart`), "Back in the fight" replaces the dev-speak return toast, TIP A FRIEND is now INVITE A FRIEND, PLAY A HIT is now TEST SOUND.
  - Shop: header and lead text no longer list pack names, and the "Supporter pack" mention is gone from the shop text. Text only: same products, prices, SKUs and billing.
  - Auto-equip: several auto-equips within 6 s merge into one toast ("Equipped 3 items · Score +42 better") instead of a toast storm.
  - Sound: every GameButton and segmented tab plays a soft UI tap/tab (lower gain, warmer pitch, gentler owned synth clips).
  - Gold/upgrade rows: price chips and captions can wrap to 2-3 lines at large text instead of clipping.
  - Goldens regenerated on purpose: town (dim + lock badge + name plates), fight and fight-hit/floater/ticker (zoom and first pack), essence/gold/shop/scrolls/settings/forge sheets (copy and wrap), home shell split/full/compact shop, and the 1.45 gear doll (fight zoom shows through the sheet). New tests: `first_pack_closer_test.dart`, `polish116_batch1_test.dart`, `no_tilde_copy_test.dart`.

- CI: docs-only PRs (only docs/ or .md files) no longer need a CHANGELOG.md entry.

- Docs: `PLAY_STORE.md` and `STORE_LISTING.md` record 1.15.0 (253) as sent to Play production at 100% (listing text, 8 phone shots, preview video, Remote Config template v2). Docs only.

- Tests: pin the playtest target-strip and fight top-bar goldens to a fixed 2026-W48 clock (`2026-11-28`) so they do not drift every Monday.

- Release date: in-game 1.15.0 patch notes and the 1.15.0 CHANGELOG heading now say Nov 30, 2026. Docs: STORE_LISTING 1.15 notes no longer blame the beige town wash on GPU mode — it was the locked-building `#B3A69C` tint, fixed in PR #148.

- Store listing: 1.15.0 shoot tooling (capture scripts target the sideload test package via `IDLE_PARTY_PKG`, 1.15 nav and crops, Welcome Back stays in town, crawl without LEAVE, new fight/return clips and preview beats; preview music is now the in-game CC0 boss track `boss_fairy.ogg`, cut so the drop hits the boss kill, at −14 LUFS) and the listing-assets freshness dates in `docs/PLAY_STORE.md`. Tooling and docs only; no app change.

- Town: locked buildings (the INN on every fresh save) no longer flood the town and HUD with flat beige `#B3A69C`. The dim now uses a greyscale colour matrix that keeps alpha, so only the art itself greys out. Regression test `test/town_locked_dim_test.dart`; the ten town goldens are regenerated because the old ones had the beige baked in.

## [1.15.0] — 2026-11-30 (sent to Play production at 100%)

- Release prep for 1.15.0 (253): version bump, in-game patch notes, Play What's New (en-US, sv-SE), `docs/RELEASE_1.15.0_CHECKLIST.md`, and a docs sync (Play status and IAP prices, privacy policy ad placements and consent wording, README, store listing proposal, analytics catalog, Play skill).

- CI emulator smoke: find the test-* prerelease with the Releases API (and the triggering tag name) instead of `gh release list --prerelease` / `targetCommitish`, which that command does not support.

- Combat text sits in side gutters by who it happens to: party events (damage taken, heals, DODGE/BLOCK/PARRY, buffs) on the left, enemy events (damage taken including CRIT, enemy mitigation, debuffs) on the right. Party damage taken uses a distinct red and a minus sign so it stays readable next to teal heals. Labels rise slowly (0.45 tiles over at least 0.8s), stay above the FARM/PUSH/LEAVE/LIST row, and keep inside the screen edges. Hit merge stays within 0.4s; mid-fight toasts stay under the target strip.

- ROI round 2: Play leaderboard month fallback, seasonal week rotation past 2026-W53, WISP claim timing, shop unknown SKU safety, Firebase single boot, CI push dedupe + release appbundle on PR, sampled virtual-currency analytics, auto-sell single pass, guides dedupe, FTUE integration_test, status in `docs/roi2_status.md`.
- ROI batch 2: title PLAY + restore sheet, FARM/PUSH hint through 3 clears, MENU dot for claims only, CAMP coach line, locked town signs, modal budget, notify after first boss, Play Games protect card, hide locked nav tabs.
- IP-048–222: Crashlytics non-fatals on save/friend/boot catches, release `debugPrint` gated behind `kDebugMode`, post-frame measure guards on fight chrome/docks, deferred install-referrer read, shop restore idempotency test.
- Fixlist batch 2: d7/d14/d30 funnel events, boss_clear and daily_run_complete analytics, Crashlytics non-fatals on IO catches, dungeon.mp3 and town preview assets out of APK, text-scale persist on drag end, analyzer infos, and fixlist status doc.
- IP-383 / IP-402: LEAVE explains bag merge gold spend and hunt consolation essence (+Ne) in toast copy.
- Fixlist batch 3: CrashReport on save/swap/friend paths, kDebugMode-gated release logs, post-frame perf guards, full 95-item status doc.
- Fixlist UI batch 4 (IP-337–381): `TextOverflow.ellipsis` on remaining capped `Text` widgets in shell/hub HUD; mechanical fixlist status in `docs/fixlist-ui-751c-status.md`.
- Fixlist UI batch 3 (IP-026–030): a11y on race/spec picks, rift tier stepper, offline banner, sheet scrim; party HUD and coach lines allow two lines at 1.45; MARKET chip ellipsis; Apex material rows min touch; offline welcome still opens at 5 min away (not 2 min).
- Fixlist UI (IP-022–228): SLOW chip hint, SCROLLS rail rename, MERGE copy, ASCEND ghost, vault claimed tap, quest reroll (ad) label, party chip text scale, shop blurbs, Apex CRAFT a11y, Cinders on ESSENCE bar, title CHOOSE PARTY, starter pouch label.
- Fixlist UI copy: town QUESTS sign, TRAIN/MENU/MARKET player strings, hub→town via NavCopy, lantern and bag empty hints, Discord defer after offline return, relic discover line.
- Apex rank follows Ascend: max rank stays 3 through AL4, then one more rank every 5 Ascend levels up to 7 at AL20. Ranks 1–3 keep the +0.08 power step. Ranks 4–7 use a +0.005 step so a max-rank weapon at AL20 is about 1.44× the best boss drop. Each Ascend rebakes Apex item level to the new AL at the same rank. CRAFT shows the current max rank and when the next rank unlocks.
- Boss kills freeze the fight for 75 ms unless the pace is 2× or faster, or Minimal VFX is on. A spark fountain plays over the drop. New installs start with louder music and effects. A save that already chose a volume keeps it. Classic layout saves open on the home shell.
- Rewarded ads: WISP watch pays at least 2 hours of hub gold (8 a day, every 8 min, set in code). Welcome Back is ×3 with a floor of minutes away, capped at 30. The card still waits 5 minutes. Ad-free skips the video and pays the same reward as a watch. VIP perks stay with saves that already owned Ad-free. Daily jobs reset at local midnight.
- Pre-Sunday UI polish: fight HUD drops in-cave hunt lines and CLAIM over the floor, F# CLEAR clears on the next floor, loot names spawn above the party, tomorrow vault copy names shelf not wallet gold, shorter SHOP header and Play wait text, two-line hero/gear names, 360×640 @1.45 layout on home and wallet.
- Copy polish (#136): shorter title tagline, one NEW PARTY start button, town FORGE · CRAFT naming, OPEN TRAIN on welcome back, plain ESSENCE and CRAFT lines, INN lock text matches roster size, Patch Notes no longer auto-covers the town square, and a clearer cave-cleared boss toast when no next zone opens.
- **Hero range / positioning:** Option A′ ranges + melee arc v2 (per-spec arc radius/step, tank stand, lone-melee rank fallback, combat arc / swarm rank); see `docs/RANGE_POSITIONING_AUDIT.md`.
- Sim nightly: tighten AoE×12 combat-share regression (parse median band, 4 trials); documents #116 spatial shift and #130 re-center (no kit coeffs in this PR).
- **Feral melee paint:** hide travel weapon bolts from non-ranged casters; compact caster announce puff instead of full disc; Maim impact stays on target.
- **Melee signature VFX:** Execute, Kidney Shot, Revealing Strike, and Maim use distinct showcase/fight overlays (vertical cleave, low jab + daze, cross-slash expose mark, triple rake shreds); skip shared disc/motion for those four; regression test + before/after sheet under `docs/design/abilities-61/rendered/`.



- **Abilities-61 VFX (pass 2):** per-ability showcase signatures, motion phases (charge/smear/impact), 6-frame anim strips under `docs/design/abilities-61/rendered/anim/`, ffmpeg GIF script, and centered in-fight staging.
- **Abilities-61 VFX (pass 2c):** drop generic weapon slash arc for bespoke melee signatures (showcase + fight); pixel regression on lower-left worm; anim assets are strips/GIFs only (no per-frame PNG dirs).
- **Abilities-61 VFX (pass 2b):** remove contact-sheet horizontal motion smear and default weapon bolt capsule; in-fight weapon projectiles without custom labels render as a dot, not a worm.
- **Abilities-61:** every hero spec reaches at least 11 kit abilities (Protection stays 13; Blood and Guardian unchanged) — 61 new spells with v3-layered `SpellShapePaint` / `SpellVfxLayers` (summon silhouettes, pillars, domes, meteor scorch), in-context A56 fight renders + v3 comparison sheet under `docs/design/abilities-61/rendered/`, labeled traveling bolts, fallback mechanics where proposals needed new engine work, and regression tests for catalog counts, legacy coeffs, saves, and combat resolution.
- Town square: calm lawn tufts only (no tiled flower dots), no ambient critters; shrubs and meadow clumps, buildings, and hero-scale folk stay. Town lawn QA cobbles and folk shading.

- A save from a newer build stays on the device and in the cloud, with "Update the app to load this save". The consent form is no longer cut off by the 10s UMP update timer, and consent plus Remote Config sync after it closes. A rewarded ad older than 55 minutes reloads, a second tap while an ad is open does not grant again, uncaught async errors are non-fatal in Crashlytics, and the changelog check diffs from the merge-base.

- Play review: race picker says cosmetic-only (no stat bonuses), and music bed resyncs after ads or dead voice handles via `MusicPlaybackPlan`.
- Analytics: once-per-install onboarding steps (prefs, not the save), install cohort and ad-free / season pass user properties, and separate Play purchase fail vs cancel. No price or reward change.
- Apex audit (2026-11-24): boss clears save the default craft goal before CRAFT opens, “Use auto target” keeps meter progress when auto still names the same mat, duplicate vault copies show the highest rank in the sheet, plus regression coverage for goal/meter toasts, vault bag cap, bag-only upgrades, legacy duplicates, and boss material payoff lines.
- UI batch 2: BIG/LIST fight toggle, FULL stays after first TRAIN buy, plain speed chip, shortfall on forge buy faces, 640px rail icons, FULL cave ≥34% layout check, and reduce-motion for fight presentation only.
- UI batch 1: fight HUD clarity, contrast, and chrome baseline.
- SHOP and ads copy: 24h featured Ad-free → Delver's Kit, unlisted Cinder/season rows hidden until Play prices, season pass and CAMP/Welcome Back clarity, hub WATCH ticket removed (SCROLLS stays), quest reroll labeled AD, reinstall pouch analytics placement.
- Arena review: heal crits repeat for the same floor and clock without moving damage rolls, portrait stays locked, a cancelled Play update opens the listing, a failed slot migration retries, quest dates follow the game clock, clipboard import keeps this device's Play purchases, purchase ids are never forgotten, friend claims count in one write, and Android backup does not copy the local save.
- Audit fixes: away catch-up is saved if the app backgrounds again, dead pets stay down, Ascend keeps leave rewards, a failed WISP ad can be retried, DODGE and PARRY show like BLOCK, STA no longer revives the dead, a dying enemy does not swing, hub idle and the comeback chest use the offline time cap, Shield Block's extra reduction applies in melee, and a rejected save write is rolled back.
- Crashlytics: `RenderFlex` overflows (including wipe-retry rewarded offer) record as non-fatal; the wipe panel scrolls on short phones at text scale 1.45; `setDungeonTilesReady` and `clearToast` defer `notifyListeners` during build. CI goldens for target strip / top bar refreshed on Linux Flutter 3.47.9 (pixel drift, no UI code).
- QA 2026-11-21: wipe scrim covers fight tools, ability-name floaters stack, the tomorrow teaser stays on the town card, and small UI fixes (MENU, party chip, shop, vault CTA, speed tip).
- QA retest: each sheet keeps its own subtitle, loot and ability names share one lane, the equip toast clears the lantern, the hero tab keeps the level, the CC line stays in its chip, a failed audio load retries once, and layout plus audio failures are non-fatal in Crashlytics.
- A fight save stamps the away clock, and leaving the app writes the current gold and essence before the process can be killed.
- Docs refresh for 1.14.0: README ship line, town and theme notes, sweep ledger, and playtest memory after the stack merged to main.

## [1.14.0] — 2026-11-21

- Release 1.14.0: fight UI stack (role icons, roster slots, town, Copilot batches A–C). Includes the unreleased 1.13.18 dungeon crash, banner, resume, and large-text fixes.