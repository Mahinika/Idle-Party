# ROI2 design drafts (not in the game)

Nothing here is chargeable, flagged on, or saved. Prices are proposals for Robert.

## R2-047 Starter pack after the first boss

Built (`lib/core/starter_pack.dart`), off until Remote Config `starter_pack_listed` and a Play product `starter_pack`.

Window: 48 hours on the hub, starting when the first boss dies. One purchase. Hidden after the window or after buy.

Contents (proposal):

- 6 hours Scroll of Battle (same ×2 gold and ATK as a ticket, still under the 24h cap)
- 2 Ad Tickets
- 500 gold

Price proposal: the same shelf as a small consumable, about the cost of two rewarded sessions of value. Not a new SKU until Robert picks a Play price. Do not reuse `ad_free`.

## R2-124 Monthly pass, designed with the VIP pass

Built as the 30-day pass (`lib/core/month_pass.dart`, Play consumable `month_pass`), off until Remote Config `month_pass_listed`.

VIP pass (catalog id `vip_pass`, flag `vip_pass_listed`, default off, not chargeable): 5 tickets a day, lantern gold on tap, Welcome Back ×3, 5 CAMP levels a day, free quest rerolls.

Monthly pass proposal, sold beside VIP, not instead of it:

- 30 days
- The VIP daily tickets only (5 a day) for that month
- One extra Daily Vault claim bonus of +10 essence, not a change to the vault formula
- No gold multiplier and no gear
- Does not include Ad-free. Ad-free stays the permanent skip-ads product
- Price: TBD. Do not show it until a Play product exists

Existing Ad-free buyers keep VIP perks (grandfather). A new Ad-free purchase does not include this pass.

## R2-125 After AL20

Ascend stops at AL20. Reborn already wipes the bag and keeps heroes and Apex.

Proposal: each Reborn grants 1 Paragon point. Spend is a small tree next to Blessing, cap 20 points. Each point is +1% gold find or +1% essence, player's choice, one point per Reborn. No new combat rating. Kept on later Reborns. Built 2026-12-08 (`lib/core/paragon.dart`): essence % scales the Reborn reward, job essence and timed KEY bonus; old saves get one point per Reborn already done (`lifetimeAscends` − 20).

## R2-101 Local prices (proposal only)

Play base price stays whatever is live. These are local list prices to type into Play Console later, not a code change and not a discount on an existing SKU.

| Market | Ad-free (same SKU) | Long Away | Supporter |
|--------|--------------------|-----------|-----------|
| Brazil (BRL) | 19.90 | 14.90 | 29.90 |
| India (INR) | 149 | 99 | 249 |
| Indonesia (IDR) | 29000 | 19000 | 49000 |
| Poland (PLN) | 19.99 | 14.99 | 29.99 |

Robert sets the real Play prices. Do not publish from this file.

## R2-084 New mission types (built 2026-12-09)

Built on Robert's go-ahead (2026-12-08). Four new `MissionType` values (`openChests`, `useFlasks`, `flawlessFloors`, `wearUpgrades`) in `lib/core/mission_board.dart`; no new save field. Once a save has cleared floor 6 (or Ascended, or opened endgame) the Daily is the kill job 40% of the time and one of these 60%. The no-flask challenge never rolls the flask job. A Daily reroll avoids the current type. "Without a wipe" is read as "every hero still standing at the floor clear" on a PUSH floor; FARM loops and chest rooms do not count (A56 test 2026-12-09: farming F128 filled 5/5 in about 40 s). The chest job only rolls once a zone push passes a chest floor before the boss (AL2+, or endgame). Gold and essence grow with depth like the kill Daily (+10 gold and +1 essence per depth point); the chest target grows to 4 and the clean-floor target to 5. These sit beside the live board (defeat, bosses, gold, floors, elites, and the endgame types). Rewards use the same shape as a depth-0 normal job today: gold about 28–45, essence about 3–4, then the existing tier multipliers if Robert turns them on later.

| Type | Target at a fresh board | Gold | Essence |
|------|-------------------------|------|---------|
| Open chests | 2 chests | 32 | 3 |
| Drink a flask in a fight | 3 flasks | 24 | 3 |
| Clear a floor without a wipe | 1 floor | 36 | 4 |
| Wear a budget upgrade | 2 pieces | 28 | 3 |

Daily slot only. They do not replace the week or bounty jobs. Robert approves the list before any of it is built.
