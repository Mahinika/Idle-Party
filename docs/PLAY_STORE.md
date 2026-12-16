# Idle Party — distribution & Play Store

Package id: **`com.idleparty.app`**

## Operator status (keep honest)

| Item | Status | Notes |
|------|--------|-------|
| Primary installs | ✅ Google Play | Store listing live; closed test for early builds |
| Play Console app | ✅ Exists | `com.idleparty.app` — listing + closed Alpha + production |
| Closed testing | ⏳ | Last Alpha upload **1.12.133 (163)** (2026-09-10). Production **187** was not mirrored to Alpha this round. |
| Production | ✅ sent | **2026-12-12 ~21:38** (Europe/Berlin): **1.17.0 (255)** sent as `completed` at **100%** (tag `v1.17.0`, main `8c9f735d`, GitHub Release AAB `app-prod-release.aab` sha256 `0f315aadbb1ed23a4970f8eb9391ebd2a8dadd039bcfc0f9ab899a55cf077bc7`, Play Developer API edit `04119799359849475076` via local `tool/play_upload.py` with en-US / sv-SE notes from `.github/play/`). Replaces **1.16.0 (254)** (2026-12-06). Google review pending at last check. |
| Next release | ⏳ | **1.18+** — no Play upload until the owner says yes in that turn. Sunday staged rollout is optional after phone vitals on **255**. |
| CI signing secrets | ✅ set 2026-11-01 | `KEYSTORE_BASE64` + `KEY_PROPERTIES` (`storeFile=../upload-keystore.jks`). Tag `v1.13.6` decoded them and signed `app-release.aab` with the upload cert (CN=Idle Party). `v1.13.2` and earlier GitHub AABs stayed debug-signed. |
| Privacy URL opens in browser | ✅ | Console: `https://github.com/Mahinika/Idle-Party/blob/main/docs/PRIVACY.md` (fixed 2026-09-08; was wrongly on old `cursor/keystone-habit-b46b` branch). |
| Data safety form | ⏳ review | Device or other IDs: collected and shared, optional, stored. Purposes **App functionality** (friend invite), **Analytics**, and **Advertising**. In the same review as Production **221** (Publishing overview **2026-09-29**). Matches [PRIVACY.md](PRIVACY.md). **Owner check outstanding:** new tutorial analytics events shipped in 1.16.0. |
| IARC / content rating | ⏳ review | New questionnaire submitted 2026-09-08: fantasy creature violence (often close-up, pixel, no blood), digital goods (SHOP) yes / no loot-boxes / no player trading, no fear/sex/gambling/language/drugs. Ads are **not** in this IARC form — covered by Ads declaration **Yes**. Ratings preview: ESRB 10+ fantasy violence, USK 12, PEGI 3 + IAP. |
| Play Games Services | ✅ | Published. Saved Games on; App ID `986358854278`; 2026-08 KEY/Gauntlet wired; 2026-09 Greater Rift `CgkIhuXGvNocEAIQAw` and all-time Party Power `CgkIhuXGvNocEAIQBA` published 2026-09-29. OAuth + Android credential + test user. Category Role Playing; icon + feature graphic from `app_icon`. |
| Store listing copy (EN + 10 locales) | ✅ sent | **2026-12-06 20:07** (Europe/Stockholm), Play edit `04533913435360983547`: fullDescription updated on all 11 locales to the 1.16 text (NEW IN 1.16, town signs QUESTS / CRAFT / MARKET / INN / VAULT, Ascend keeps Apex gear, "at least 11 abilities"). Titles and short descriptions unchanged from the 2026-11-30 send. Copy: [STORE_LISTING.md](STORE_LISTING.md). In-game UI stays English. A native-speaker check of the non-en/sv translations is still outstanding. |
| Store contact email | ✅ | **cognifoxstudio@gmail.com** (Play Butiksinställningar; also in `docs/PRIVACY.md`). Login account may still be Robertjonsson90@gmail.com — that is Console login only, not public. |
| Screenshots + feature graphic | ✅ sent | **8** en-US phone shots (1080×1920, 1.16.0 reshoot 2026-12-06, including shot 8 `08_feature_ashen_wave`) uploaded in Play edit `14087351658155973022`. They replace the 1.15.0 set. The 512 icon and feature graphic are still the **2026-10-28** set. Tablet slots stay empty. |
| Listing assets freshness | shots 2026-12-06 @ 1.17.0 · video 2026-11-30 @ 1.17.0 · icon 2026-10-28 (unchanged) @ 1.17.0 · feature 2026-10-28 (unchanged) @ 1.17.0 | **Production ships 1.17.0 (255); listing media unchanged.** Play still shows the **1.16.0** en-US phone set (sent 2026-12-06). Preview URL on all locales is still the **1.15.0** film (`cxoaZ42VCbI`). Icon and feature graphic unchanged (2026-10-28). A 1.16 capture is recorded; swap waits on a new public YouTube URL. |
| Preview video (YouTube) | ✅ sent | Every listing locale (11) still points at `https://www.youtube.com/watch?v=cxoaZ42VCbI` (1.15.0 film, sent **2026-11-30**). A 1.16 film is recorded and waits on a new public YouTube URL before a swap on all 11 locales. Previous: `cyBlN3HCR48` (2026-10-04), unlisted `UHLG28lHmPs`. `XfKog5CAiUs` stays unused (Play rejected that embed). |
| Ads declaration | ✅ fixed | Was **No ads** (wrong). Set to **Yes, contains ads** 2026-09-08 (hub POWERUPS / AdMob). In review with Alpha **135**. |
| Advertising ID | ✅ | Yes + advertising purpose; AD_ID in manifest. Cleared mistaken “disable AD_ID version errors” checkbox 2026-09-08. |

