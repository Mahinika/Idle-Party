/// Real-money SHOP catalog (UI + Play Billing product ids).
///
/// Keep in sync with [docs/SHOP_MONETIZATION.md]. Grant path: [ShopBilling].
library;

import 'ad_boost.dart';
import 'game_state.dart';
import 'month_pass.dart';
import 'remote_tune.dart';
import 'starter_pack.dart';

enum ShopOfferKind {
  /// Timed Full Boost (same ×2 gold / +ATK as POWERUPS ticket spend).
  boostHours,

  /// Permanent: skip rewarded POWERUPS ads (may include welcome tickets / boost).
  adFree,

  /// Small QoL + thank-you (+ optional boost); no extra combat power.
  supporterQol,

  /// Forever SCROLLS — same % as tickets, not a stronger combat class.
  permScroll,

  /// Repeatable Cinder pack. Same relics a player can earn.
  cinders,

  /// Paid month-pass premium track (bonus on season claim).
  seasonPass,

  /// One-time longer away: 16h cave catch-up and a 24h hub gold chest.
  longAway,

  /// VIP perks. Catalog only until a Play product exists.
  vipPass,

  /// R2-047: one-time pack, 48h after the first boss. Catalog only until a
  /// Play product exists and Remote Config lists it.
  starterPack,

  /// R2-124: 30 days of daily tickets plus vault essence. Repeatable
  /// (each buy adds 30 days). Catalog only until a Play product exists.
  monthPass,
}

class ShopCatalogItem {
  const ShopCatalogItem({
    required this.id,
    required this.name,
    required this.description,
    required this.kind,
    this.boostHours = 0,
    this.oneTime = false,
    this.bagSlots = 0,
    this.permMask = 0,
    this.cinderGrant = 0,
    this.shelfBullets = const [],
  });

  /// Play Console product id — must match Console exactly.
  final String id;
  final String name;
  final String description;
  final ShopOfferKind kind;

  /// Hours of Full Boost granted (both ATK + gold timers).
  final int boostHours;

  /// One-time purchase (non-consumable in Play Billing).
  final bool oneTime;

  /// Extra bag slots when [kind] is [ShopOfferKind.supporterQol].
  final int bagSlots;

  /// Bits on [MetaDepthState.shopPermScrolls] granted by this SKU.
  final int permMask;

  /// Cinders granted when [kind] is [ShopOfferKind.cinders].
  final int cinderGrant;

  /// Short SHOP row bullets; full copy stays in [description].
  final List<String> shelfBullets;

  /// Repeatable boost packs — `buyConsumable`. Everything else is non-consumable.
  bool get isConsumable =>
      (kind == ShopOfferKind.boostHours && !oneTime) ||
      kind == ShopOfferKind.cinders ||
      kind == ShopOfferKind.monthPass;
}

/// Today's offers are a cheap convenience ladder. Larger packs are a
/// better $/hour than smaller ones. A stronger paid offer is allowed
/// when the owner names it (see docs/SHOP_MONETIZATION.md).
abstract final class ShopCatalog {
  /// Play Console product ids this build sells on the SHOP shelf (Unavailable
  /// until Billing returns a price). Hour packs stay restore-only. Forever
  /// scrolls join [shelf] only after Play returns that product id.
  static const Set<String> playChargeableIds = {
    'ad_free',
    'long_away',
    'supporter_qol',
    'cinder_pouch',
    'season_pass_premium',
  };

  /// Always listed on SHOP once unlocked. Play may still owe a price line.
  static const Set<String> shelfAlwaysIds = {
    'ad_free',
    'long_away',
    'supporter_qol',
  };

