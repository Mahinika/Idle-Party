# Firebase Analytics events (Idle Party)

Same consent gate as [ANALYTICS.md](ANALYTICS.md): UMP / **SETTINGS → AD PRIVACY**.
Web, Flutter tests, and builds without `google-services.json` send nothing.
Install funnel and the Firebase explorations: [ANALYTICS_FUNNELS.md](ANALYTICS_FUNNELS.md).

Flutter tests set `FLUTTER_TEST`, so the Android SDK is never created.
`debugSink` in tests records names locally only. A debug or emulator build
of `com.idleparty.app` does send. Filter those with the `build_mode` user
property (`debug` / `profile` / `release`).

Implementation: [`lib/core/app_analytics.dart`](../lib/core/app_analytics.dart),
names and buckets in [`lib/core/analytics_events.dart`](../lib/core/analytics_events.dart),
once-per-install funnel in [`lib/core/funnel_analytics.dart`](../lib/core/funnel_analytics.dart).

## Automatic (Firebase)

| Event | Notes |
|---|---|
| `first_open` | Firebase only. Local stamp in the save funnel; the SDK call is dropped. |
| `session_start` | Firebase session. The app does not log this name. `app_cold_start` is one process boot. |

## Session

| Event | Params | When |
|---|---|---|
| `app_cold_start` | `days_since_install` (optional) | Once per process after a save loads (boot, slot load, new game). |
| `session_length` | `seconds` | App backgrounds after ≥15s foreground. |

## Install onboarding (prefs, once)

Flags: `idle_party_onboarding_funnel` and `idle_party_install_ms` in
SharedPreferences. Not save fields. An existing save with an empty flag
list is marked done and emits nothing.

| Step | Event | Params | When |
|---|---|---|---|
| 1 | `onboarding_launch` | `step_index` | First launch with no save. |
| 2 | `first_enter` | `step_index`, plus the per-save params | First dungeon enter this install. Later saves still log `first_enter` without `step_index`. |
| 3 | `first_upgrade` | `step_index` | First TRAIN (forge gold) spend this install. |
| 4 | `first_boss` | `step_index` | First boss clear this install. |
| 5 | `first_craft` | `step_index`, `slot` | First successful Apex craft. Once. |
| 6 | `welcome_back` | `step_index` plus the card params | First Welcome Back card. Later cards omit `step_index`. |

## First-session funnel (per save)

| Event | Params | When |
|---|---|---|
| `boot_intro_shown` | — | Boot intro once per install (prefs). |
| `start_menu_shown` | — | Title once per install. |
| `new_game_shown` | — | New game picker once per install. |
| `new_game_confirmed` | — | START on new game once per install. |
| `app_ready` | — | New game ready once per install. |
| `first_enter` | `dungeon_id`, `seconds_to_combat` | First dungeon enter. |
| `time_to_combat` | `seconds` | With first enter when timing known. |
| `first_reward` | — | First combat gold. |
| `first_boss` | — | First boss clear. |
| `first_upgrade` | — | First forge gold spend. |
| `d1_return` | `days_since_install` | First open on a later UTC day. |
| `d7_return` | `days_since_install` | First session on or after UTC day 7 (once). |
| `d14_return` | `days_since_install` | First session on or after UTC day 14 (once). |
| `d30_return` | `days_since_install` | First session on or after UTC day 30 (once). |
| `boss_clear` | `dungeon_id`, `floor` | Every boss room clear (not first-boss funnel). |
| `daily_run_complete` | `dungeon_id`, `floor` | Daily Run echo cleared and reward claimed. |
| `notify_prompt_shown` | — | Away-reminder opt-in card shown. |
| `notify_later` | — | Player tapped LATER on that card. |
| `coach_step` | `tip_id` | First-session coach tip completed (`dismissTip`). |
| `tutorial_start` | `step_id`, `step_index`, `cohort` | Tutorial becomes active. Once per save slot. |
| `tutorial_step_shown` | `step_id`, `step_index`, `cohort` | A step card is shown. Once per step. |
| `tutorial_step_complete` | `step_id`, `step_index`, `cohort`, `reward_amount`, `auto` | Step settled. `reward_amount` is always present, including 0. `auto` is 1 when the step completed itself. |
| `tutorial_skip` | `step_id`, `step_index`, `cohort`, `reward_amount` | SKIP ends the tutorial. `reward_amount` is 0. |
| `tutorial_complete` | `step_id`, `step_index`, `cohort` | The chain finished. |
| `tutorial_tip_shown` | `step_id`, `step_index`, `cohort`, `tip_id` | SHOP or CRAFT tip card. |
| `earn_virtual_currency` | `virtual_currency_name`, `value`, `source`, `step_id` | Tutorial gold only on this path when `source` is `tutorial`. Once per paid step per save slot. Unsampled. |