## Production gate (12 × 14)

Track closed testers who **install from Play** and stay opted in:

- [x] **12** unique testers enrolled on closed track
- [x] **14 consecutive days** with at least one tester active — production-access **application submitted 2026-09-04** (Google reviewing)
- [x] Owner played **1.12.87+** on A56 (owner OK 2026-09-04)
- [x] Phone screenshots attached on listing (verified 2026-09-04 — slots filled, Save idle)
- [x] IARC new questionnaire submitted 2026-09-08 (fantasy combat + digital goods; ads via Ads declaration)
- [x] Production access granted by Google (seen on dashboard 2026-09-09)
- [x] Signed Production candidate AAB built: **1.12.157+187** (`app-release.aab`)
- [x] Owner asked upload Production (2026-09-12)
- [x] Uploaded + submitted for review: Production **187 (1.12.157)** + listing copy + 8 phone shots (2026-09-12)
- [x] Google review / publish complete → store listing shows Updated (owner **2026-09-13**)
- [x] After production live: AdMob store-link Idle Party (**2026-09-09** — Play linked; AdMob app review 2–3 days)
- [x] Owner asked new Production AAB (**2026-09-14**)
- [x] Signed Production AAB **1.12.170+200** built + uploaded; submitted for review (full rollout). Console: Ändringarna granskas. AD_ID warning ignored for this version (permission is in the 200 AAB).
- [x] Owner asked new Production AAB (**2026-09-15**)
- [x] Signed Production AAB **1.12.171+201** built + uploaded; submitted for review (full rollout). Console: Ändringarna granskas. AD_ID “Lansera utan behörighet” (permission is in the 201 AAB).
- [x] Owner asked new Production AAB (**2026-09-17**)
- [x] Signed Production AAB **1.12.172+202** built + uploaded; submitted for review (full rollout). Console: *Ändringarna granskas* + Produktion **202 (1.12.172)**. AD_ID “Lansera utan behörighet” (permission is in the 202 AAB).
- [x] Phone carousel swapped to new `play_ready` 8 (combat-first) + submitted for review **2026-09-18**. Preview URL that day was still `OMWXbgGBFMA` (`XfKog5CAiUs` embed rejected). Swapped to `UHLG28lHmPs` **2026-09-26**.
- [x] Owner asked new Production AAB (**2026-09-20**)
- [x] Signed Production AAB **1.12.183+213** built + uploaded; submitted for review (full rollout). Console: *Ändringarna granskas* + Produktion **213 (1.12.183)**. AD_ID “Lansera utan behörighet” (permission is in the 213 AAB).
- [x] Production **213 (1.12.183)** live (`completed`) as of API peek **2026-09-24**.
- [x] Owner asked new Production AAB (**2026-09-24**)
- [x] Signed Production AAB **1.12.184+214** built + uploaded via Play API; production track `completed` committed **2026-09-24**.
- [x] Owner asked new Production AAB (**2026-09-28**)
- [x] Signed Production AAB **1.12.187+217** built + uploaded via Play API. Production track **published** **2026-09-28** (full rollout).
- [x] Data safety friend-invite row submitted for review **2026-09-29** (device id: app functionality, analytics, advertising).
- [x] Firestore database `idle-party-4a2e9` in **eur3**, rules from `firestore.rules` published **2026-09-29**, Anonymous sign-in on.
- [x] Owner asked upload of Production **1.12.191+221** (**2026-09-29**).
- [x] Signed Production AAB **1.12.191+221** uploaded via Play API and sent for review (full rollout).
- [x] Production **1.12.191 (221)** published (API peek **2026-09-29**).
- [x] Signed Production AAB **1.12.192+222** built locally **2026-09-29** (`app-release.aab`).
- [x] Owner asked upload of Production **1.12.192+222** (**2026-09-29**).
- [x] Signed Production AAB **1.12.192+222** uploaded via Play API and sent for review (full rollout). Console: *Ändringarna granskas* — Produktion **1.12.192**, starta fullständig lansering. Pre-checks up to about 12 minutes. Live store build remains **1.12.191 (221)** until Google publishes.
- [x] API peek **2026-10-01**: Production **1.12.192 (222)** status `completed`.
- [x] Owner asked for Play release prep (**2026-10-01**), not the upload.
- [x] Signed Production AAB **1.12.193+223** built locally (`app-release.aab`, 98 MB). Phone screenshots are still the 2026-09-18 pack.
- [x] Owner asked upload of Production **1.12.193+223** (**2026-10-02**).
- [x] Signed Production AAB **1.12.193+223** uploaded via Play API and sent for review (full rollout). Console: *Ändringarna granskas* — Produktion **1.12.193**, starta fullständig lansering. Pre-checks up to about 14 minutes. Live store build remains **1.12.192 (222)** until Google publishes.
- [x] Production **1.12.193 (223)** published (API peek **2026-10-02**). Discord #announcements posted the patch notes.
- [x] Store listing graphics submitted **2026-10-04** (no AAB): 8 A56 phone shots in order, feature graphic replaced. Console: *Ändringarna granskas*. YouTube URL left as `UHLG28lHmPs` in that graphics submit.
- [x] Preview URL swapped **2026-10-04** (no AAB) to public `https://www.youtube.com/watch?v=cyBlN3HCR48` on all 11 listing locales. oEmbed confirmed first. Content ID: no claim.
- [x] Owner asked upload of Production **1.12.194+224** (**2026-10-04**).
- [x] Signed Production AAB **1.12.194+224** uploaded via Play API and sent for review (full rollout). Track reads `completed`. Public page still names **1.12.193** until Google publishes.
- [x] Discord #announcements posted the **1.12.194** patch notes (**2026-10-05**). Topic says the store still shows **1.12.193**.
- [x] Signed Production AAB **1.12.195+225** built locally **2026-10-11** (`app-release.aab`, 106.5 MB).
- [x] Owner asked upload of Production **1.12.195+225** (**2026-10-11**).
- [x] Signed Production AAB **1.12.195+225** uploaded via Play API and sent for review (full rollout).
- [x] API read **2026-10-17**: Production **1.12.195 (225)** status `completed`.
- [x] Signed Production AAB **1.13.0+226** built locally **2026-10-13** (`app-release.aab`, 106.7 MB). Not uploaded. Its notes went out with **1.13.1**.
- [x] Owner asked upload of Production **1.13.1+227** (**2026-10-17**).
- [x] Signed Production AAB **1.13.1+227** uploaded via Play API (one edit: 8 phone shots, icon, feature graphic, tablet shots removed, en-US / es-ES / pt-BR text). Track reads `completed`. The public page can still name **1.12.195** until Google publishes.
- [x] Owner asked for a new APK on git and a Play upload (**2026-10-22**).
- [x] Signed Production AAB **1.13.2+228** built locally (`app-release.aab`, 188.9 MB) and uploaded via Play API (bundle + production track only). Track reads `completed`. The public page can still name **1.13.1** until Google publishes. Git tag `v1.13.2` attached an APK and an AAB to the GitHub release; those CI files are debug-signed because `KEYSTORE_BASE64` and `KEY_PROPERTIES` are still empty. Players install the Play build.
- [x] Owner said do the best next step (**2026-10-28**) — ship **1.13.5**.
- [x] Signed Production AAB **1.13.5+231** built locally (`app-release.aab`, 188.9 MB) and uploaded via Play API (one edit: 8 phone shots, icon, feature graphic, tablet slots cleared, bundle, production track). Commit edit `04887265008164011819`. Notes also cover unsent **1.13.3** and **1.13.4**. Public page can still name **1.13.2** until Google publishes.
- [x] Tag `v1.13.6` (`ba67975e`, **1.13.6+232**) attached a signed AAB and APK to the GitHub Release. CI decoded the upload keystore and wrote the live AdMob ids. Not sent to Play.
- [x] Production track read **2026-11-02** is `completed` **1.13.7 (233)**. The earlier “dispatch v1.13.7” line is done.
- [x] **1.13.14 (240)** is `completed` for everyone as of **2026-11-02**. What's New (en-US and sv-SE) folds the unsent builds since **1.13.7**.
- [x] **1.13.15 (241)** is `completed` for everyone as of **2026-11-02**. The 5% rollout (edit `02148351330964435416`) was raised the same evening (edit `18207691785176285306`). What's New is the cold-start fix only. Previous full build was **1.13.14 (240)**.

