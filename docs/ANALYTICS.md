# Idle Party — measurement

Firebase project in `android/app/google-services.json`: **`idle-party-4a2e9`**
(Android app `com.idleparty.app`). Analytics and Crashlytics only. Both are
on the free Spark plan. Do not link BigQuery. Do not upgrade the project to
Blaze for this.

The sideload test package `com.idleparty.app.test` needs its own client in
the same `google-services.json` (register it in Firebase; see below). Without
that client, test APK builds fail in CI. Play release uses `com.idleparty.app`
only.

## Consent

The manifest keeps Analytics and Crashlytics collection off, and the four
Consent Mode signals denied, until Dart finishes the Google UMP check
(`ConsentInformation.canRequestAds`). That is the same prompt as rewarded
ads. **SETTINGS → AD PRIVACY** runs the check again.

After the check, Analytics collection turns on. A yes sets all four signals
to granted (`analytics_storage`, `ad_storage`, `ad_user_data`,
`ad_personalization`). A no, or a check that times out, leaves them denied.
Denied Analytics may still send limited consent-mode pings without an
advertising ID so Google can model aggregated measurement. Crashlytics and
Remote Config stay off on a no.

Outside the EU/EEA, Google may allow collection without a form. Web, Flutter
tests, and a build with no `google-services.json` send nothing.

No Idle Party user id is attached. Events do not include the save file.
`store_purchase` carries `product_id`, plus `value` and `currency` when Play
has listed that pack. That is the funnel price. The automatic
`in_app_purchase` event, after Google Play is linked in the Firebase console,
is the Monetization row. Do not add those two amounts together.

## Event plan

Full catalog with params: [analytics_events.md](analytics_events.md).
The install funnel, user properties, and the Firebase explorations to
create: [ANALYTICS_FUNNELS.md](ANALYTICS_FUNNELS.md).

Firebase also auto-collects `first_open`, `session_start`, and engagement
time when collection is on. The app does not log `first_open` itself
(Firebase rejects that name). The local funnel still stamps it so the rest
of the chain has an install day.

| Moment | Event | When |
|---|---|---|
| First launch | `onboarding_launch` | Once per install, prefs. `step_index` 1. Not `first_open` (Firebase owns that). |
| First open | `first_open` | Firebase automatic. Not sent by our code. |
| Tutorial | `boot_intro_shown`, `start_menu_shown`, `new_game_shown`, `new_game_confirmed` | Once per install, before a save exists. |
| Playable | `app_ready` | Once, when a new game is ready. |
| Guided tutorial | `tutorial_start`, `tutorial_step_shown`, `tutorial_step_complete`, `tutorial_skip`, `tutorial_complete`, `tutorial_tip_shown` | Once per save slot. Params `step_id`, `step_index`, `cohort` (`new` or `existing`). `tutorial_step_complete` always has `reward_amount` (0 when a step was already done, on replay, or after SKIP). `watch_fight` sends `auto=1`. Tips send `tutorial_tip_shown` with `tip_id`. Not sent from a debug or capture build. |
| Tutorial gold | `earn_virtual_currency` | One event per paid step per save slot, unsampled. `source` is `tutorial`, `virtual_currency_name` is `gold`, `value` is the wallet grant. A 0 grant sends no earn event. This is not combat income and does not use the 1-in-10 gold sample. |
| First fight | `first_enter`, `time_to_combat` | Per save. The install funnel adds `step_index` 2 on the first `first_enter` only. `seconds` on `time_to_combat`. `first_enter` also carries `seconds_to_combat` and `dungeon_id`. |
| First TRAIN | `first_upgrade` | First forge gold spend. Per save. `step_index` 3 on the first one this install. |
| First gold | `first_reward` | Once per save. |
| First boss | `first_boss` | Once per save. `step_index` 4 on the first one this install. |
| First craft | `first_craft` | Once per install, the first successful Apex craft. `step_index` 5. `slot` is the equipment slot. |
| Next day | `d1_return` | Once, the first later UTC day. |
| Welcome Back shown | `welcome_back` | Every return card. `where` is `hub` or `dungeon`, plus `seconds` and `gold`. The first card on an install also has `step_index` 6. |
| Ad offered | `welcome_back_ad_offer` | The watch button is on that card. Hidden before the first boss, when gold is already ×3, and for ad-free or Forever Rest. |
| Ad watched | `welcome_back_ad` | The watch finished and gold was granted. `gold` is the extra amount. |
| SHOP viewed | `store_view` | Each time SHOP is opened. |
| Purchase | `store_purchase` | A new Play grant. `product_id`, plus `value` and `currency` when Play has listed that pack. Restores are not purchases. |
| Purchase failed | `store_purchase_fail` | Sheet did not open (`sheet_unavailable`), Play error (`play_error`), or the grant did not save (`save_failed`). A user cancel stays `store_purchase_cancel`. |
| Ascend | `ascend` | `from_al`, `to_al`. |
| Session length | `session_length` | App goes to the background after at least 15 seconds in the foreground. `seconds` is that stint. |

## Also sent

These were already in the app. Same consent gate.

