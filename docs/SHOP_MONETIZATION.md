# SHOP monetization (real-money store)

**Status:** Catalog + UI + Play Billing client shipped (`in_app_purchase`).
Grant math: `lib/core/shop_billing.dart` (`ShopBilling.applyPurchase`) +
`metaDepth.adFree` / `shopStarterClaimed` / `shopBagBonusSlots`.
**Play (API read 2026-11-29):** eight one-time products are **ACTIVE** in
**174** regions: the five from 2026-09-10, `long_away` (2026-10-05), and
`cinder_pouch` + `season_pass_premium` (created and activated through the Play
Developer API on 2026-11-29 with the owner's OK). No `perm_scroll_*` product
exists in Play. Smoke on a **Play-installed** build (license testers OK).
Draft products do not appear in `queryProductDetails`.

**POWERUPS path:** Ad Tickets → buff shop — see [AD_POWERUPS_DESIGN.md](AD_POWERUPS_DESIGN.md).

## Why other games charge high prices

Studios that chase top-grossing charts often run a **whale ladder**:

- Top ~1–5% of spenders pay most of IAP revenue.
- Packs climb `$0.99 → $4.99 → … → $99.99`; the **largest** pack has the best
  currency-per-dollar (“gift ratio”) so high spenders buy big once.
- **Progress anxiety** (after wipes) and **gacha / loot boxes** push repeat top-ups.
- A visible `$99` **anchor** makes a `$9.99` mid pack feel “reasonable.”
- Heavy **user-acquisition** spend needs fast payback from whoever will pay.

Idle Party’s current catalog is cheap convenience. Owner **2026-09-26**
removed the ban on a whale ladder, gacha, and BiS-for-cash.

## Idle Party principles

1. **Current Full Boost** matches POWERUPS ticket buffs (`×2` gold + `+40%` ATK)
   unless the owner names a stronger paid offer.
2. **Paid power is allowed** when the owner names it, including packs above
   `$4.99`, gacha, and gear that free play cannot earn.
3. **Clear IA:** GOLD = gold buys · ESSENCE = essence buys · SHOP = real money ·
   hub SCROLLS = optional ads → Ad Tickets → same scrolls.
4. **Wipe REVIVE ad:** optional rewarded revive once per cave run (50% HP, same
   floor, streak unchanged). Not in Ranked GR, Farm Rift, or Daily Echo.

**Dev take-home:** Play Billing ~**15%** under $1M/yr (EEA/US/UK: 10% service +
5% billing). A `$0.99` sale ≈ `$0.84` net — still far above one rewarded ad.

## Catalog and live Play prices

US and SE prices are the Play API read of **2026-11-29** (174 regions each).
Play shows the player a localized price; the game never hard-codes one.

| SKU id | App kind | Play state | US | SE | Offer | Notes |
|--------|----------|-----------|----|----|-------|-------|
| `ad_free` | Non-consumable | ACTIVE | $2.99 | 36 SEK | Skips rewarded ads; each claim pays what a watch pays | On the shelf |
| `long_away` | Non-consumable | ACTIVE | $4.99 | 59 SEK | Offline only: story-cave catch-up 16h (free 8h) and hub chest 24h (free 12h) | On the shelf. No combat buffs — season pass premium includes the same offline plus fight perks. Gauntlet and rifts keep their short AFK caps |
| `supporter_qol` | Non-consumable | ACTIVE | $4.99 | 59 SEK | +4 bag slots + 12h Scroll of Battle + thank-you | On the shelf. **No extra combat class** |
| `cinder_pouch` | Consumable | ACTIVE | $1.99 | 25 SEK | 8 Cinders | First Play buy pays **×2** (16 total). Repeat buys grant 8. Shown once Play returns it |
| `season_pass_premium` | Non-consumable | ACTIVE | $4.99 | 59 SEK | Permanent +100% damage, +100% party XP, Fight speed 3×, Long Away–parity offline (16h cave / 24h hub); month-pass claim still +50% essence and +5 Cinders | One-time unlock, not a subscription. Same Play id — no new SKU. Stacks with SCROLLS timers on % only; offline caps OR with Long Away (not 32h). New regions default to USD $4.99. Shown once Play returns it |
| `starter_boost_6h` | Non-consumable | ACTIVE | $0.99 | 12 SEK | +6h Full Boost | Legacy, restore only, never on the shelf |
| `boost_12h` | Consumable | ACTIVE | $1.49 | 18 SEK | +12h Full Boost | Legacy, restore only. Play still lists $1.49 (see the 2026-09-12 note below) |
| `day_boost_24h` | Consumable | ACTIVE | $2.99 | 36 SEK | +24h Full Boost | Legacy, restore only |
| `perm_scroll_atk` (and gold/xp/move/loot/haste/rest) | Non-consumable | not in Play | — | — | Forever that SCROLLS effect | Coupon `FOREVERSCROLLS` only; on the shelf only if Play ever lists the id |
| `perm_scrolls_all` | Non-consumable | not in Play | — | — | All seven forever scrolls | Same as above |
| `vip_pass` | Non-consumable | not in Play | — | — | 5 tickets a day, lantern gold, Welcome Back ×3, free CAMP levels and rerolls | Hidden behind Remote Config `vip_pass_listed` (off, not in the template) and a Play product |
| `starter_pack` | Non-consumable | not in Play | — | — | 6h Scroll of Battle + 2 Ad Tickets + 500 gold (R2-047) | Shown for 48h after the first boss and leads the hub offer then. Needs Remote Config `starter_pack_listed` true **and** the Play product. Price is Robert's pick |
| `month_pass` | Consumable | not in Play | — | — | 30 days: claim 5 Ad Tickets a day in SCROLLS, +10 essence per Daily Vault (R2-124) | Not Ad-free, no gold multiplier. Each buy adds 30 days. Needs `month_pass_listed` true **and** the Play product. Price is Robert's pick |

Boost duration still caps at **24h** remaining (`AdBoost.maxStackMs`), same as tickets.

**In-game (not SHOP tabs):** GEAR → BAG expands with gold or Cinders; ESSENCE → PETS uses essence hatch, Cinder eggs, errands, and Bigger Shipment. Hub **★ on SHOP** for 24h after first boss (`ShopHubOffer`) highlights **Ad-free**, then **Delver's Kit** (`supporter_qol`) once Ad-free is owned or Play does not list it. The restore-only Prospector's Bundle (`starter_boost_6h`) is no longer featured.

**New SKUs need a Play create + Activate** before live prices show. This build always shows `ad_free`, `long_away`, and `supporter_qol` (a row says **Unavailable** until Play returns a price). `cinder_pouch` and `season_pass_premium` join the shelf once Play returns them; both are ACTIVE since 2026-11-29. Hour packs stay restore-only and off the shelf. The eight `perm_scroll_*` ids stay in the catalog for coupons (`FOREVERSCROLLS`) and appear only when Play lists that id. Sideload does not grant a pack; Play has to acknowledge the purchase. Restore applies non-consumables once. A finished consumable is not granted again. An unconsumed one is granted once per purchase id, then consumed.

### `cinder_pouch` + `season_pass_premium` (done 2026-11-29)

- Created with `monetization.onetimeproducts` (regions version `2026/01`), purchase options `cinder-pouch` and `season-pass-premium`, then activated. Owner set the pricing rule (*"Skapa och bestäm ett vettigt pris själv"*) and approved US $4.99 for the season pass.
- `cinder_pouch`: 25 SEK / US $1.99, consumable. `season_pass_premium`: 59 SEK / US $4.99, non-consumable; the default for new regions is USD $4.99.
- Still open: a Play-installed smoke on a license tester (prices replace Unavailable, one buy and one restore). That is a step in [RELEASE_1.15.0_CHECKLIST.md](RELEASE_1.15.0_CHECKLIST.md).

## Relation to existing systems

| Surface | Currency | Role |
|---------|----------|------|
| Hub SCROLLS | Ad Ticket (from ad / playtest / ad-free daily) | Free path to the same buffs |
| Bottom SHOP | Real money | Ad-free / Long Away / Supporter, plus Cinder pouch and Season pass premium once Play returns them. Forever SCROLLS only if Play ever lists them |
| GOLD | Gold | Forge tracks + market |
| ESSENCE → BLESSING | Essence | AL-gated lasting prestige buys |

## Play Console checklist (owner)

0. Merchant / betalningsprofil — keep payout/tax healthy so Activate stays allowed.
1. ~~Create each SKU id~~ — done 2026-09-10 (purchase type **Köp**).
2. ~~Activate~~ — done 2026-09-10 (all five show **1** active purchase option).
3. Add license testers (Settings → License testing) for the Google account
   on the phone — especially the developer account used for testing.
4. Smoke on a **Play-installed** build — sideload / `flutter run` debug often
   cannot finish a real purchase even when the sheet opens.
5. After activating SKUs, Play catalog can take **hours** to propagate. Clear
   Play Store app cache, fully close Idle Party, reopen SHOP. Ready when prices
   show local currency (e.g. SEK). Until Play returns a price, the row says
   Unavailable.
6. Data safety / Privacy already mention IAP — keep Console form honest.
7. **Price change (2026-09-12):** the plan was to set `boost_12h` to **$1.99**
   (was $1.49) so `day_boost_24h` is cheaper per hour. The Play read of
   **2026-11-29** still shows **$1.49 / 18 SEK**. The pack is restore-only and
   never on the shelf, so nobody can buy it new; changing it is the owner's
   call.

App code path: `ShopStore` → `ShopBilling.applyPurchase` → toast + save.
SHOP UI: **BUY** / **OWNED** + **RESTORE PURCHASES**.

## Persist fields (already on metaDepth)

| Field | Meaning |
|-------|---------|
| `adTickets` | Banked Ad Tickets |
| `adAtkUntilMs` / `adGoldUntilMs` | Sharp Edge / Gold Rush timers |
| `adOfflineMulPending` | Away Bonus ready |
| `adFree` | Hide POWERUPS ads permanently |
| `adFreeDailyClaimUtc` | Last UTC day of ad-free daily ticket |
| `shopStarterClaimed` | One-time starter pack used |
| `shopBagBonusSlots` | Extra bag slots from supporter QoL |
| `shopPermScrolls` | Bitmask of forever SCROLLS from SHOP |
| `shopLongAway` | Long Away owned: 16h cave catch-up, 24h hub chest |

See also: [AD_POWERUPS_DESIGN.md](AD_POWERUPS_DESIGN.md),
[CONTENT_CADENCE.md](CONTENT_CADENCE.md), owner preferences (cheap convenience
store OK; fairness first).