### Production upload paste (en-US release notes)

Notes sent with **1.12.194 (224)**:

```
• Swords, bows, and spells sound like the weapons they are.
• A bowstring plays when an arrow leaves, and a spell plays when it is cast.
• The hub and caves rotate songs, with a quiet stretch between them.
```

Notes sent with **1.12.195 (225)**. Track `completed` (API **2026-10-17**):

```
• The first floor fights on its own. The first boss is one a new party can finish.
• Welcome Back says when the vault prize is waiting, and CLAIM sits on the cave.
• Health bars sit above the hero, and a new floor fades in.
• The first Gauntlet run is four different floors, then a boss.
```

Notes sent with **1.13.2 (228)** on **2026-10-22**. en-US, 235 characters:

```
• GOLD → FORGE still buys attack, armor, stamina, and mastery. Past 40 buys, each one adds less.
• Heroes in a fight are smaller, so the party fits the hall.
• A late frame takes one fight step, so a hitch does not run the fight twice.
```

Notes sent with **1.13.1 (227)** on **2026-10-17**. These lines also cover the unsent **1.13.0**. en-US, 421 characters:

```
• The walk to the next pack fits on one phone screen, with gates and boss rooms in view.
• After a wipe the party counts down and fights again. Two misses farm the safe floor below, even offline.
• AUTO EQUIP in GEAR wears stronger drops during the fight and while the app is closed.
• Shrines on the hall bless the fight, and chest floors open on the chest.
• Spire Trophies on the Gauntlet card grant titles and 1 STAR.
```

