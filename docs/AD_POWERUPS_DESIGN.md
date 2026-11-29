# POWERUPS design — Ad Tickets → buff shop (Variant B)

**Status:** Shipped in code (Ad Tickets → buff shop).  
**Research base:** Brick Inc–style ad currency → shop (see session research /
plan *Ad-valuta research*).  
**Related:** [SHOP_MONETIZATION.md](SHOP_MONETIZATION.md) (real-money ladder).

## Goal

Replace today’s **direct** loop (watch ad → fixed ×2 gold +25% ATK for 3h) with:

1. Watch a rewarded ad → earn **Ad Tickets** (soft currency).
2. Spend tickets in a small **POWERUPS shop** on the buff you want, when you want it.

Same principles as SHOP: opt-in only, never interrupt combat, F2P and payers get
the **same** buffs (payers skip watching / buy tickets).

## Why this shape

| Need | Choice |
|------|--------|
| Player agency | Tickets bank; shop has a few clear rows |
| Avoid Brick Inc currency clutter | **One** new currency + ≤4 shop rows |
| Fairness first | Buffs stay near today’s power — **not** +100% ATK |
| Hub calm / AL20 chase | Entry is a small hub FAB; TODAY stays primary |
| IAP honesty | SHOP sells tickets or time on the **same** buffs |

## Player-facing names (English UI)

| Term | Meaning |
|------|---------|
| **Ad Ticket** | Soft currency from watching one ad (or from SHOP) |
| **SCROLLS** | Sheet / shop title |
| **WATCH** | Earn +1 Ad Ticket |
| **USE** / row buttons | Spend tickets on a buff |

No second jargon name (“ad coins”, “video points”). One word: **Ticket**.

## Loop

```mermaid
flowchart LR
  fab[Hub_FAB]
  sheet[POWERUPS_sheet]
  watch[WATCH_ad]
  tickets[Ad_Tickets]
  buy[USE_buff_row]
  active[Buff_timer]

  fab --> sheet
  sheet --> watch --> tickets
  tickets --> buy --> active
```

## Hub entry (UX)

- **Row under the cave button** on the hub (portrait). One tap opens the sheet.
  Hidden until the first boss, same gate as SHOP. The map corner keeps RANKS.
- The row shows:
  - Rolled-scroll glyph (`UiGlyph.scroll`).
  - Ticket count badge when tickets > 0.
  - Title `SCROLLS` and a short line (`Watch an ad for 1 ticket`, or the ticket / buff state).
  - Torch edge so it reads on a 360px phone without a second brown primary.
- Buff icons always stack **above** the FAB (and above FLASK in dungeon): sword
  (ATK), gold coin, tome (XP), boots (walk), chest (loot), wand (haste),
  campfire (rest). Gray when off, full color + remaining time when on.
- Tap FAB → bottom sheet with blocks:
  1. **THE WELL** — 1 free ticket + 2 ad steps per local day, then 8 extra WATCH
     ads per local day.
  2. **WISP** — daily lantern cap in the cave (see [wisp_gift.dart](../lib/core/wisp_gift.dart)).
  3. **Spend** — catalog rows (below).
- After the third finished rewarded watch (SCROLLS, WISP, CAMP, Welcome
  Back, or wipe — preview tickets do not count), one quiet line can show:
  `Tired of ads? Ad-free hides every video and gives five free tickets each day`. It opens SHOP. Once per
  save, on SCROLLS or on CAMP after today's five free levels are used.
  Hidden on Welcome Back, hidden over the fight itself, hidden for Ad-free
  and Forever Rest, and hidden until Play returns `ad_free`. A sideload QA
  APK (git SHA compiled in, package `com.idleparty.app.test`) may show the
  line without that product, because Billing cannot see the Play app's SKU.
  A debug build may show the CAMP row the same way, so a phone can prove it.
  Play builds omit the SHA. That APK also uses Google's sample rewarded unit.

Visibility gates:

- Always show on hub, including a new save (WATCH must be findable).
- `adFree`: hide WATCH; keep Spend + daily ticket claim. Hide FAB when
  nothing to claim and no tickets/buff.

## Economy numbers (v1)

| Knob | Value |
|------|-------|
| Tickets per finished ad | **1** |
| Daily Well (F2P) | **1** free ticket + **2** ad steps per local day (`scrollWellBonusClaims` 0→3) |
| Extra WATCH after Well | **8** per local day (same +1 ticket ad). Wipe tickets do not count |
| Soft earn cap | Extra WATCH stops at 8/day |
| Ticket persist | Survives Ascend / REBORN (with other meta) |
| Max stack per buff | **24h** remaining (same as `AdBoost.maxStackMs`) |

Migration from current saves:

- Convert remaining `adBoostUntilMs` into the new **bundled** buff timers
  (gold ×2 + ATK +25% both set to the same `untilMs`), tickets start at **0**.
- Old field can stay as legacy or be cleared after migrate once.

## Buff catalog

Effects stay **same for tickets and SHOP**. Do **not** ship +100% ATK or a paid-only combat class.

| Id | Label | Effect | Duration | Cost | Notes |
|----|-------|--------|----------|------|-------|
| `atk` | Scroll of Damage | **+40% ATK** | **2 hours** | **1** ticket | Combat push |
| `gold` | Scroll of Gold | **×2 gold** (kills, chests, hub AFK) | **4 hours** | **1** ticket | Same ×2 magnitude. Other splits stay 2h |
| `xp` | Scroll of XP | **+50% party XP** | **2 hours** | **1** ticket | Combat XP (live + AFK catch-up) |
| `move` | Scroll of Speed | **+30% walk speed** | **2 hours** | **1** ticket | Dungeon travel |
| `loot` | Scroll of Loot | **+40% item find** | **2 hours** | **1** ticket | Additive with pet / STAR loot |
| `speed` | Scroll of Haste | **+25% dungeon speed** | **2 hours** | **1** ticket | Live SpatialCombat dt; KEY/GR timers scale so ladders stay fair |
| `bundle` | Scroll of Battle | **+40% ATK** and **×2 gold** | **4 hours** | **2** tickets | Best ATK+gold ticket value |
| `offline` | Scroll of Rest | Next Welcome Back gold **×3** (one shot) | Until claimed or **24h** | **1** ticket | Idle punch |

### Stack / interact rules

- **Same buff again:** extend remaining time from current end (or from now if
  expired), cap 24h. Effects do **not** stack in magnitude (still +40%, not +80%).
- **`atk` + `gold` both active:** both apply (same as today’s bundle split).
- **`bundle` while split buffs active:** extends **both** timers by 4h (capped).
- **`offline`:** one pending flag; watching another Away Bonus while pending
  refreshes expiry only — does not double-stack the multiplier.
- Bundle and split are the **same** ATK%/gold mult — no extra power from owning
  both labels.

### Why not +100% / 30 min

Brick Inc–style +100% ATK still skews wipe advice and KEY. Shipped bump
**2026-09-15:** +40% ATK / 2h splits / 4h Full Boost / Away ×3 so tickets
feel worth spending. Gold stays **×2**. SHOP sells the same numbers.

## Persist fields (future `metaDepth`)

| Field | Meaning |
|-------|---------|
| `adTickets` | int ≥ 0 |
| `adAtkUntilMs` | Sharp Edge end |
| `adGoldUntilMs` | Gold Rush end |
| `adXpUntilMs` | Study Rush end |
| `adMoveUntilMs` | Fleet Foot end |
| `adLootUntilMs` | Lucky Bag end |
| `adSpeedUntilMs` | Time Warp end |
| `adOfflineMulPending` | bool — Away Bonus ready |
| `adOfflineMulExpiresMs` | expiry if unclaimed |
| `adFree` | unchanged — hide WATCH |
| *(legacy)* `adBoostUntilMs` | migrate → both untilMs, then ignore |

