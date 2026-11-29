# Idle Party — Privacy

Idle Party is a single-player idle RPG. This document describes how the app handles data and is suitable for Google Play Data safety disclosures.

**Last updated:** 2026-11-29.

## Summary

- **No Idle Party account.** You do not create a username or password with us.
- **Optional Google Play Games.** You may sign in with Play Games for seasonal leaderboards and cloud save. This is opt-in and not required to play.
- **Optional rewarded ads.** On the Android app some buttons offer a short video for a reward: an **Ad Ticket** in **SCROLLS** (spent on timed scrolls such as Scroll of Damage, Gold, XP, Speed, Loot, Haste, Battle, and Rest), lantern (WISP) gold, a Welcome Back ×3, a CAMP level, a quest reroll, a revive or retry after a wipe, and a starter gold pouch on a fresh install. Each one is a button you tap. Ads do not play unless you start them and never interrupt a fight. Ad serving uses Google AdMob.
- **Tip a friend (optional).** From hub **SCROLLS** you may share a Play Store link that contains a short code stored in your save. If a friend installs from that link and opens the app, or types your code, the Android app may send Google **Firebase** a hashed install id, that code, and the time. You get 10 Ad Tickets on your save. No name, no email, and no record of who you texted or emailed. The message itself is sent by the app you pick (Messages, mail, Discord, and so on).
- **Analytics and crash reports (Firebase).** On Android builds that include Firebase configuration, the app may send anonymous usage events to **Google Firebase Analytics** (for example: app open, tutorial steps, first dungeon enter, first combat reward, first boss, Welcome Back, SHOP views and purchases, Ascend, session length, party wipe). It may also send crash stack traces to **Firebase Crashlytics**. This helps Cognifox Studio understand what works and what crashes. In the **EU/EEA**, ads follow the Google UMP consent prompt (**SETTINGS → AD PRIVACY**), shown after the first fight and before the first ad request. Analytics starts at boot with Consent Mode denied, then updates after that form. Crash reports are collected even if you decline ads. They do not include an advertising ID. Analytics may still send limited consent-mode pings without an advertising ID so Google can model aggregated measurement. If you accept, or outside regions where that form is required, Analytics events and crash reports are collected. Web playtest and builds without Firebase config do not send analytics or crash reports.
- **Remote settings (Firebase).** On those same Android builds, the app may fetch a few game settings from **Google Firebase Remote Config** (which SHOP row is highlighted, and feature flags). The fetch uses an installation ID. It does not wait on ad consent and does not include your save or an advertising ID. If Firebase is missing, the game uses the settings shipped in the app. WISP cadence stays on the numbers in the app.
- **Local save by default.** Progress is stored on your device (e.g. SharedPreferences / platform equivalent).

## Data the app stores locally

Typical save data may include party progress, gear, gold/meta currency, settings, and related gameplay state. That stays on the device unless you choose to move it.

**Optional local session notes:** in **MORE → SETTINGS** you may turn on a short on-device session log and copy it to the clipboard. That log is **not** uploaded to Idle Party or Firebase; it stays on your device until you clear app storage or uninstall.

**Optional away reminders:** after your first boss, the app may ask if you want a quiet chest line while hub gold fills (it goes away when you open the game) and at most a couple of local pings a day, when the chest is full or in the morning or evening when a prize is waiting. Never during a fight. That uses the Android notification permission **only if you tap YES**. Reminders stay on the device; Idle Party does not send them through a server. Turn them off in **MORE → SETTINGS → ACCOUNT**. Declining or turning them off may log an anonymous `notify_opt_out` analytics event (same Firebase path as other optional events).

## Optional Play Games (leaderboards + cloud save)

If you sign in with **Google Play Games**:

- **Leaderboards:** the app may submit opt-in scores to Google’s leaderboard service, and show those public Play Games names and ranks inside **RANKS**. Seasonal boards: best timed KEY + clear time, best Gauntlet floor, and best Greater Rift tier + clear time for the calendar month. All-time board: party power (level, worn gear, Ascend, and blessings).
- **Cloud save:** the app may upload a progress snapshot to Google Play Games **Saved Games** so you can restore after reinstall or on another device signed into the same Play Games profile.
- Google hosts that data under Play Games / your Google account. Idle Party does not run its own cloud save or leaderboard server.