| Event | When |
|---|---|
| `enter_dungeon` | Enter. `dungeon_id`, `key_level`, `floor`. |
| `leave_dungeon` | Leave. `dungeon_id`, `floor`. |
| `party_wipe` | Wipe. `dungeon_id`, `floor`, `streak`. |
| `wipe_revive_ad` | Rewarded revive after wipe. `dungeon_id`, `floor`, `gauntlet` (0/1). |
| `scroll_well_free` | Free Well step. `step` (1). |
| `scroll_well_ad` | Well ad step. `step` (2 or 3). |
| `wipe_revive_cinders` | Cinder revive after wipe. `dungeon_id`, `floor`, `gauntlet`, `cost`. |
| `quest_reroll` | Quest reroll after ad or Ad-free. `slot` (`daily`/`side`), `left_today`. |
| `offline_gold` | Welcome Back paid gold. `gold`. The funnel mark is once; the event repeats. |
| `offline_hold` | First Welcome Back with no gold. Once. |
| `review_prompt` | Rating card. `source` is `card` or `settings`. |
| `notify_opt_in` / `notify_opt_out` | Away-reminder choice. |
| `notify_open` | A reminder was tapped. `channel` (`away_ping` / `chest_tray`), `kind` (`morning`, `evening`, `gold_full`, `pet`, `fight_cap`, `chest_tray`, `lapse_3d`, `lapse_7d`, `live_event`), `cold_start` 1 when the tap launched a closed app (counted from launch details; before this, those taps were missed). |
| `friend_invite_share` / `friend_code_apply` / `friend_invite_paid` | TIP A FRIEND: share sheet opened, code claimed (`source`, `status`), friends paid (`friends`). |
| `remote_tune` | A Remote Config fetch applied. Lantern numbers only. |

## Crashlytics

Fatal Flutter errors and uncaught async errors are recorded. Crashlytics
turns on only when the UMP check says ads can be requested. A decline keeps
crash reports off. A crash report shows up after the next cold start. There
is no crash button in the game.

`FirebaseInitProvider` is removed in the Android manifest. That provider
called `FirebaseApp.initializeApp` on the main thread before the first
frame, and Crashlytics plus Firebase Sessions start inside that call. On
1.13.6 that blocked cold start (Play icon, then “Idle Party svarar inte”).
`Firebase.initializeApp` runs after the Cognifox frame, on the plugin
background pool. Dart errors that happen before that attach are queued and
sent once Crashlytics is up. Saves are unchanged.

## Already in this Firebase project

Not added here. Do not grow them for measurement.

- Remote Config (lantern timing and the featured SHOP id), after the same consent check.
- Anonymous Auth and Cloud Firestore for the optional friend invite. Spark free quotas apply. This change does not add reads or writes.

## What the owner turns on

In the Firebase console for **`idle-party-4a2e9`**:

1. Open **Crashlytics**. If it asks to get started, enable it. Stay on Spark. Do not link **BigQuery**. Do not upgrade to Blaze.
2. Google Analytics is already the destination for the events above. Leave it linked. Do not add a second analytics product.
3. Play Android app is `com.idleparty.app`. For sideload QA APKs, also register **`com.idleparty.app.test`** (nickname e.g. Idle Party Test), download `google-services.json`, and commit it when it lists **both** package names under `client[]`. That test app is not on Play; it only enables Analytics/Crashlytics on test APKs. Optional until committed: GitHub secret **`GOOGLE_SERVICES_JSON`** (full file) or **`FIREBASE_TOKEN`** from `firebase login:ci` so the test APK workflow can register the app and merge the test client automatically (`tool/ci/firebase_register_test_app.sh` locally).
4. Play Data safety already lists Diagnostics. Crash stack traces are crash logs. If that row is off, turn **Crash logs** on (collected, shared with Google Firebase, purpose Analytics) before the next Play upload. This change does not upload an AAB. Before the next upload, re-read the Analytics row that says collection is optional via UMP: a decline can still send limited consent-mode pings.
5. No new consent form. **SETTINGS → AD PRIVACY** remains the switch.
6. **Google Play.** Linked **2026-11-01** for `com.idleparty.app` only. Google Analytics (purchase revenue) and Crashlytics are on. App Distribution stays off. Idle Party Test has no Play app, so it stays unlinked. Revenue shows as `in_app_purchase` and in Monetization, often within a couple of days. Leave the AdMob link from 2026-09-10 as it is. `store_purchase` also carries `value` and `currency` when Play has listed the pack. Do not add that amount to `in_app_purchase`.
7. **Funnel.** Done **2026-11-01**. Key events marked that day: `first_boss` and `d1_return`. `first_open` and `in_app_purchase` were already key events. `store_purchase` and `rewarded_complete` have not arrived in the last 28 days, so Analytics cannot star them yet. Exploration **Första sessionen** is a closed funnel (Upptäck, last 28 days, 4 Oct–31 Oct 2026): `first_open` 196 → `first_enter` 148 → `first_boss` 82 → `first_reward` 3 → `in_app_purchase` 0. `first_reward` stands in for `rewarded_complete`. `in_app_purchase` stands in for `store_purchase` and is the revenue row. Do not add `store_purchase` value on top of `in_app_purchase`. Swap those two steps once the real events fire. Monetization (Rapportering för spel → Intäktsgenerering, same 28 days): total revenue 0.52 USD, all of it AdMob. E-commerce revenue and buyers are 0. Play purchase amounts are not in yet; the Play link is from the same day.
8. **Crashlytics email.** Done **2026-11-01** for the Idle Party app: Settings → Alerts → Crashlytics → Basic Alerts → New fatal issues → Email. Project email alerts are on. New ANR and velocity are still off. Velocity needs at least 10 users in 30 minutes, and the default threshold is 1% of sessions and 25 users. If the first fatal email never arrives, check the inbox for a channel verification from Google.

DebugView, on a `com.idleparty.app` build:

```bash
adb shell setprop debug.firebase.analytics.app com.idleparty.app
```