**IAP products (Play API read 2026-11-29):** eight one-time products are
**ACTIVE** in **174** regions: `ad_free`, `long_away`, `supporter_qol`,
`cinder_pouch`, `season_pass_premium`, and the restore-only hour packs
`starter_boost_6h`, `boost_12h`, `day_boost_24h`. `cinder_pouch` (25 SEK /
US $1.99, consumable) and `season_pass_premium` (59 SEK / US $4.99,
non-consumable; new regions default to USD $4.99) were created and activated
through the API on **2026-11-29** with the owner's OK. Prices per product are
in [SHOP_MONETIZATION.md](SHOP_MONETIZATION.md). No `perm_scroll_*` product
exists in Play, so forever scrolls stay off the shelf. On 1.15.0 the SHOP
always shows Ad-free, Long Away, and Supporter; Cinder pouch and Season pass
premium show once Play returns them. Smoke on a Play-installed build; restart
the app so Billing refreshes. A sideload does not grant a buy.

Notes sent with **1.14.0 (252)** on **2026-11-21**: the text that was in
`.github/play/` at tag `v1.14.0` (role slots, icon HP strip, folded 1.13.18
fixes).

Notes for **1.17.0 (255)** (sent 2026-12-12) live in
`.github/play/whatsnew-en-US` and `.github/play/whatsnew-sv-SE`. Each stays
under 500 characters. Notes for **1.16.0 (254)** (sent 2026-12-06) and
**1.15.0 (253)** (sent 2026-11-30) are in git history.

### Production AAB upload checklist (agent + owner)

1. Confirm production track unlocked (IARC + ads declarations already submitted).
2. `flutter build appbundle --release` with the **upload key** (or tag `v*` after CI signing verified). Play App Signing re-signs that AAB. The sideload test app (`com.idleparty.app.test`, `.github/workflows/test-apk-prerelease.yml`) uses a **separate test key** (`TEST_KEYSTORE_BASE64` → `android/test-upload-keystore.jks`). The release job uses `KEYSTORE_BASE64` → `android/upload-keystore.jks`. Cert SHA-256 fingerprints are not stored in the repo; they are not printed here. That release packages native debug symbols (`ndk.debugSymbolLevel FULL`). Do not pass `--obfuscate`. Symbols for 225 cannot be uploaded later.
3. Upload per `docs/RELEASE.md`: `.github/workflows/play-upload.yml` (`workflow_dispatch`) downloads the **GitHub Release** `app-prod-release.aab` (no rebuild), prints sha256 + versionCode, and uploads with en-US / sv-SE notes. Default path is **internal** first; production uses staged `user_fraction` (owner agrees). Broader Play API edits (images, listing): `.cursor/skills/play-store-prep/reference.md`. Dispatch only when the owner asks that turn.
4. Release notes from `.github/play/whatsnew-en-US` and `whatsnew-sv-SE` (at most 500 characters each). Fold any version that never reached Play into them.
5. Update this Operator status table (submitted vs live).
6. **Do not** upload until the owner played the build and said yes.

Agent skill: `.cursor/skills/play-store-prep/`. Update this table when a row changes.