You can keep using the game fully offline without signing in. Clipboard export/import remains available as a manual backup.

## Optional clipboard export / import

The app may let you **copy a save to the clipboard** or **paste a save from the clipboard** so you can back up or move progress. That is optional and user-initiated. Idle Party does not upload clipboard contents to a server.

## Network

Aside from normal OS / store behavior (install, updates), optional Play Billing
when you buy from SHOP, optional Play Games calls when you opt in, optional
Firebase Analytics and Crashlytics on Android (see below), Firebase Remote Config
on Android, which does not wait on ad consent (see below), optional friend-invite
checks on Android (see below), and optional AdMob when you choose a rewarded ad, Idle
Party does not require an Idle Party account. Google hosts Firebase. Idle
Party does not run its own server.

On **Google Play installs** (Android), the app may ask Google Play whether a newer Idle Party is available and show an in-app notice. That check goes to Google, not to an Idle Party server. Sideloaded APKs skip it.

On **Android**, when a rewarded-ad button is about to be offered or you tap it, Google AdMob may load an ad over the network. That can include an advertising ID and a consent prompt (EU/EEA). Web playtest builds do not show real ads.

## Analytics (Firebase Analytics)

On **Android** builds that include Firebase configuration (`google-services.json`):

- Google **Firebase Analytics** may receive **anonymous** app events (device/app identifiers under Google’s policies; not an Idle Party login).
- The SDK may initialize when the app starts (not only when you open SCROLLS). Nothing is sent until the consent check finishes. If you accept, typical events include: session start, session length, first time the game is playable, the boot and new-game steps, first dungeon enter (including seconds until combat), first combat gold, first boss, Welcome Back (and whether a watch was offered or finished), SHOP opened and a purchase granted, first return on a later UTC day, enter/leave dungeon, Ascend, party wipe, and (if you answer the reminder card) whether away reminders were turned on or off. A new purchase also includes the Play price and currency when Play has listed that pack, and a cancelled or failed purchase is logged with the product id and a short reason. A sample of gold earned and spent (about 1 in 10) is logged by source. User properties record the install day, days since install, and whether Ad-free or Season pass premium is owned. Events do **not** include your save file or clipboard backups.
- If you decline in the **EU/EEA**, Analytics may still send limited consent-mode pings without an advertising ID so Google can model aggregated measurement. Those pings are not your save.
- **Firebase Crashlytics** records a crash stack trace and the app version even if you decline ads. It does not send your save, a name, or an advertising ID.
- In the **EU/EEA**, the Google consent form (UMP) gates full analytics and ad identifiers. Crash reports are not gated by that form. You can change or withdraw that consent later in **SETTINGS → AD PRIVACY**.
- Analytics and crash reports are not sent from web playtest builds, Flutter tests, or Android builds that lack Firebase config.

Idle Party does not run its own analytics server; Google hosts Firebase.

## Remote settings (Firebase Remote Config)

On **Android** builds that include Firebase configuration. Ad consent is not required:

- The app may ask Google for a small set of settings: lantern timing and which SHOP row is highlighted.
- That request does not include your save, party, or clipboard.
- If the request fails, the app keeps the settings that shipped with the build. A decline of ads does not stop this fetch.
- Web playtest builds and Flutter tests do not fetch these settings.

## Tip a friend (Android)

Hub **SCROLLS → TIP A FRIEND** is optional:

- Your save keeps a short invite code. Sharing opens the phone's share sheet. Idle Party does not send the SMS, email, or chat itself, and does not ask for SMS permission.
- The shared text includes a Play Store link with that code, and the code in plain words.
- When a friend installs from the link and opens the app, or types the code in **SCROLLS**, the app may write to **Cloud Firestore** in the same Firebase project: a hashed Android install id, the invite code, and the time of the write. That is how the inviting save learns a friend arrived.
- The inviting save then receives **10 Ad Tickets** per new install, up to 30 friends. Tickets stay in the local save.
- There is still no Idle Party username or email. The anonymous Firebase sign-in used for this write is not a player profile.
- Web playtest builds do not use the friend list. If Firebase is not configured, the share sheet can still open and the ticket grant waits.