  static const List<ShopCatalogItem> offered = [
    ShopCatalogItem(
      id: 'perm_scroll_atk',
      name: 'Forever Scroll of Damage',
      description:
          'Always on: +${AdBoost.attackPercent}% ATK. Same as the SCROLLS ticket, forever.',
      kind: ShopOfferKind.permScroll,
      oneTime: true,
      permMask: AdBoost.permAtk,
    ),
    ShopCatalogItem(
      id: 'perm_scroll_gold',
      name: 'Forever Scroll of Gold',
      description:
          'Always on: ×${AdBoost.goldMul} gold. Same as the SCROLLS ticket, forever.',
      kind: ShopOfferKind.permScroll,
      oneTime: true,
      permMask: AdBoost.permGold,
    ),
    ShopCatalogItem(
      id: 'perm_scroll_xp',
      name: 'Forever Scroll of XP',
      description:
          'Always on: +${AdBoost.xpPercent}% party XP. Same as the SCROLLS ticket, forever.',
      kind: ShopOfferKind.permScroll,
      oneTime: true,
      permMask: AdBoost.permXp,
    ),
    ShopCatalogItem(
      id: 'perm_scroll_move',
      name: 'Forever Scroll of Speed',
      description:
          'Always on: +${AdBoost.movePercent}% walk. Same as the SCROLLS ticket, forever.',
      kind: ShopOfferKind.permScroll,
      oneTime: true,
      permMask: AdBoost.permMove,
    ),
    ShopCatalogItem(
      id: 'perm_scroll_loot',
      name: 'Forever Scroll of Loot',
      description:
          'Always on: +${AdBoost.lootFindPercent}% item find. Same as the SCROLLS ticket, forever.',
      kind: ShopOfferKind.permScroll,
      oneTime: true,
      permMask: AdBoost.permLoot,
    ),
    ShopCatalogItem(
      id: 'perm_scroll_haste',
      name: 'Forever Scroll of Haste',
      description:
          'Always on: +${AdBoost.speedPercent}% dungeon speed. Same as the SCROLLS ticket, forever.',
      kind: ShopOfferKind.permScroll,
      oneTime: true,
      permMask: AdBoost.permSpeed,
    ),
    ShopCatalogItem(
      id: 'perm_scroll_rest',
      name: 'Forever Scroll of Rest',
      description:
          'Always on: every Welcome Back uses gold ×${AdBoost.awayGoldMul}. Not a one-shot ticket.',
      kind: ShopOfferKind.permScroll,
      oneTime: true,
      permMask: AdBoost.permRest,
    ),
    ShopCatalogItem(
      id: 'perm_scrolls_all',
      name: 'Forever Scrolls bundle',
      description:
          'All seven forever scrolls (Damage, Gold, XP, Speed, Loot, Haste, Rest). '
          'Same ticket power, cheaper than buying each.',
      kind: ShopOfferKind.permScroll,
      oneTime: true,
      permMask: AdBoost.permAll,
    ),
    ShopCatalogItem(
      id: 'ad_free',
      name: 'Ad-free',
      description:
          'Skips rewarded ads. Each claim pays the same reward a watch would: '
          'an Ad Ticket, lantern gold, Welcome Back ×3, a CAMP level, '
          'or a quest reroll. Permanent.',
      shelfBullets: [
        'No rewarded ads',
        'Same reward as watching',
        'Permanent on this save',
      ],
      kind: ShopOfferKind.adFree,
      boostHours: 0,
      oneTime: true,
    ),
    ShopCatalogItem(
      id: 'vip_pass',
      name: 'VIP pass',
      description:
          'Five Ad Tickets a day, lantern gold on tap, Welcome Back ×3, '
          'five free CAMP levels a day, and free quest rerolls. '
          'Shown only after a Play product exists.',
      shelfBullets: [
        '5 tickets a day',
        'Lantern gold and Welcome Back ×3',
        'Free CAMP levels and quest rerolls',
      ],
      kind: ShopOfferKind.vipPass,
      oneTime: true,
    ),
    ShopCatalogItem(
      id: StarterPack.productId,
      name: 'Starter pack',
      description:
          '${StarterPack.battleHours} hours Scroll of Battle, '
          '${StarterPack.adTickets} Ad Tickets and ${StarterPack.gold} gold. '
          'One purchase, offered for 48 hours after your first boss.',
      shelfBullets: [
        '${StarterPack.battleHours}h Scroll of Battle',
        '${StarterPack.adTickets} Ad Tickets',
        '${StarterPack.gold} gold',
      ],
      kind: ShopOfferKind.starterPack,
      boostHours: StarterPack.battleHours,
      oneTime: true,
    ),
    ShopCatalogItem(
      id: MonthPass.productId,
      name: '30-day pass',
      description:
          'For ${MonthPass.days} days: claim ${AdBoost.adFreeDailyTickets} '
          'free Ad Tickets each day in SCROLLS and get '
          '+${MonthPass.vaultEssence} essence on every Daily Vault claim. '
          'No gold boost and no gear. Not Ad-free. Buying again adds 30 days. '
          'Not a subscription.',
      shelfBullets: [
        '${AdBoost.adFreeDailyTickets} tickets a day',
        '+${MonthPass.vaultEssence} essence per vault',
        '30 days, no auto-renew',
      ],
      kind: ShopOfferKind.monthPass,
    ),
    ShopCatalogItem(
      id: 'long_away',
      name: 'Long Away',
      description:
          'Offline only: 16h story-cave catch-up (free 8h) and welcome-back hub '
          'gold for 24h (free 12h). Gauntlet and rifts stay short. No combat buffs. '
          'Season pass premium includes the same offline plus fight perks. One purchase.',
      shelfBullets: [
        '16h cave catch-up',
        '24h hub gold chest',
        'Offline only · once',
      ],
      kind: ShopOfferKind.longAway,
      oneTime: true,
    ),
    ShopCatalogItem(
      id: 'cinder_pouch',
      name: 'Cinder pouch',
      description:
          '8 Cinders. First buy on Play pays ×2 (16 total). Salvage or Ember trade in-game.',
      kind: ShopOfferKind.cinders,
      cinderGrant: 8,
    ),
    ShopCatalogItem(
      id: 'season_pass_premium',
      name: 'Season pass premium',
      description:
          'One-time unlock. Permanent +100% damage and +100% party XP, Fight speed '
          '3×, and the same offline as Long Away (16h cave, 24h hub chest). Every '
          'month-pass claim still pays +50% essence and +5 Cinders. Not a subscription. '
          'Separate from the 30-day pass.',
      shelfBullets: [
        '+100% damage · +100% XP',
        'Fight speed 3× · 16h cave offline',
        'Month claim +50% essence · +5 Cinders',
      ],
      kind: ShopOfferKind.seasonPass,
      oneTime: true,
    ),
    ShopCatalogItem(
      id: 'supporter_qol',
      name: 'Supporter pack',
      description:
          '+4 bag slots, +12 hours Scroll of Battle, and a thank-you. '
          'No extra combat power beyond the same boost tickets give.',
      kind: ShopOfferKind.supporterQol,
      bagSlots: 4,
      boostHours: 12,
      oneTime: true,
    ),
  ];