Closed opt-in: `https://play.google.com/apps/testing/com.idleparty.app`

## Current decision (2026-09-11)

**Primary distribution: Google Play.**  
Store: `https://play.google.com/store/apps/details?id=com.idleparty.app`
(production track live; keep Operator status honest above). Closed opt-in for early builds. Do **not**
point players at GitHub Releases (repo may be private). Day-to-day: owner
names work ([GROWTH_MANDATE.md](GROWTH_MANDATE.md)). D1 paste **2026-09-14**
(not readable). Play publish/smoke closed **2026-09-13**.
Ship path for players = Play AAB **only when the owner asks** (after they
play OK) — not public GitHub APK links. Agents never upload AAB unprompted.

**Growth:** paste listing from [`STORE_LISTING.md`](STORE_LISTING.md); owner
Play-smoke checklist + review templates in [`PLAY_GROWTH.md`](PLAY_GROWTH.md).
Category stays Role Playing. Tags (2026-09-11 Console): **Clicker-rollspel**,
**Rollspel** (no Idle/Incremental picker names in SV UI).

## Signing

- [ ] Create an upload keystore (or use Play App Signing with an upload key).
- [ ] Copy `android/key.properties.example` → `android/key.properties` and fill in passwords / alias / `storeFile`.
- [x] For CI: secrets `KEYSTORE_BASE64` and `KEY_PROPERTIES` set **2026-11-01** (`storeFile=../upload-keystore.jks`), same pattern as `.github/workflows/build-apk.yml`.
- [ ] Locally: `flutter build appbundle --release` → `build/app/outputs/bundle/release/app-release.aab`.

## Play Console — closed / internal (ops)

- [x] App exists in Play Console (`com.idleparty.app`) with listing + closed Alpha.
- [x] Keep Alpha AAB roughly near GitHub ship line when you care about Play testers. **1.12.83 (112)** submitted 2026-08-29 (review). Previous live may still be **1.12.78 (107)** until Google publishes.
- [ ] Enable Play App Signing if prompted on new uploads.
- [ ] Add / retain closed testers toward **12 × 14 days** for production access.
- [ ] Smoke-test install → hub → short dungeon → leave → relaunch (save persists).

## Privacy / Data safety

- [x] Privacy policy URL in Play Console (2026-08-16):  
  Prefer `https://github.com/Mahinika/Idle-Party/blob/main/docs/PRIVACY.md`  
  after this branch merges (branch blob still works until then).
- [x] Data safety form (baseline 2026-08-16 / ads 2026-08-21): **optional Play Games** (User IDs / gameplay Other actions / Saved Games files); **AdMob** + Advertising ID; collected/shared answers as submitted; OAuth; delete account + data URLs → [PRIVACY.md](PRIVACY.md). Clipboard export/import is optional and user-initiated.
- [x] **Firebase Analytics (code live 2026-09-10):** Play Data safety updated **2026-09-10** — App interactions + Diagnostics + Device IDs (collected/shared, Analytics purpose, optional via UMP); Other actions kept (Play Games + gameplay). Submitted for review from Publishing overview. Matches [PRIVACY.md](PRIVACY.md).
- [x] **Rewarded ads (1.12.27):** AdMob live IDs in app. Data safety + Advertising ID declaration updated 2026-08-21 and submitted with Alpha **57**. Privacy copy in [PRIVACY.md](PRIVACY.md). Ads declaration **Yes** + IARC re-survey 2026-09-08.
- [x] **AdMob ↔ Firebase link (2026-09-10):** Idle Party AdMob app linked to Firebase project `idle-party-4a2e9`. User metrics in AdMob may take up to ~48h.

### Firebase Analytics setup (owner)

Phone product only (`com.idleparty.app`). Config file is in-repo:

`android/app/google-services.json` (project `idle-party-4a2e9`)

Event names, the consent gate, and Crashlytics are in
[ANALYTICS.md](ANALYTICS.md). Full event/param catalog:
[analytics_events.md](analytics_events.md). UMP consent gates Analytics and Crashlytics
(SETTINGS → AD PRIVACY). Analytics starts with Consent Mode denied and
updates after that form. Crashlytics is on from boot, also after a decline,
and carries no advertising ID. A decline still allows limited consent-mode
Analytics pings.
Spark only: do not
link BigQuery and do not upgrade the project to Blaze for this. Rebuild
Android after pull.

**If you ever re-download the JSON:** Project settings → Your apps → Idle Party
→ **google-services.json** → save over `android/app/google-services.json`.

DebugView (optional): `adb shell setprop debug.firebase.analytics.app com.idleparty.app` then `flutter run` on a device/emulator.

### Remote Config (owner)