## Optional real-money SHOP (Android / Google Play)

Bottom-tab **SHOP** offers Ad-free, Long Away, and a Supporter pack, plus a
Cinder pouch and Season pass premium (a one-time unlock, not a subscription)
when Google Play lists them. Forever scrolls are not listed unless Google Play
sells that product.
Purchases go through **Google Play Billing**. Google processes the
payment; Idle Party does not run its own payment server. Purchase ownership for
one-time packs is stored in your local save (and optional Play Games cloud save
if you opt in). Sideloaded APKs cannot complete Play Billing buys.

## Optional rewarded ads (Android)

Hub **SCROLLS** is opt-in:

- You choose when to watch. Combat is never interrupted by an ad.
- In **SCROLLS**, one finished ad grants **1 Ad Ticket**. Other buttons pay lantern gold, a Welcome Back ×3, a CAMP level, a quest reroll, a revive or retry after a wipe, or a starter gold pouch on a fresh install. Ad-free skips the video and pays the same reward. Spend tickets on Scroll of Damage (+40% ATK 2h), Scroll of Gold (×2 gold 2h), Scroll of XP (+50% party XP 2h), Scroll of Speed (+30% walk 2h), Scroll of Loot (+40% item find 2h), Scroll of Haste (+25% dungeon speed 2h), Scroll of Battle (ATK+gold for 4h / 2 tickets), or Scroll of Rest (next offline gold ×3). Timers stack per buff up to 24h.
- Google AdMob serves the ad. Idle Party does not run its own ad server.
- In the **EU/EEA**, a Google consent form (UMP) appears after the first fight and before the first ad request. The form sets ad consent. Crash reports stay on without an advertising ID. Analytics may still send limited consent-mode pings without an advertising ID.
- You can change or withdraw that consent later in **SETTINGS → AD PRIVACY** (Android).
- AdMob may be **linked** to the same Firebase / Google Analytics project so Cognifox Studio can see aggregated ad performance and (when enabled) impression-level revenue alongside analytics. That sharing stays inside Google’s products under their policies.

## Delete your data / sign-out

Idle Party does not create its own username or password. Optional Play Games sign-in uses your Google account.

To stop sharing progress or scores with Play Games:

1. In the app, open **MORE → SETTINGS** (Play Games) and stop using cloud/boards; you can also revoke access in Google Account.
2. On the web, open your [Google Account third-party apps](https://myaccount.google.com/permissions) and remove Idle Party / Play Games access.
3. You can also delete Play Games activity from your Google Account.

To limit or stop Firebase Analytics / AdMob identifiers in the EU/EEA, use **SETTINGS → AD PRIVACY**, or clear app storage / uninstall. Remote Config still fetches with an installation ID. Crash reports stay on without an advertising ID. Google may retain aggregated analytics under their policies.

Friend-invite rows are a hashed install id, a short code, and a time. Clearing app storage or uninstalling stops new writes from that phone. Google may keep those rows under their policies. There is no Idle Party account to delete.

Local save on the device is removed when you clear the app’s storage or uninstall. Android Auto Backup may restore the save-file copies only. Shared preferences, databases, ad ids, and Play credentials are excluded. Play Games cloud save is the way to carry a save to another device. Clipboard backups you made yourself stay on your device until you delete them. A clipboard import keeps Play purchases that already belong to this device; it does not grant purchases pasted in from another save. FOREVERSCROLLS is a local code, not a Play purchase.

## Children

The game is intended as a general-audience idle RPG. It does not collect personal information for profiles. Optional Play Games, optional rewarded ads (AdMob), Firebase Analytics, Firebase Remote Config, and the optional friend-invite list may process identifiers under Google’s policies when those features run. The game is not directed at children.

## Changes

If privacy practices change, this document will be updated and Play Data safety answers should be revised to match.

## Contact

Questions about this privacy policy or Idle Party data practices:
**cognifoxstudio@gmail.com** (Cognifox Studio).