  static final Map<String, ShopCatalogItem> byId = {
    for (final item in offered) item.id: item,
  };

  static Set<String> get productIds => byId.keys.toSet();

  static List<ShopCatalogItem> get foreverBundle => offered
      .where(
        (e) =>
            e.kind == ShopOfferKind.permScroll && e.permMask == AdBoost.permAll,
      )
      .toList();

  static List<ShopCatalogItem> get foreverSingles => offered
      .where(
        (e) =>
            e.kind == ShopOfferKind.permScroll && e.permMask != AdBoost.permAll,
      )
      .toList();

  /// Removed hour-pack product ids. A Play restore of one of these is ignored.
  static const Set<String> retiredProductIds = {
    'starter_boost_6h',
    'boost_12h',
    'day_boost_24h',
  };

  /// Timed hour packs — none are offered. Old saves keep shopStarterClaimed.
  static List<ShopCatalogItem> get timePacks =>
      offered.where((e) => e.kind == ShopOfferKind.boostHours).toList();

  /// Always on the SHOP shelf. Play can charge these.
  static List<ShopCatalogItem> get extraPacks =>
      offered.where((e) => playChargeableIds.contains(e.id)).toList();

  /// Rows the player can see.
  ///
  /// [playListed] is the set Play returned. Null means Play has not answered
  /// yet (sideload, or the catalog is still loading): the three chargeable
  /// packs stay up, and anything Play has not activated stays hidden.
  /// Hour packs are never shown.
  ///
  /// [state] is needed for the starter pack window; without it the starter
  /// pack stays hidden.
  static List<ShopCatalogItem> shelf({
    Set<String>? playListed,
    GameState? state,
    DateTime? now,
  }) {
    final listed = playListed ?? const <String>{};
    return [
      for (final item in offered)
        if (_onShelf(item, listed, state, now)) item,
    ];
  }

  static bool _onShelf(
    ShopCatalogItem item,
    Set<String> listed,
    GameState? state,
    DateTime? now,
  ) {
    if (item.kind == ShopOfferKind.boostHours) return false;
    if (item.kind == ShopOfferKind.starterPack) {
      if (state == null || !listed.contains(item.id)) return false;
      return StarterPack.offerable(state, now: now);
    }
    if (item.kind == ShopOfferKind.monthPass) {
      return MonthPass.listed && listed.contains(item.id);
    }
    if (item.kind == ShopOfferKind.vipPass) {
      return RemoteTune.vipPassListed && listed.contains(item.id);
    }
    if (shelfAlwaysIds.contains(item.id)) return true;
    if (item.id == 'cinder_pouch' || item.id == 'season_pass_premium') {
      return listed.contains(item.id);
    }
    if (item.kind == ShopOfferKind.permScroll) {
      return listed.contains(item.id);
    }
    return false;
  }

  /// Hour packs never open a buy sheet. An unactivated scroll or pouch
  /// opens one only after Play has returned that product.
  static bool mayBuy(String id, {required bool playLists}) {
    if (playChargeableIds.contains(id)) return true;
    final item = byId[id];
    if (item == null || item.kind == ShopOfferKind.boostHours) return false;
    if (item.kind == ShopOfferKind.vipPass) {
      return RemoteTune.vipPassListed && playLists;
    }
    if (item.kind == ShopOfferKind.starterPack) {
      return RemoteTune.starterPackListed && playLists;
    }
    if (item.kind == ShopOfferKind.monthPass) {
      return MonthPass.listed && playLists;
    }
    if (item.kind == ShopOfferKind.permScroll ||
        item.kind == ShopOfferKind.cinders ||
        item.kind == ShopOfferKind.seasonPass) {
      return playLists;
    }
    return false;
  }
}