## Welcome Back & rewarded ads

| Event | Params | When |
|---|---|---|
| `welcome_back` | `where`, `seconds`, `gold`, `seconds_bucket`, `gold_bucket`, and `step_index` on the first card this install | Every Welcome Back card. |
| `welcome_back_ad_offer` | — | WATCH visible on card. |
| `welcome_back_ad_tap` | — | WATCH tapped. |
| `welcome_back_ad` | `gold`, `essence`, `seconds_bucket` | Watch finished; loot tripled (gold at least 30 minutes of hub income). `seconds_bucket` uses the same ranges as `welcome_back`. |
| `welcome_back_ad_skip` | — | User closed ad early. |
| `rewarded_offer` | `placement` | Preload when offer UI shows. |
| `rewarded_tap` | `placement` | User started a rewarded watch. |
| `rewarded_complete` | `placement`, `reward_gold`, `tickets_granted`, `income_minutes`, `tickets_today`, `wisp_claims_today` | Full watch. Gold and ticket counts are 0 when that placement does not grant them. `income_minutes` is a bucket of hub-income minutes (`0`, `lt_30m`, `30_60m`, `1_2h`, `2_4h`, `4h_plus`). `tickets_today` is extra ticket ads used today; an extra-ticket watch counts itself. `wisp_claims_today` is lantern taps today. |
| `rewarded_skip` | `placement` | Dismissed before reward. |
| `rewarded_load_fail` | `placement`, `reason` (`preload`, `load`, `show`, `not_ready`, `timeout`), `code` (AdMob error code, load failures only) | One failure. A preload fail is not a second event. After a failed load, background preloads back off 30 s, doubling to 10 min; a tap still tries once. |

Placements: `welcome_back`, `reinstall_pouch`, `wisp_gift`, `powerups`, `camp_ad`, `scroll_well`, `quest_reroll`, `wipe_retry`, `wipe_revive`.

| Event | Params | When |
|---|---|---|
| `ad_daily_cap_hit` | `placement`, `cap` | A daily cap blocked another grant, or the grant that filled it (WISP, extra tickets, CAMP). |
| `scroll_spent` | `buff_id`, `tickets` | A SCROLLS ticket was spent. `buff_id` is the catalog id (`atk`, `gold`, `xp`, `move`, `loot`, `speed`, `bundle`, `offline`). |
| `scroll_well_free` | — | SCROLLS Daily Well: free Ad Ticket claimed (UTC day). |
| `scroll_well_ad` | `step` (2 or 3) | Well bonus ad finished (+1 ticket). Free claim is step 1. |
| `wipe_revive_cinders` | `cost`, `dungeon_id`, `floor`, `gauntlet` (0/1) | Wipe revive paid with Cinders. |
| `quest_reroll` | `slot`, `left_today` | Daily or Side quest rerolled. |

## SHOP (Play Billing)