Same Firebase project. The Android app fetches at boot and again after the consent form closes; the fetch does not wait on ad consent. A missing template, a failed fetch, or a number outside the allowed range keeps the shipped game. Gold piles are not keys.

**Published template (v2, 2026-11-30, with the 1.15.0 release):** `wisp_daily_cap` **8** and `wisp_interval_sec` **480** (owner yes). v1 (2026-11-24) had 6 / 600. The 1.15.0 code forces 8 / 480 anyway (later builds read both keys within the allowed range); 1.14.0 players who have not updated now also get 8 / 480 with the 1.14.0 WISP reward. The template also has `wisp_first_delay_sec` 90, `wisp_visible_sec` 10, `shop_featured_id` empty, `first_climb_auto_continue`, `first_climb_play_now`, `welcome_back_first_return_short`, and `town_enabled` (all `true`), unchanged. `vip_pass_listed` and `starter_pack_listed` are not in the template, so the shipped defaults (off) apply. Turn on `starter_pack_listed` only after the `starter_pack` product is active in Play Console.

**Published template (v6, 2026-12-14, current):** everything above, plus `first_boss_guaranteed_drop` `true`, `month_pass_listed` **`true`** (the `month_pass` product is active in Play Console), and the Christmas event as the default values of the five `live_event_*` keys: `live_event_id` `xmas_2026`, `live_event_mul` **2**, `live_event_name` `CHRISTMAS GOLD`, `live_event_start_utc` `2026-12-23T23:00:00Z`, `live_event_end_utc` `2027-01-01T23:00:00Z`. The template also still holds the expired `weekend_2026_12_11` condition (ended 2026-12-13 22:00 UTC), so the defaults are what phones get. Do **not** run `tool/weekly_event.py --publish` for the weekends of 25 Dec or 1 Jan: it overwrites the Christmas values. Clear `live_event_id` (or set the next weekend) after 2027-01-01 23:00 UTC. Undo: `python3 tool/remote_config.py rollback <version> --publish`.

| Key | Type | Shipped | Allowed |
|-----|------|---------|---------|
| `wisp_daily_cap` | Number | 8 | 1–12 |
| `wisp_first_delay_sec` | Number | 90 | 15–3600 |
| `wisp_interval_sec` | Number | 480 | 60–3600 |
| `wisp_visible_sec` | Number | 10 | 5–30 |
| `shop_featured_id` | String | empty | a SHOP product id, such as `ad_free` |
| `live_event_id` | String | empty (off) | any id, such as `winter_gold` |
| `live_event_mul` | Number | 1 (off) | above 1, at most 5 (gold multiplier) |
| `live_event_start_utc` | String | empty | ISO-8601 UTC, such as `2026-12-12T10:00:00Z` |
| `live_event_end_utc` | String | empty | ISO-8601 UTC, after the start |
| `live_event_name` | String | empty | player-facing name; empty shows the id as words (`WINTER GOLD`) |
| `rank_change_strip` | Boolean | true | `false` hides the launch rank line |
| `lpc_heroes_enabled` | Boolean | false | Debug/profile QA only: `true` turns on LPC fight bodies without a dart-define. Release builds always draw LPC fights where frames ship; GEAR and hub dolls stay on the cutout skeleton |

**Live event:** all of `live_event_id`, `live_event_mul` (above 1), and a valid start/end window must be set, or nothing happens. Inside the window, gold is multiplied and a gold strip under the top bar (town and cave) reads `NAME · x2 GOLD` with `Ends in …`. Opted-in players get one ping when the window opens (counts toward the 2-a-day cap, moved out of 22:00–08:00, skipped if the window is over by then). The phone reads the template at most every 12 hours and applies it on the next launch, so publish at least a day before the start. Clear `live_event_id` after the event.

**Weekend template (weekly event):** run `python3 tool/weekly_event.py` for the next Friday (add `--friday 2027-01-08` for another one). It prints the five `live_event_*` values and does a dry run; `--publish` sets them in Remote Config. Window: Friday 16:00 UTC to Sunday 22:00 UTC, gold x2, id `weekend_<friday>`, and a name that rotates by ISO week (`WEEKEND RUSH`, `GOLD FEVER`, `TREASURE WEEKEND`, `DRAGON HOARD`). Publish by Thursday so phones have the template before the start. The Discord announcer posts the opening automatically. Setting next weekend's values over the old ones is enough; there is no need to clear in between.

**Coming-up line:** in the 48 hours before a published window opens, the same gold strip shows `NAME · x2 GOLD` with `Starts in 1d 4h` (parchment border instead of gold). When the window opens it turns into the live `Ends in …` strip. Nothing is shown further ahead than 48 hours.