Combat / gold readers use the new until fields (ATK% if `adAtkUntilMs` active;
gold ×2 if `adGoldUntilMs` active). Away Bonus applies only on the next
eligible offline claim path.

## SHOP bridge (real money)

Keep cheap ladder; retarget grants to **tickets** and/or **same buffs**:

| SKU (keep ids) | New grant |
|----------------|-----------|
| `starter_boost_6h` | +**2** tickets **or** +6h Full Boost (prefer **+6h bundle** once for clarity) |
| `boost_12h` | +12h Full Boost (both timers) |
| `day_boost_24h` | +24h Full Boost |
| `ad_free` | Permanent hide WATCH + **+2 tickets** once (welcome) + Brick Inc rule: optional **CLAIM TICKET** without video once every **local day** while ad-free (same +1 as WATCH) |
| `supporter_qol` | +4 bag slots + 12h Full Boost (unchanged spirit) |

**Locked rule:** no SHOP SKU grants a stronger combat mult than ticket shop rows.

Update [SHOP_MONETIZATION.md](SHOP_MONETIZATION.md) when coding starts so tables
match this doc.

## Copy (sheet, English)

- Earn blurb: *Watch a short ad for 1 Ad Ticket. Spend tickets on timed boosts.
  Optional — fights never pause for an ad.*
- Cap blurb: *This boost is stacked to 24h — wait for time to burn, then buy
  again.*
- Empty tickets: *WATCH an ad to earn a ticket.*

## WISP gift (separate from SCROLLS)

Optional **WISP** drifts in a dungeon after the first ENTER (not on the hub).
Tap it where it appears. A small prompt offers a short ad for a **bigger gold
pile** (no time boost). Amounts use the **best cleared zone** at the depth
the save has earned (early floors for a new party, deeper after clears and
Ascension; about **10** WATCH floors at the start and **60** at a full clear
on AL20) and about **4% of wallet** as a soft floor for WATCH. Not the farm
floor under your feet, and not an endless Gauntlet floor.
**NO THANKS** keeps the small pile. The lantern leaves when its few seconds
are up. Ad-free: big pile on tap. Max **6** taps per UTC day in release.
Logic: `lib/core/wisp_gift.dart`.

## Out of scope (v1)

This list is the ad-powerups cut, not a repo-wide ban. Owner 2026-09-26 lifted the gacha / whale stop.

- Second floating ad icon besides WISP (SCROLLS FAB unchanged)
- Daily ad impression hard cap
- Extra currencies / gacha / random buff chests
- Progressive “watch more → stronger forever” (Legend of Slime style)
- Changing God Hand / essence / KEY with ads

## Implementation map (when coding is approved)

1. `save-migrate`: new meta fields + migrate `adBoostUntilMs`.
2. Replace / extend `AdBoost` helpers for per-buff timers + ticket math.
3. `GameLogic` spend/earn APIs; wire `GameDirector` WATCH → +ticket; USE → spend.
4. Rebuild [lib/ui/hub/hub_powerups.dart](../lib/ui/hub/hub_powerups.dart) FAB + sheet.
5. Combat/gold/offline readers; What’s New one-liner; tests for migrate / spend /
   cap / Ascend keep / `adFree` daily claim.
6. Sync SHOP catalog strings + billing grants.

## Acceptance (owner AL20 phone)

1. Hub shows a camera overlay on the World Path; hunt card / ENTER still read first.
2. WATCH → +1 ticket; USE Sharp Edge → +40% ATK for ~2h visible in combat feel.
3. USE Full Boost → both gold ×2 and +40% for ~4h (best ticket deal).
4. SCROLLS never start an ad mid-fight. The WISP lantern is dungeon-only;
   its optional ad runs where it was tapped, and only when the player taps it.
5. Ascend keeps tickets and remaining buff time.
6. SHOP copy still says same power as tickets / ads.