| Event | Params | When |
|---|---|---|
| `store_view` | — | SHOP tab opened. |
| `store_product_view` | `product_id` | Each product row first shown that visit. |
| `ad_free_nudge_view` | `product_id` (`ad_free`) | SCROLLS or CAMP showed the one-time Ad-free line. Once per save. |
| `ad_free_nudge_tap` | `product_id` (`ad_free`) | Player tapped that line. SHOP opens after. |
| `store_purchase_start` | `product_id` | Buy sheet opened. |
| `store_purchase` | `product_id`, and `value` + `currency` when Play has listed that pack | New grant (not restore). |
| `store_purchase_cancel` | `product_id` | User dismissed the sheet (`PurchaseStatus.canceled`, or a Play error whose code is user-cancel). |
| `store_purchase_fail` | `product_id`, `reason` (`sheet_unavailable`, `play_error`, `save_failed`) | Sheet did not open, Play error, or the grant did not save. |

## Meta & dungeon

| Event | Params | When |
|---|---|---|
| `ascend` | `from_al`, `to_al` | Ascend. |
| `enter_dungeon` | `dungeon_id`, `key_level`, `floor` | Enter. |
| `leave_dungeon` | `dungeon_id`, `floor` | Leave. |
| `party_wipe` | `dungeon_id`, `floor`, `streak` | Wipe. |
| `offline_gold` | `gold` | Welcome Back paid gold (repeat). |
| `offline_hold` | `gold` | First empty Welcome Back. |
| `notify_open` | `channel` (`away_ping`, `chest_tray`) | Local notification opened. |
| `notify_opt_in` / `notify_opt_out` | `source`, optional `reason` | Away reminders. |
| `friend_invite_share` | none | TIP A FRIEND: the share sheet opened with this save's code. |
| `friend_code_apply` | `source` (`typed`, `install`), `status` (`accepted`, `duplicate`, `self`, `full`, `unknownCode`) | A friend code was claimed. |
| `friend_invite_paid` | `friends` | New friends were paid out to the inviter (10 Ad Tickets each). |
| `review_prompt` | `source` | Rating ask. |
| `remote_tune` | (lantern keys) | Remote Config applied. |
| `earn_virtual_currency` / `spend_virtual_currency` | `virtual_currency_name` (`gold`), `value`, `source` | Gold wallet grant or spend (`EconomyService.logGoldDelta`). Sampled 1 in 10 to stay under event limits. |

## Welcome Back buckets

| Param | Values |
|---|---|
| `seconds_bucket` | `lt_1m`, `1_5m`, `5_15m`, `15_60m`, `1_4h`, `4_8h`, `8h_cap` |
| `income_minutes` | `0`, `lt_30m`, `30_60m`, `1_2h`, `2_4h`, `4h_plus` |
| `gold_bucket` | `0`, `1_49`, `50_199`, `200_999`, `1k_5k`, `5k_plus` |

## User properties

Set on cold start, on resume, and after a Play grant saves. `first_open` and
`session_start` stay automatic.

| Property | Value |
|---|---|
| `install_cohort` | UTC `YYYYMMDD` of the prefs install clock. For a save that already existed, that is the first launch of this build. |
| `days_since_install` | Whole UTC days since that clock. Updated on resume. |
| `ad_free` | `true` or `false`. |
| `season_pass` | `true` or `false` (`paidSeasonPass`). |
| `build_mode` | `debug`, `profile`, or `release`. |

## Limits

Event and param names: 40 characters, start with a letter. String values: 100.
At most 25 params. User property names: 24. User property values: 36.
Bool params are sent as 0/1. `gauntlet` is 0/1.

## Crashlytics custom keys

| Key | Value |
|---|---|
| `zone_id` | `hub` or current `dungeon_id` |
| `app_version` | `ChangelogCatalog.currentVersion` (+ git SHA on test APKs) |

## DebugView (test APK)

```bash
adb shell setprop debug.firebase.analytics.app com.idleparty.app.test
```

Rebuild with repo `google-services.json` that includes `com.idleparty.app.test`;
see [ANALYTICS.md](ANALYTICS.md).