**Rank line:** once per launch, a few seconds after the home screen opens and only when Play Games is already signed in, the app reads the player's own rank on this month's KEY, GAUNTLET, GR and the PARTY board and compares it with the last launch (kept on the phone, not in the save). The biggest climb shows as `Up 3 places on KEY` · `Now #12` under the top bar; with no climb, the biggest drop shows as `2 players passed you on KEY`. No move, no line. Tap opens RANKS (and hides the line); 12 seconds hides it too. GA4 events `rank_change_shown` and `rank_change_tap` (param `dir`: up or down; `board`) show how often it is seen and tapped. `rank_change_strip` `false` turns it off.

Empty `shop_featured_id` lights the forever-scrolls bundle. That row stays off the SHOP shelf until Play returns the product, so no row is lit until then. Publish the template in Firebase for a change to ship. Debug `flutter run` keeps the fast lantern until a WISP number above actually differs. Release reads at most every 12 hours. A successful fetch logs `remote_tune`.

### Rewarded ads / AdMob (how money actually arrives)

Hub **POWERUPS** is already in the game. Payouts go **AdMob → your bank**, not through Idle Party servers.

**Wired:** Idle Party is in AdMob with Play store listing linked (**2026-09-09**). App ID and rewarded unit **POWERUPS hour** live in `lib/core/ad_config.dart`. Release Android builds use them; debug `flutter run` still uses Google sample ads so you do not click your own ads. AdMob ↔ Firebase linked **2026-09-10**.

**AdMob check:**

| Item | Status |
|------|--------|
| Account | ✅ Approved (“Ditt konto är godkänt”) |
| GDPR message | ✅ 1 active (Europeiska förordningar) |
| App ID | ✅ `ca-app-pub-4980376195917009~4491640230` |
| Rewarded unit | ✅ **POWERUPS hour** `…/5225353586` (matches code) |
| Store link | ✅ Play linked **2026-09-09** (`com.idleparty.app`) |
| App approval | ✅ Klart / annonsvisning aktiverad (2026-09-10 AdMob Apps) |
| Firebase link | ✅ AdMob ↔ Firebase project `idle-party-4a2e9` (2026-09-10); user metrics may take up to 48h |
| app-ads.txt | ✅ Hosted at `https://mahinika.github.io/app-ads.txt`; Play Website set to `https://mahinika.github.io` |
| Payment profile | ⏳ AdMob may show a payment-problem banner until AdSense payout settings are fixed |
| Identity payout verify | Later — only when earnings hit Google’s threshold |

**Still later (AdMob checklist):**

1. Smoke POWERUPS on a Play-installed build; confirm Apps → Idle Party shows requests/impressions. Prefer a tester account; avoid click-farming your own live ads.
2. Fix AdMob / AdSense **payment profile** banner if still red.
3. Optional later: US-state privacy message (not required for EU-first ship).

**Code fix (2026-08-22):** rewarded show used to finish when the ad *opened*, dispose the ad, and skip the reward. It now waits until the ad is dismissed and only then grants it. One ad is **+1 SCROLLS ticket**. A ticket buys a 2h scroll, or two tickets buy a 4h Full Boost. Time extends up to 24h. A WISP watch pays gold, not a time boost.

**Play Console (2026-08-21):**

- Data safety + Advertising ID declaration submitted with Alpha **57**.
- Do not ship sample IDs as “live” ads on production.

Closed testers watching a few ads will not pay rent. Real money needs many players (Play production or a large sideload audience).

### In-app update and rating (Play-installed Android)

Sideload and web stay quiet. Code: `PlayStoreUpdate`, `PlayReviewAsk`.

- **Cold start:** if Play reports a newer versionCode, the app blocks on `PlayUpdateRequiredScreen` until the update starts (immediate, then flexible, then the listing).
- **Hub:** a banner with **GET UPDATE** and **LATER**. LATER hides that versionCode (`dismissedPlayUpdateVersionCode`). SETTINGS shows **GET UPDATE** while the notice is up.
- **Rating:** the hub card waits for a later sitting (never the first) and a good moment: a boss this sitting, or a Welcome Back where the cave kept fighting, a boss fell, or the hub chest filled. It waits if a hunt is READY. **NOT NOW** hides it for 7 days, up to 3 times. **RATE ON PLAY** opens Google's in-app review (`in_app_review`), or the listing if Play will not show the sheet, and does not ask again. No loot and no tickets. `reviewPrompted`, `reviewAskCount`, `reviewSnoozeUntilMs`, and `sessionCount` survive Ascend and default when an old save lacks them. SETTINGS has the same **RATE ON PLAY**.

### Play Games setup (leaderboards + cloud)

1. Play Console → Play Games Services → link `com.idleparty.app`.
2. Enable player login + **Saved Games**.
3. Each calendar month create KEY + Gauntlet (+ Greater Rift) leaderboards and paste Android IDs into [`lib/core/play_leaderboard_ids.dart`](../lib/core/play_leaderboard_ids.dart). Party power is one all-time board, not a new board each month. The game lists those ranks on hub **RANKS** after sign-in. It does not open the Play Games leaderboard screen.
4. Put the numeric Games **App ID** in [`android/app/src/main/res/values/games-ids.xml`](../android/app/src/main/res/values/games-ids.xml).
5. OAuth consent screen + Android credential (package `com.idleparty.app` + signing SHA-1) so device sign-in works.
6. Test on a **Play-installed** build (internal/closed). GitHub sideload may soft-fail sign-in.

**Done for 2026-08:** Saved Games on; App ID `986358854278`; boards `Timed KEY 2026-08` (`CgkIhuXGvNocEAIQAA`) and `Gauntlet 2026-08` (`CgkIhuXGvNocEAIQAQ`); OAuth consent (external Testing) + scopes `games` / `games_lite` / `drive.appdata`; Android credential attached (Play App Signing SHA-1, package `com.idleparty.app`); owner Google account added as OAuth test user; Games **category** Role Playing; **icon** 512 + **feature graphic** 1024×500 from owned `app_icon`; **Description saved + Games project published**. Smoke on a Play-installed closed-test build near ship line. Sideload debug SHA-1 needs a second Android client if you test unsigned APKs. Leave Cloud OAuth consent in **Testing** (do not click Cloud “Publish app”).

**2026-09 Greater Rift:** Android ID `CgkIhuXGvNocEAIQAw` (`Greater Rift 2026-09`) wired in `play_leaderboard_ids.dart`. Published with the games project on 2026-09-29.

**2027:** `play_leaderboard_ids.dart` has real board ids for `2027-01`…`2027-12` (created via `tool/play_games_leaderboards.py`, see `docs/GOOGLE_API_ACCESS.md`). A month past the table falls back to the newest live id for each board type and RANKS shows the soft reuse notice. Publish the Games project before a build with these ids ships.

**Party power (all-time):** Android ID `CgkIhuXGvNocEAIQBA` (`Party Power`). Larger score wins. Published 2026-09-29. The client submits the current party power while signed in and lists it on hub **RANKS → PARTY**.

**2026-10:** intentionally reuses August KEY (`CgkIhuXGvNocEAIQAA`) / Gauntlet (`CgkIhuXGvNocEAIQAQ`) and September Ranked GR (`CgkIhuXGvNocEAIQAw`) until distinct October Console boards exist. Wired in `play_leaderboard_ids.dart`. A signed-in player still sees PARTY. SETTINGS and RANKS show a soft reuse notice — do not invent new Console IDs in docs ahead of Console.

Suggested Description (en-US):

> Grow a party of classic fantasy heroes, farm dungeons while you are away, and chase KEYSTONE, Gauntlet, and Ascend. Optional Play Games leaderboards and cloud save.

## Content rating / store listing notes

- [x] Content rating questionnaire (IARC): original 2026-08-08; **re-survey submitted 2026-09-08** — fantasy creature violence (often close-up, pixel, no blood), SHOP digital goods, no loot-boxes/trading/chat. Ads via Ads declaration (not in new IARC form). Preview: ESRB 10+ / USK 12 / PEGI 3 + IAP.
- [x] Short + full description (en-US only — no extra listing locales) from `docs/STORE_LISTING.md` (refresh listing when ship copy changes).
- [x] Phone screenshots + feature graphic: **8 phone shots submitted 2026-09-12** (1–2 combat; carousel matches itch). Icon owned `play_icon_512.png`. Tablet shots unchanged.
- [x] Keep release name / versionName in sync with `pubspec.yaml` and git tags `v*` — **`v1.12.83`** tagged + pushed 2026-08-29 (CI `build-apk.yml`); Play Alpha **112** submitted 2026-08-29.

## Production listing

- [ ] Promote internal → closed/open testing → production when ready.
- [x] **Google Play is primary** (production live 2026-09-09). Do not advertise GitHub Releases to players.

## CI reminder (optional signed artifacts)

Tag push `v*` may still run `.github/workflows/build-apk.yml` for signed APK +
AAB when secrets are set — useful for Play upload / private backups. That is
**not** the player install path. Do not advertise GitHub Releases in Discord,
README, or store-facing copy. Daily work stays on `main`.

## Agent: upload AAB from Cursor

Production upload is one Play Android Publisher API edit. Recipe:
`.cursor/skills/play-store-prep/reference.md`. The browser CORS path is only
for when that key cannot call the API. Update the Operator status table
after each submit. A commit is submitted, not live, until `tracks/production`
reads `completed` for that version.
