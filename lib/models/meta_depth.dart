import 'roi2_persist.dart';

/// KEY / Ranked GR / Farm Rift save bound. Keep in sync with Keystone.maxLevel / GreaterRift.maxTier / Rift.maxTier.
const int kEndlessLadderBound = 999;

/// Prestige shop offerings (AL-gated essence sinks).
class PrestigeShopItem {
  const PrestigeShopItem({
    required this.id,
    required this.name,
    required this.description,
    required this.cost,
    required this.minAl,
    this.listedInShop = true,
  });

  final String id;
  final String name;
  final String description;
  final int cost;
  final int minAl;

  /// False = keep save math / old purchases, hide from ESSENCE → PRESTIGE.
  final bool listedInShop;
}

abstract final class PrestigeShopCatalog {
  static const List<PrestigeShopItem> all = <PrestigeShopItem>[
    PrestigeShopItem(
      id: 'stash_slot',
      name: 'Stash Pocket',
      description: '+2 permanent stash slots.',
      cost: 40,
      minAl: 3,
    ),
    PrestigeShopItem(
      id: 'combine_luck',
      name: 'Combinator Charm',
      description: 'Cheaper MERGE gold (−3g per luck, max 5).',
      cost: 55,
      minAl: 3,
    ),
    PrestigeShopItem(
      id: 'torch_keep',
      name: 'Keep Torch',
      description:
          '+8% hub AFK gold per level (hub-only sanctuary idle — not combat).',
      cost: 35,
      minAl: 3,
    ),
    PrestigeShopItem(
      id: 'gh_cdr',
      name: 'God Hand Cadence',
      description: 'Same cooldown as ESSENCE → BLESSING. One CD level (max 8).',
      cost: 45,
      minAl: 5,
      // Legacy: CD bought under ESSENCE → BLESSING now. Keep for old purchases.
      listedInShop: false,
    ),
    PrestigeShopItem(
      id: 'roster_cap',
      name: 'PETS Kennel',
      description: '+2 PETS roster capacity.',
      cost: 50,
      minAl: 5,
    ),
    PrestigeShopItem(
      id: 'loadout_slot',
      name: 'Loadout Folio',
      description: '+1 gear loadout slot (max 5 total).',
      cost: 45,
      minAl: 4,
      // Legacy: LOADOUTS tab removed; keep for old purchase counts in saves.
      listedInShop: false,
    ),
    PrestigeShopItem(
      id: 'flask_discount',
      name: 'Apothecary Writ',
      description: '−5% market flask & bandage gold (max 25%).',
      cost: 40,
      minAl: 4,
    ),
    PrestigeShopItem(
      id: 'filter_span',
      name: 'Junk Magnifier',
      description:
          '+8 auto-sell / auto-scrap iLvl ceiling in Settings (max +40).',
      cost: 45,
      minAl: 6,
    ),
    PrestigeShopItem(
      id: 'offline_ledger',
      name: 'Away Ledger',
      description: '+1 Welcome Back highlight row (max 6).',
      cost: 35,
      minAl: 6,
    ),
    PrestigeShopItem(
      id: 'legacy_spark',
      name: 'Legacy Spark',
      description: '+1 Legacy Point (tiny permanent ATK).',
      cost: 60,
      minAl: 10,
    ),
    PrestigeShopItem(
      id: 'daily_essence',
      name: 'Dawn Tithe',
      description:
          '+5e per level on Daily Vault and Daily Run claims (Lv0 = +0 until bought).',
      cost: 50,
      minAl: 8,
    ),
    PrestigeShopItem(
      id: 'gauntlet_gold',
      name: 'Spire Purse',
      description: '+4% Gauntlet gold per level.',
      cost: 55,
      minAl: 10,
    ),
  ];

  static List<PrestigeShopItem> get offered =>
      all.where((i) => i.listedInShop).toList(growable: false);

  static int ownedCount(MetaDepthState meta, String id) => switch (id) {
    'stash_slot' => meta.stashBonusSlots ~/ 2,
    'combine_luck' => meta.combinatorLuck,
    'torch_keep' => meta.torchKeepLevel,
    'gh_cdr' => meta.godHandCdLevel,
    'roster_cap' => meta.petRosterCapBonus ~/ 2,
    'loadout_slot' => meta.loadoutBonusSlots,
    'flask_discount' => meta.marketDiscountLevel,
    'filter_span' => meta.filterSpanLevel,
    'offline_ledger' => meta.offlineHighlightBonus,
    'legacy_spark' => meta.legacyPoints,
    'daily_essence' => meta.dailyEssenceBonusLevel,
    'gauntlet_gold' => meta.gauntletGoldBonusLevel,
    _ => 0,
  };

  static bool atCap(MetaDepthState meta, String id) => switch (id) {
    'stash_slot' => meta.stashBonusSlots >= 20,
    'combine_luck' => meta.combinatorLuck >= 5,
    'torch_keep' => meta.torchKeepLevel >= 10,
    'gh_cdr' => meta.godHandCdLevel >= 8,
    'roster_cap' => meta.petRosterCapBonus >= 10,
    'loadout_slot' => meta.loadoutBonusSlots >= 2,
    'flask_discount' => meta.marketDiscountLevel >= 5,
    'filter_span' => meta.filterSpanLevel >= 5,
    'offline_ledger' => meta.offlineHighlightBonus >= 3,
    'legacy_spark' => meta.legacyPoints >= 30,
    'daily_essence' => meta.dailyEssenceBonusLevel >= 10,
    'gauntlet_gold' => meta.gauntletGoldBonusLevel >= 10,
    _ => false,
  };

  static PrestigeShopItem? byId(String id) {
    for (final item in all) {
      if (item.id == id) return item;
    }
    return null;
  }
}

/// Will-rank titles from collection score.
abstract final class WillRanks {
  static const thresholds = <(int score, String title)>[
    (0, 'Wandering Will'),
    (25, 'Kindled Will'),
    (60, 'Bound Will'),
    (120, 'Ascendant Will'),
    (200, 'Spireborn Will'),
    (320, 'Eternal Will'),
  ];

  /// Thresholds that grant a one-time essence claim (excludes Wandering).
  static List<int> get claimableThresholds => [
    for (final t in thresholds)
      if (t.$1 > 0) t.$1,
  ];

  /// Essence for crossing a Will threshold (claimed once via metaDepth).
  static int essenceForThreshold(int score) => 6 + (score ~/ 25);

  static String titleForScore(int score) {
    var title = thresholds.first.$2;
    for (final t in thresholds) {
      if (score >= t.$1) title = t.$2;
    }
    return title;
  }
}

/// Infinity Gauntlet floor milestones (one-time essence + achievements).
abstract final class GauntletMilestones {
  static const floors = <int>[25, 50, 100, 150, 200];

  /// TODAY follows Spire through this floor, then Ranked GR. Later floors
  /// are a personal best once the other hunts are quiet.
  static const int campaignFloor = 100;

  static int essenceForFloor(int floor) => switch (floor) {
    25 => 22,
    50 => 45,
    100 => 90,
    150 => 120,
    200 => 150,
    _ => 10,
  };

  static String claimId(int floor) => 'f$floor';
}

/// Ascend titles unlocked at AL milestones.
abstract final class AscendTitles {
  static const Map<int, String> byAl = <int, String>{
    1: 'First Rise',
    5: 'Warden',
    10: 'Spireborn',
    15: 'Deep Will',
    20: 'Mythic Echo',
  };
}

/// Survives Ascend. Bundles most of the meta-depth feature flags/progress.
class MetaDepthState {
  const MetaDepthState({
    this.sanctuaryXpLevel = 0,
    this.sanctuaryGoldPrestige = 0,
    this.sanctuaryPowerPrestige = 0,
    this.sanctuaryVitalityPrestige = 0,
    this.sanctuaryXpPrestige = 0,
    this.sanctuaryDefensePrestige = 0,
    this.stashBonusSlots = 0,
    this.combinatorLuck = 0,
    this.godHandCdLevel = 0,
    this.torchKeepLevel = 0,
    this.legacyPoints = 0,
    this.ascendBlessings = 0,
    this.ascendStreak = 0,
    this.bestAscendStreak = 0,
    this.titles = const <String>[],
    this.activeTitle = '',
    this.relicTiers = const <String, int>{},
    this.embers = 0,
    this.cinders = 0,
    this.cinderWeekKey = '',
    this.cinderExchanges = 0,
    this.prestigePurchases = const <String>[],
    this.weeklyKey = '',
    this.weeklyProgress = 0,
    this.weeklyClaimed = false,
    this.weeklyModifier = '',
    this.weeklyBestTimedKey = 0,
    this.dailyVaultDate = '',
    this.dailyVaultClears = 0,
    this.dailyBestTimedKey = 0,
    this.dailyVaultClaimed = false,
    this.checkInDay = 1,
    this.vaultStreak = 0,
    this.vaultStreakDay = '',
    this.pushPeakDate = '',
    this.pushPeakFloor = 0,
    this.prevPushPeakDate = '',
    this.prevPushPeakFloor = 0,
    this.favoritePetSpecies = '',
    this.petRosterCapBonus = 0,
    this.zoneTrophies = const <String>[],
    this.jobChainCount = 0,
    this.dailyQuestDate = '',
    this.questWeekKey = '',
    this.bountyRung = 0,
    this.lifetimeFloorClears = 0,
    this.lifetimeBossKills = 0,
    this.lifetimeAbilityCasts = 0,
    this.lifetimePetHatches = 0,
    this.lifetimePetMerges = 0,
    this.lifetimeAscends = 0,
    this.highestHardmodeCleared = 0,
    this.gauntletBestFloor = 0,
    this.spireTrophies = const <String>[],
    this.lifetimeGauntletFloors = 0,
    this.codexClaims = const <String>[],
    this.soulboundRefine = 0,
    this.soulboundIsArmor = false,
    this.heirloomAlBonus = 0,
    this.noWipeAscendReady = true,
    this.relicRespecs = 0,
    this.partySlot5Unlocked = false,
    this.unlockedSpecs = const <String>[],
    this.pendingHeroReveals = const <String>[],
    this.claimedWillRanks = const <String>[],
    this.claimedGauntletMilestones = const <String>[],
    this.riftBestTier = 0,
    this.riftPreferredTier = 1,
    this.lifetimeRiftClears = 0,
    this.claimedRiftMilestones = const <String>[],
    this.grBestTier = 0,
    this.grPreferredTier = 1,
    this.lifetimeGrClears = 0,
    this.claimedGrMilestones = const <String>[],
    this.godHandStyle = 0,
    this.dailyEssenceBonusLevel = 0,
    this.gauntletGoldBonusLevel = 0,
    this.loadoutBonusSlots = 0,
    this.marketDiscountLevel = 0,
    this.filterSpanLevel = 0,
    this.offlineHighlightBonus = 0,
    this.seasonKey = '',
    this.claimedSeasonRewards = const <String>[],
    this.claimedWeekGoals = const <String>[],
    this.leaderboardSeasonKey = '',
    this.seasonBestTimedKey = 0,
    this.seasonBestTimedClearMs = 0,
    this.seasonBestGauntletFloor = 0,
    this.seasonBestGrTier = 0,
    this.seasonBestGrClearMs = 0,
    this.cloudSaveUpdatedMs = 0,
    this.playGamesOptIn = false,
    this.cloudBackupSeal = '',
    this.cloudBackupPreviousSeal = '',
    this.dismissedPlayUpdateVersionCode = 0,
    this.hubIdleSubSec = 0,
    this.hubAfkSec = 0,
    this.apexCraftClassId = '',
    this.apexCraftRoleTag = '',
    this.apexCraftSlot = '',
    this.apexTargetMatId = '',
    this.apexTargetProgress = 0,
    this.adBoostUntilMs = 0,
    this.adTickets = 0,
    this.adAtkUntilMs = 0,
    this.adGoldUntilMs = 0,
    this.adXpUntilMs = 0,
    this.adMoveUntilMs = 0,
    this.adLootUntilMs = 0,
    this.adSpeedUntilMs = 0,
    this.adOfflineMulPending = false,
    this.adOfflineMulExpiresMs = 0,
    this.adFreeDailyClaimUtc = '',
    this.scrollWellUtcDay = '',
    this.scrollWellBonusClaims = 0,
    this.questRerollUtcDay = '',
    this.questRerollsToday = 0,
    this.stashGoldBuys = 0,
    this.stashCinderBuys = 0,
    this.petErrandStockUtcDay = '',
    this.petErrandStockRemaining = 3,
    this.petShipmentBonus = 0,
    this.farmIntensity = 1,
    this.farmTryUsesLeft = 2,
    this.shopOfferStartedMs = 0,
    this.cinderPouchDoubled = false,
    this.paidSeasonPass = false,
    this.adFree = false,
    this.roi2 = const Roi2Persist(),
    this.rewardedWatchCount = 0,
    this.adFreeNudgeShown = false,
    this.campAdUtc = '',
    this.campAdClaims = 0,
    this.extraTicketAdsUtc = '',
    this.extraTicketAdsToday = 0,
    this.wispUnlocked = false,
    this.wispGiftUtcDay = '',
    this.wispGiftClaimsToday = 0,
    this.wispNextSpawnMs = 0,
    this.wispPendingWatchGold = 0,
    this.wispPendingKeepGold = 0,
    this.wispBossHold = false,
    this.shopStarterClaimed = false,
    this.shopBagBonusSlots = 0,
    this.shopPermScrolls = 0,
    this.shopLongAway = false,
    this.grantedShopPurchaseIds = const <String>[],
    this.redeemedCoupons = const <String>[],
    this.monthPassKey = '',
    this.monthlyBestTimedKey = 0,
    this.monthlyBestGrTier = 0,
    this.claimedMonthGoals = const <String>[],
    this.challengeBestBossRushKey = 0,
    this.challengeBestNoFlaskKey = 0,
    this.challengeBestTinyKey = 0,
    // Ashen Crown weekly tickets — JSON keys kept as worldBoss* for saves.
    this.worldBossWeekKey = '',
    this.worldBossTickets = 3,
    this.worldBossClearedWeek = false,
    this.constellationNodes = const <String>[],
    this.constellationPointsEarned = 0,
    this.constellationPointsSpent = 0,
    this.constellationStarterGranted = false,
    this.paragonPointsEarned = 0,
    this.paragonGold = 0,
    this.paragonEssence = 0,
    this.apexTrialMonthKey = '',
    this.apexTrialCleared = false,
    this.godHandSmashCount = 0,
    this.claimedGodHandMastery = const <String>[],
    this.rosterExhibition = false,
    this.freshPrestige = false,
    this.funnelInstallMs = 0,
    this.funnelLogged = const <String>[],
    this.notifyOptIn = false,
    this.notifyPrompted = false,
    this.notifyPingMs = const <int>[],
    this.reviewPrompted = false,
    this.reviewAskCount = 0,
    this.reviewSnoozeUntilMs = 0,
    this.sessionCount = 0,
    this.dungeonEnterCount = 0,
    this.awayFightTipSeen = false,
    this.awayPromiseUtc = '',
    this.friendCode = '',
    this.friendClaimsPaid = 0,
    this.friendInviteUsed = '',
    this.friendReferrerChecked = false,
    this.friendReferrerTries = 0,
    this.petErrandPetId = '',
    this.petErrandEndsMs = 0,
    this.petErrandHours = 0,
    this.petErrandGold = 0,
    this.petErrandEssence = 0,
    this.petErrandEmbers = 0,
    this.comebackTier = 0,
    this.reinstallPouchDue = false,
    this.reinstallPouchClaimed = false,
  });

  final int sanctuaryXpLevel;
  final int sanctuaryGoldPrestige;
  final int sanctuaryPowerPrestige;
  final int sanctuaryVitalityPrestige;
  final int sanctuaryXpPrestige;
  final int sanctuaryDefensePrestige;
  final int stashBonusSlots;
  final int combinatorLuck;
  final int godHandCdLevel;
  final int torchKeepLevel;
  final int legacyPoints;

  /// Stacking Ascend Blessing packs (ATK/DEF/VIT/gold). Survives Ascend.
  final int ascendBlessings;
  final int ascendStreak;
  final int bestAscendStreak;
  final List<String> titles;
  final String activeTitle;
  final Map<String, int> relicTiers;

  /// Artifact points. Discover and level relics. Survives Ascend.
  final int embers;

  /// Premium glow. Salvage and a small weekly Ember trade.
  final int cinders;

  /// ISO week of [cinderExchanges].
  final String cinderWeekKey;

  /// Cinder → Ember trades used in [cinderWeekKey].
  final int cinderExchanges;
  final List<String> prestigePurchases;
  final String weeklyKey;
  final int weeklyProgress;
  final bool weeklyClaimed;
  final String weeklyModifier;

  /// Best timed KEY this local-season week (week goal / LOCAL SEASON progress).
  /// Separate from [dailyBestTimedKey] (daily vault).
  final int weeklyBestTimedKey;

  /// UTC date key (`yyyy-mm-dd`) for the daily keystone vault.
  final String dailyVaultDate;

  /// Push clears counted toward today's vault.
  final int dailyVaultClears;

  /// Best timed keystone level today (vault score).
  final int dailyBestTimedKey;

  /// Whether today's vault was claimed.
  final bool dailyVaultClaimed;

  /// Next check-in day (1–7) paid on the next Daily Vault claim after a boss.
  /// Advances only on that claim. A missed UTC day does not reset it.
  /// Day 7 wraps back to 1. Survives Ascend with the rest of meta.
  final int checkInDay;

  /// Days in a row the Daily Vault was claimed (one per UTC day). A skipped
  /// day restarts it at 1. Unlike [checkInDay] this one resets.
  final int vaultStreak;

  /// Day key of the last claim that counted toward [vaultStreak].
  final String vaultStreakDay;

  /// UTC date key for today's best PUSH floor clear (Daily Run scaling).
  final String pushPeakDate;

  /// Highest PUSH floor cleared on [pushPeakDate] (not farm / gauntlet / rift).
  final int pushPeakFloor;

  /// UTC date key for the previous day's PUSH peak (Daily Run uses this).
  final String prevPushPeakDate;

  /// Highest PUSH floor cleared on [prevPushPeakDate].
  final int prevPushPeakFloor;

  final String favoritePetSpecies;
  final int petRosterCapBonus;
  final List<String> zoneTrophies;
  final int jobChainCount;

  /// UTC date key (`yyyy-mm-dd`) for today's Daily quest slot.
  final String dailyQuestDate;

  /// ISO week key for the QUESTS Week slot (`yyyy-Www`). Survives Ascend.
  final String questWeekKey;

  /// Bounty ladder rung (0..5 endgame). Survives Ascend; claim advances.
  final int bountyRung;

  final int lifetimeFloorClears;
  final int lifetimeBossKills;
  final int lifetimeAbilityCasts;
  final int lifetimePetHatches;
  final int lifetimePetMerges;
  final int lifetimeAscends;

  /// Highest keystone level at which a floor was cleared (not dial-only).
  final int highestHardmodeCleared;

  /// Best Infinity Gauntlet floor cleared (meta — survives Ascend).
  final int gauntletBestFloor;

  /// Squeeze×pact cells, `might:tightCorridors`. Kept across Ascend.
  final List<String> spireTrophies;

  /// Lifetime gauntlet floor clears.
  final int lifetimeGauntletFloors;

  /// Highest farm Rift tier cleared (meta — survives Ascend).
  final int riftBestTier;

  /// Preferred farm Rift tier on hub (1…max, not gated by best).
  final int riftPreferredTier;

  /// Lifetime successful farm Rift clears.
  final int lifetimeRiftClears;

  /// Claimed farm Rift milestone ids (`r5`, `r10`, `r20`).
  final List<String> claimedRiftMilestones;

  /// Highest Greater Rift tier cleared (meta — survives Ascend).
  final int grBestTier;

  /// Preferred Greater Rift tier on hub (1…max, not gated by best).
  final int grPreferredTier;

  /// Lifetime successful Greater Rift clears.
  final int lifetimeGrClears;

  /// Claimed Greater Rift milestone ids (`gr5`, `gr10`, `gr20`).
  final List<String> claimedGrMilestones;

  final List<String> codexClaims;
  final int soulboundRefine;
  final bool soulboundIsArmor;
  final int heirloomAlBonus;
  final bool noWipeAscendReady;
  final int relicRespecs;

  /// Fifth active party slot (essence + AL gated).
  final bool partySlot5Unlocked;

  /// Unlocked [HeroSpecId.name] strings (roster eligibility).
  final List<String> unlockedSpecs;

  /// Newly unlocked specs waiting for hub “Meet …” reveal ([HeroSpecId.name]).
  /// Survives Ascend until the player opens PARTY / acknowledges.
  final List<String> pendingHeroReveals;

  /// Will-rank score thresholds already claimed for essence (e.g. `"25"`).
  final List<String> claimedWillRanks;

  /// Gauntlet milestone claim ids (`f25` / `f50` / `f100`).
  final List<String> claimedGauntletMilestones;

  /// God Hand expression: 0 balanced, 1 focus (dmg), 2 wide (radius).
  final int godHandStyle;

  /// Prestige: extra essence on Daily Run claim (+5e per level).
  final int dailyEssenceBonusLevel;

  /// Prestige: extra Gauntlet gold (+4% per level).
  final int gauntletGoldBonusLevel;

  /// Prestige: extra LOADOUTS slots beyond the base 3 (max +2 → 5).
  /// Legacy after LOADOUTS tab removal — still serialized for old purchases.
  final int loadoutBonusSlots;

  /// Prestige: market flask/bandage gold discount (−5% per level, max 5).
  final int marketDiscountLevel;

  /// Prestige: raise Settings auto-sell/scrap iLvl ceiling (+8 per level).
  final int filterSpanLevel;

  /// Prestige: extra Welcome Back highlight rows (+1 per level, max 3).
  final int offlineHighlightBonus;

  /// Local season key (ISO week + month); shown on weekly UI.
  final String seasonKey;

  /// Calendar months (`yyyy-MM`) that already paid the season weekly bonus.
  final List<String> claimedSeasonRewards;

  /// Local week goals already claimed (`yyyy-Www:goalId`).
  final List<String> claimedWeekGoals;

  /// Calendar month (`yyyy-MM`) for Play Games seasonal PBs.
  final String leaderboardSeasonKey;

  /// Best TIMED keystone level this [leaderboardSeasonKey].
  final int seasonBestTimedKey;

  /// Clear time (ms) for [seasonBestTimedKey] (lower is better).
  final int seasonBestTimedClearMs;

  /// Best Infinity Gauntlet floor this [leaderboardSeasonKey].
  final int seasonBestGauntletFloor;

  /// Best Greater Rift tier this [leaderboardSeasonKey].
  final int seasonBestGrTier;

  /// Clear time (ms) for [seasonBestGrTier] (lower is better).
  final int seasonBestGrClearMs;

  /// UTC millis when this save was last written for cloud conflict checks.
  final int cloudSaveUpdatedMs;

  /// Player opted into Play Games (sign-in succeeded at least once).
  final bool playGamesOptIn;

  /// Progress seal of the last snapshot this device uploaded.
  /// Empty until a backup from this save succeeds. Ignored by the progress seal.
  final String cloudBackupSeal;

  /// Progress seal of the snapshot that upload replaced, so a stale read of
  /// that snapshot still counts as this device's lineage. Empty when unknown.
  final String cloudBackupPreviousSeal;

  /// Play versionCode the player tapped LATER on (hub update notice).
  final int dismissedPlayUpdateVersionCode;

  /// Seconds banked toward the next hub gold tick (live 1s AFK).
  final int hubIdleSubSec;

  /// Cumulative hub AFK seconds for essence (same 10min gate as offline).
  final int hubAfkSec;

  /// Active Apex craft goal ([HeroClassId.name] / [SpecRoleTag.name] / slot).
  final String apexCraftClassId;
  final String apexCraftRoleTag;
  final String apexCraftSlot;

  /// Manual target mat override; empty = auto from craft goal shortages.
  final String apexTargetMatId;

  /// Boss-clear progress toward guaranteed target mat (resets on grant).
  final int apexTargetProgress;

  /// Legacy bundled boost end (pre–Ad Ticket). Migrated into [adAtkUntilMs] /
  /// [adGoldUntilMs] on load; kept for old JSON readers. Survives Ascend.
  final int adBoostUntilMs;

  /// Ad Tickets banked from rewarded ads / SHOP. Survives Ascend.
  final int adTickets;

  /// Sharp Edge (+ATK%) end millis. Survives Ascend.
  final int adAtkUntilMs;

  /// Gold Rush (×2 gold) end millis. Survives Ascend.
  final int adGoldUntilMs;

  /// Study Rush (+party XP%) end millis. Survives Ascend.
  final int adXpUntilMs;

  /// Fleet Foot (+walk speed%) end millis. Survives Ascend.
  final int adMoveUntilMs;

  /// Lucky Bag (+item find%) end millis. Survives Ascend.
  final int adLootUntilMs;

  /// Time Warp (+dungeon sim speed%) end millis. Survives Ascend.
  final int adSpeedUntilMs;

  /// Away Bonus: next offline gold claim ×[AdBoost.awayGoldMul]. Survives Ascend.
  final bool adOfflineMulPending;

  /// Away Bonus expiry if unclaimed (0 = no expiry while pending).
  final int adOfflineMulExpiresMs;

  /// Local day key (yyyy-mm-dd) of last ad-free daily ticket claim.
  /// Field name is historical and must not change.
  final String adFreeDailyClaimUtc;

  /// Local day key for [scrollWellBonusClaims] (yyyy-mm-dd).
  /// Field name is historical and must not change.
  final String scrollWellUtcDay;

  /// Daily SCROLLS bonus ladder: 0 = none yet, 3 = free + 2 ads done.
  final int scrollWellBonusClaims;

  /// UTC day for [questRerollsToday] (yyyy-mm-dd).
  final String questRerollUtcDay;

  /// Quest rerolls used today (Daily / Side). Max 2 per UTC day.
  final int questRerollsToday;

  /// Gold-bought bag expansions this Ascend meta (0–2, +5 slots each).
  final int stashGoldBuys;

  /// Cinder-bought bag expansion (0–1, +10 slots).
  final int stashCinderBuys;

  /// UTC day for [petErrandStockRemaining].
  final String petErrandStockUtcDay;

  /// Errand sends left today (refills to 3 + [petShipmentBonus]).
  final int petErrandStockRemaining;

  /// +1 daily errand cap per level (max 2), bought with Cinders.
  final int petShipmentBonus;

  /// FARM loot/pack multiplier on cleared floors (1, 2, or 4).
  final int farmIntensity;

  /// One-room TRY at a locked FARM tier (2 uses per Ascend meta).
  final int farmTryUsesLeft;

  /// UTC ms when the 24h SHOP hub offer window started (0 = not started).
  final int shopOfferStartedMs;

  /// First real-money Cinder pouch buy paid double (×2 grant once).
  final bool cinderPouchDoubled;

  /// Paid season pass — bonus on month-pass claim.
  final bool paidSeasonPass;

  /// Permanent SHOP ad-free purchase. Survives Ascend. Billing grants later.
  final bool adFree;

  /// VIP split, local day clock, and lantern park. Survives Ascend.
  final Roi2Persist roi2;

  /// Old Ad-free bundle (tickets, auto lantern, Welcome ×3, CAMP, rerolls).
  ///
  /// A save that bought Ad-free before the split has [Roi2Persist.vipPass].
  /// An in-memory Ad-free flag that has not been through the split still
  /// counts, so existing tests and unsaved grants keep the old perks. A new
  /// purchase sets [Roi2Persist.vipPerkSplit] and leaves [Roi2Persist.vipPass]
  /// false.
  bool get hasVipPerks => roi2.vipPass || (adFree && !roi2.vipPerkSplit);

  /// Skips the ad and pays the same reward a finished watch would.
  bool get skipsAds => adFree;

  /// Finished rewarded watches (SCROLLS, WISP, Welcome Back, wipe). Survives Ascend.
  final int rewardedWatchCount;

  /// SCROLLS Ad-free line already shown once. Survives Ascend.
  final bool adFreeNudgeShown;

  /// Local day key for free CAMP levels from a rewarded ad.
  /// Field name is historical and must not change.
  final String campAdUtc;

  /// How many free CAMP levels that day already granted.
  final int campAdClaims;

  /// Local day key for extra SCROLLS ticket ads after the daily well.
  /// Field name is historical and must not change.
  final String extraTicketAdsUtc;

  /// Extra ticket ads watched that local day (after the well). Not wipe tickets.
  final int extraTicketAdsToday;

  /// WISP gift unlocked after first dungeon enter. Survives Ascend.
  final bool wispUnlocked;

  /// Local day key for [wispGiftClaimsToday] (yyyy-mm-dd).
  /// Field name is historical and must not change.
  final String wispGiftUtcDay;

  /// WISP taps claimed today (max 6).
  final int wispGiftClaimsToday;

  /// Earliest millis when the next WISP may appear.
  final int wispNextSpawnMs;

  /// Locked WATCH gold waiting for hub ad (0 = none).
  final int wispPendingWatchGold;

  /// KEEP gold already granted when [wispPendingWatchGold] was set (UI copy).
  final int wispPendingKeepGold;

  /// First boss of this install: the cave lantern stays up until it is tapped.
  final bool wispBossHold;

  /// One-time starter_boost_6h claimed. Survives Ascend.
  final bool shopStarterClaimed;

  /// Extra bag slots from SHOP supporter_qol (survives Ascend).
  final int shopBagBonusSlots;

  /// Bitmask of forever SCROLLS from SHOP (same % as tickets, no extra power).
  final int shopPermScrolls;

  /// SHOP Long Away: dungeon catch-up 16h and hub chest 24h. Survives Ascend.
  final bool shopLongAway;

  /// Play order ids / purchase tokens already granted. Survives Ascend.
  /// A repeat of the same id does not pay again. Missing on old saves.
  final List<String> grantedShopPurchaseIds;

  /// Coupon ids already redeemed on this save. Survives Ascend.
  final List<String> redeemedCoupons;

  /// UTC month key for month pass progress (yyyy-mm).
  final String monthPassKey;
  final int monthlyBestTimedKey;
  final int monthlyBestGrTier;
  final List<String> claimedMonthGoals;
  final int challengeBestBossRushKey;
  final int challengeBestNoFlaskKey;
  final int challengeBestTinyKey;
  final String worldBossWeekKey;
  final int worldBossTickets;
  final bool worldBossClearedWeek;
  final List<String> constellationNodes;
  final int constellationPointsEarned;
  final int constellationPointsSpent;
  final bool constellationStarterGranted;

  /// Paragon points from AL20 Reborn (one each, capped at 20).
  final int paragonPointsEarned;

  /// Paragon points spent on +1% gold find each.
  final int paragonGold;

  /// Paragon points spent on +1% essence each.
  final int paragonEssence;
  final String apexTrialMonthKey;
  final bool apexTrialCleared;
  final int godHandSmashCount;
  final List<String> claimedGodHandMastery;
  final bool rosterExhibition;

  /// Set on Ascend / Reborn bag wipe. TODAY farms gear instead of KEY until
  /// real drops raise [EncounterFactory.partyGearPressure]. Default false on
  /// old saves.
  final bool freshPrestige;

  /// UTC epoch ms of first New Game (funnel install). 0 on pre-funnel saves
  /// until an existing-session backfill stamps it without sending events.
  final int funnelInstallMs;

  /// Once-per-install Play funnel events already sent (`first_open`, …).
  final List<String> funnelLogged;

  /// Opt-in local away reminders (SETTINGS). Survives Ascend. Default off.
  final bool notifyOptIn;

  /// True after the in-game ping card or SETTINGS toggle was answered.
  final bool notifyPrompted;

  /// Fire times (epoch ms) of recent pings — cap ~2 per UTC day.
  final List<int> notifyPingMs;

  /// True after the player rated, or the ask budget is used up.
  /// Survives Ascend. Never tied to loot.
  final bool reviewPrompted;

  /// How many times the hub rating card was dismissed. Survives Ascend.
  /// Old saves default to 0.
  final int reviewAskCount;

  /// UTC epoch ms. The hub card stays quiet until this time. 0 means ready.
  /// Survives Ascend. Old saves default to 0.
  final int reviewSnoozeUntilMs;

  /// Cold starts of this save. 1 is the first sitting. Survives Ascend.
  /// Old saves default to 0 and the next launch counts as a later sitting
  /// once the first boss is already down.
  final int sessionCount;

  /// Dungeon enters this install (hub → cave). Quiet-ping waits for the second.
  final int dungeonEnterCount;

  /// True after the one-time "they keep fighting if you close the app" line.
  /// Survives Ascend. Old saves default to false and can still see it.
  final bool awayFightTipSeen;

  /// UTC day (`yyyy-mm-dd`) the tomorrow appointment was armed.
  /// Empty until the first boss. The next day hides the hub line.
  /// Survives Ascend. Old saves default to empty.
  final String awayPromiseUtc;

  /// This save's friend-invite code. Survives Ascend. Empty until shared.
  final String friendCode;

  /// Friend installs already paid out as Ad Tickets on this save.
  final int friendClaimsPaid;

  /// Friend code this save already submitted (one phone, one invite).
  final String friendInviteUsed;

  /// Play install referrer was read and was not a friend link.
  /// A first empty read used to set this and the inviter never got tickets.
  /// Retries continue while this is false, or while [friendReferrerTries] is 0.
  final bool friendReferrerChecked;

  /// How many times this save has read the Play install referrer.
  final int friendReferrerTries;

  /// Pet sent out from PETS. Empty when none is out. Survives Ascend.
  final String petErrandPetId;

  /// Epoch ms when [petErrandPetId] comes home. 0 when none is out.
  final int petErrandEndsMs;

  /// 4, 8, or 12. 0 when none is out.
  final int petErrandHours;

  /// Prize locked in when the pet was sent.
  final int petErrandGold;
  final int petErrandEssence;
  final int petErrandEmbers;

  /// 0, 3, 7, or 14. A long-absence chest waiting to be claimed.
  /// Survives Ascend. Old saves default to 0.
  final int comebackTier;

  /// Fresh install with no save file — hub offers one WATCH gold pile.
  final bool reinstallPouchDue;

  /// That offer was taken or skipped after grant.
  final bool reinstallPouchClaimed;

  static const empty = MetaDepthState();

  int get basePetRosterCap => 6 + petRosterCapBonus;

  int relicTierOf(String id) => relicTiers[id] ?? 0;

  bool hasPrestige(String id) => prestigePurchases.contains(id);

  MetaDepthState copyWith({
    int? sanctuaryXpLevel,
    int? sanctuaryGoldPrestige,
    int? sanctuaryPowerPrestige,
    int? sanctuaryVitalityPrestige,
    int? sanctuaryXpPrestige,
    int? sanctuaryDefensePrestige,
    int? stashBonusSlots,
    int? combinatorLuck,
    int? godHandCdLevel,
    int? torchKeepLevel,
    int? legacyPoints,
    int? ascendBlessings,
    int? ascendStreak,
    int? bestAscendStreak,
    List<String>? titles,
    String? activeTitle,
    Map<String, int>? relicTiers,
    int? embers,
    int? cinders,
    String? cinderWeekKey,
    int? cinderExchanges,
    List<String>? prestigePurchases,
    String? weeklyKey,
    int? weeklyProgress,
    bool? weeklyClaimed,
    String? weeklyModifier,
    int? weeklyBestTimedKey,
    String? dailyVaultDate,
    int? dailyVaultClears,
    int? dailyBestTimedKey,
    bool? dailyVaultClaimed,
    int? checkInDay,
    int? vaultStreak,
    String? vaultStreakDay,
    String? pushPeakDate,
    int? pushPeakFloor,
    String? prevPushPeakDate,
    int? prevPushPeakFloor,
    String? favoritePetSpecies,
    int? petRosterCapBonus,
    List<String>? zoneTrophies,
    int? jobChainCount,
    String? dailyQuestDate,
    String? questWeekKey,
    int? bountyRung,
    int? lifetimeFloorClears,
    int? lifetimeBossKills,
    int? lifetimeAbilityCasts,
    int? lifetimePetHatches,
    int? lifetimePetMerges,
    int? lifetimeAscends,
    int? highestHardmodeCleared,
    int? gauntletBestFloor,
    List<String>? spireTrophies,
    int? lifetimeGauntletFloors,
    int? riftBestTier,
    int? riftPreferredTier,
    int? lifetimeRiftClears,
    List<String>? claimedRiftMilestones,
    int? grBestTier,
    int? grPreferredTier,
    int? lifetimeGrClears,
    List<String>? claimedGrMilestones,
    List<String>? codexClaims,
    int? soulboundRefine,
    bool? soulboundIsArmor,
    int? heirloomAlBonus,
    bool? noWipeAscendReady,
    int? relicRespecs,
    bool? partySlot5Unlocked,
    List<String>? unlockedSpecs,
    List<String>? pendingHeroReveals,
    List<String>? claimedWillRanks,
    List<String>? claimedGauntletMilestones,
    int? godHandStyle,
    int? dailyEssenceBonusLevel,
    int? gauntletGoldBonusLevel,
    int? loadoutBonusSlots,
    int? marketDiscountLevel,
    int? filterSpanLevel,
    int? offlineHighlightBonus,
    String? seasonKey,
    List<String>? claimedSeasonRewards,
    List<String>? claimedWeekGoals,
    String? leaderboardSeasonKey,
    int? seasonBestTimedKey,
    int? seasonBestTimedClearMs,
    int? seasonBestGauntletFloor,
    int? seasonBestGrTier,
    int? seasonBestGrClearMs,
    int? cloudSaveUpdatedMs,
    bool? playGamesOptIn,
    String? cloudBackupSeal,
    String? cloudBackupPreviousSeal,
    int? dismissedPlayUpdateVersionCode,
    int? hubIdleSubSec,
    int? hubAfkSec,
    String? apexCraftClassId,
    String? apexCraftRoleTag,
    String? apexCraftSlot,
    String? apexTargetMatId,
    int? apexTargetProgress,
    int? adBoostUntilMs,
    int? adTickets,
    int? adAtkUntilMs,
    int? adGoldUntilMs,
    int? adXpUntilMs,
    int? adMoveUntilMs,
    int? adLootUntilMs,
    int? adSpeedUntilMs,
    bool? adOfflineMulPending,
    int? adOfflineMulExpiresMs,
    String? adFreeDailyClaimUtc,
    String? scrollWellUtcDay,
    int? scrollWellBonusClaims,
    String? questRerollUtcDay,
    int? questRerollsToday,
    int? stashGoldBuys,
    int? stashCinderBuys,
    String? petErrandStockUtcDay,
    int? petErrandStockRemaining,
    int? petShipmentBonus,
    int? farmIntensity,
    int? farmTryUsesLeft,
    int? shopOfferStartedMs,
    bool? cinderPouchDoubled,
    bool? paidSeasonPass,
    bool? adFree,
    Roi2Persist? roi2,
    int? rewardedWatchCount,
    bool? adFreeNudgeShown,
    String? campAdUtc,
    int? campAdClaims,
    String? extraTicketAdsUtc,
    int? extraTicketAdsToday,
    bool? wispUnlocked,
    String? wispGiftUtcDay,
    int? wispGiftClaimsToday,
    int? wispNextSpawnMs,
    int? wispPendingWatchGold,
    int? wispPendingKeepGold,
    bool? wispBossHold,
    bool? shopStarterClaimed,
    int? shopBagBonusSlots,
    int? shopPermScrolls,
    bool? shopLongAway,
    List<String>? grantedShopPurchaseIds,
    List<String>? redeemedCoupons,
    String? monthPassKey,
    int? monthlyBestTimedKey,
    int? monthlyBestGrTier,
    List<String>? claimedMonthGoals,
    int? challengeBestBossRushKey,
    int? challengeBestNoFlaskKey,
    int? challengeBestTinyKey,
    String? worldBossWeekKey,
    int? worldBossTickets,
    bool? worldBossClearedWeek,
    List<String>? constellationNodes,
    int? constellationPointsEarned,
    int? constellationPointsSpent,
    bool? constellationStarterGranted,
    int? paragonPointsEarned,
    int? paragonGold,
    int? paragonEssence,
    String? apexTrialMonthKey,
    bool? apexTrialCleared,
    int? godHandSmashCount,
    List<String>? claimedGodHandMastery,
    bool? rosterExhibition,
    bool? freshPrestige,
    int? funnelInstallMs,
    List<String>? funnelLogged,
    bool? notifyOptIn,
    bool? notifyPrompted,
    List<int>? notifyPingMs,
    bool? reviewPrompted,
    int? reviewAskCount,
    int? reviewSnoozeUntilMs,
    int? sessionCount,
    int? dungeonEnterCount,
    bool? awayFightTipSeen,
    String? awayPromiseUtc,
    String? friendCode,
    int? friendClaimsPaid,
    String? friendInviteUsed,
    bool? friendReferrerChecked,
    int? friendReferrerTries,
    String? petErrandPetId,
    int? petErrandEndsMs,
    int? petErrandHours,
    int? petErrandGold,
    int? petErrandEssence,
    int? petErrandEmbers,
    int? comebackTier,
    bool? reinstallPouchDue,
    bool? reinstallPouchClaimed,
  }) {
    return MetaDepthState(
      sanctuaryXpLevel: sanctuaryXpLevel ?? this.sanctuaryXpLevel,
      sanctuaryGoldPrestige:
          sanctuaryGoldPrestige ?? this.sanctuaryGoldPrestige,
      sanctuaryPowerPrestige:
          sanctuaryPowerPrestige ?? this.sanctuaryPowerPrestige,
      sanctuaryVitalityPrestige:
          sanctuaryVitalityPrestige ?? this.sanctuaryVitalityPrestige,
      sanctuaryXpPrestige: sanctuaryXpPrestige ?? this.sanctuaryXpPrestige,
      sanctuaryDefensePrestige:
          sanctuaryDefensePrestige ?? this.sanctuaryDefensePrestige,
      stashBonusSlots: stashBonusSlots ?? this.stashBonusSlots,
      combinatorLuck: combinatorLuck ?? this.combinatorLuck,
      godHandCdLevel: godHandCdLevel ?? this.godHandCdLevel,
      torchKeepLevel: torchKeepLevel ?? this.torchKeepLevel,
      legacyPoints: legacyPoints ?? this.legacyPoints,
      ascendBlessings: ascendBlessings ?? this.ascendBlessings,
      ascendStreak: ascendStreak ?? this.ascendStreak,
      bestAscendStreak: bestAscendStreak ?? this.bestAscendStreak,
      titles: titles ?? this.titles,
      activeTitle: activeTitle ?? this.activeTitle,
      relicTiers: relicTiers ?? this.relicTiers,
      embers: embers ?? this.embers,
      cinders: cinders ?? this.cinders,
      cinderWeekKey: cinderWeekKey ?? this.cinderWeekKey,
      cinderExchanges: cinderExchanges ?? this.cinderExchanges,
      prestigePurchases: prestigePurchases ?? this.prestigePurchases,
      weeklyKey: weeklyKey ?? this.weeklyKey,
      weeklyProgress: weeklyProgress ?? this.weeklyProgress,
      weeklyClaimed: weeklyClaimed ?? this.weeklyClaimed,
      weeklyModifier: weeklyModifier ?? this.weeklyModifier,
      weeklyBestTimedKey: weeklyBestTimedKey ?? this.weeklyBestTimedKey,
      dailyVaultDate: dailyVaultDate ?? this.dailyVaultDate,
      dailyVaultClears: dailyVaultClears ?? this.dailyVaultClears,
      dailyBestTimedKey: dailyBestTimedKey ?? this.dailyBestTimedKey,
      dailyVaultClaimed: dailyVaultClaimed ?? this.dailyVaultClaimed,
      checkInDay: checkInDay ?? this.checkInDay,
      vaultStreak: vaultStreak ?? this.vaultStreak,
      vaultStreakDay: vaultStreakDay ?? this.vaultStreakDay,
      pushPeakDate: pushPeakDate ?? this.pushPeakDate,
      pushPeakFloor: pushPeakFloor ?? this.pushPeakFloor,
      prevPushPeakDate: prevPushPeakDate ?? this.prevPushPeakDate,
      prevPushPeakFloor: prevPushPeakFloor ?? this.prevPushPeakFloor,
      favoritePetSpecies: favoritePetSpecies ?? this.favoritePetSpecies,
      petRosterCapBonus: petRosterCapBonus ?? this.petRosterCapBonus,
      zoneTrophies: zoneTrophies ?? this.zoneTrophies,
      jobChainCount: jobChainCount ?? this.jobChainCount,
      dailyQuestDate: dailyQuestDate ?? this.dailyQuestDate,
      questWeekKey: questWeekKey ?? this.questWeekKey,
      bountyRung: bountyRung ?? this.bountyRung,
      lifetimeFloorClears: lifetimeFloorClears ?? this.lifetimeFloorClears,
      lifetimeBossKills: lifetimeBossKills ?? this.lifetimeBossKills,
      lifetimeAbilityCasts: lifetimeAbilityCasts ?? this.lifetimeAbilityCasts,
      lifetimePetHatches: lifetimePetHatches ?? this.lifetimePetHatches,
      lifetimePetMerges: lifetimePetMerges ?? this.lifetimePetMerges,
      lifetimeAscends: lifetimeAscends ?? this.lifetimeAscends,
      highestHardmodeCleared:
          highestHardmodeCleared ?? this.highestHardmodeCleared,
      gauntletBestFloor: gauntletBestFloor ?? this.gauntletBestFloor,
      spireTrophies: spireTrophies ?? this.spireTrophies,
      lifetimeGauntletFloors:
          lifetimeGauntletFloors ?? this.lifetimeGauntletFloors,
      riftBestTier: riftBestTier ?? this.riftBestTier,
      riftPreferredTier: riftPreferredTier ?? this.riftPreferredTier,
      lifetimeRiftClears: lifetimeRiftClears ?? this.lifetimeRiftClears,
      claimedRiftMilestones:
          claimedRiftMilestones ?? this.claimedRiftMilestones,
      grBestTier: grBestTier ?? this.grBestTier,
      grPreferredTier: grPreferredTier ?? this.grPreferredTier,
      lifetimeGrClears: lifetimeGrClears ?? this.lifetimeGrClears,
      claimedGrMilestones: claimedGrMilestones ?? this.claimedGrMilestones,
      codexClaims: codexClaims ?? this.codexClaims,
      soulboundRefine: soulboundRefine ?? this.soulboundRefine,
      soulboundIsArmor: soulboundIsArmor ?? this.soulboundIsArmor,
      heirloomAlBonus: heirloomAlBonus ?? this.heirloomAlBonus,
      noWipeAscendReady: noWipeAscendReady ?? this.noWipeAscendReady,
      relicRespecs: relicRespecs ?? this.relicRespecs,
      partySlot5Unlocked: partySlot5Unlocked ?? this.partySlot5Unlocked,
      unlockedSpecs: unlockedSpecs ?? this.unlockedSpecs,
      pendingHeroReveals: pendingHeroReveals ?? this.pendingHeroReveals,
      claimedWillRanks: claimedWillRanks ?? this.claimedWillRanks,
      claimedGauntletMilestones:
          claimedGauntletMilestones ?? this.claimedGauntletMilestones,
      godHandStyle: godHandStyle ?? this.godHandStyle,
      dailyEssenceBonusLevel:
          dailyEssenceBonusLevel ?? this.dailyEssenceBonusLevel,
      gauntletGoldBonusLevel:
          gauntletGoldBonusLevel ?? this.gauntletGoldBonusLevel,
      loadoutBonusSlots: loadoutBonusSlots ?? this.loadoutBonusSlots,
      marketDiscountLevel: marketDiscountLevel ?? this.marketDiscountLevel,
      filterSpanLevel: filterSpanLevel ?? this.filterSpanLevel,
      offlineHighlightBonus:
          offlineHighlightBonus ?? this.offlineHighlightBonus,
      seasonKey: seasonKey ?? this.seasonKey,
      claimedSeasonRewards: claimedSeasonRewards ?? this.claimedSeasonRewards,
      claimedWeekGoals: claimedWeekGoals ?? this.claimedWeekGoals,
      leaderboardSeasonKey: leaderboardSeasonKey ?? this.leaderboardSeasonKey,
      seasonBestTimedKey: seasonBestTimedKey ?? this.seasonBestTimedKey,
      seasonBestTimedClearMs:
          seasonBestTimedClearMs ?? this.seasonBestTimedClearMs,
      seasonBestGauntletFloor:
          seasonBestGauntletFloor ?? this.seasonBestGauntletFloor,
      seasonBestGrTier: seasonBestGrTier ?? this.seasonBestGrTier,
      seasonBestGrClearMs: seasonBestGrClearMs ?? this.seasonBestGrClearMs,
      cloudSaveUpdatedMs: cloudSaveUpdatedMs ?? this.cloudSaveUpdatedMs,
      playGamesOptIn: playGamesOptIn ?? this.playGamesOptIn,
      cloudBackupSeal: cloudBackupSeal ?? this.cloudBackupSeal,
      cloudBackupPreviousSeal:
          cloudBackupPreviousSeal ?? this.cloudBackupPreviousSeal,
      dismissedPlayUpdateVersionCode:
          dismissedPlayUpdateVersionCode ?? this.dismissedPlayUpdateVersionCode,
      hubIdleSubSec: hubIdleSubSec ?? this.hubIdleSubSec,
      hubAfkSec: hubAfkSec ?? this.hubAfkSec,
      apexCraftClassId: apexCraftClassId ?? this.apexCraftClassId,
      apexCraftRoleTag: apexCraftRoleTag ?? this.apexCraftRoleTag,
      apexCraftSlot: apexCraftSlot ?? this.apexCraftSlot,
      apexTargetMatId: apexTargetMatId ?? this.apexTargetMatId,
      apexTargetProgress: apexTargetProgress ?? this.apexTargetProgress,
      adBoostUntilMs: adBoostUntilMs ?? this.adBoostUntilMs,
      adTickets: adTickets ?? this.adTickets,
      adAtkUntilMs: adAtkUntilMs ?? this.adAtkUntilMs,
      adGoldUntilMs: adGoldUntilMs ?? this.adGoldUntilMs,
      adXpUntilMs: adXpUntilMs ?? this.adXpUntilMs,
      adMoveUntilMs: adMoveUntilMs ?? this.adMoveUntilMs,
      adLootUntilMs: adLootUntilMs ?? this.adLootUntilMs,
      adSpeedUntilMs: adSpeedUntilMs ?? this.adSpeedUntilMs,
      adOfflineMulPending: adOfflineMulPending ?? this.adOfflineMulPending,
      adOfflineMulExpiresMs:
          adOfflineMulExpiresMs ?? this.adOfflineMulExpiresMs,
      adFreeDailyClaimUtc: adFreeDailyClaimUtc ?? this.adFreeDailyClaimUtc,
      scrollWellUtcDay: scrollWellUtcDay ?? this.scrollWellUtcDay,
      scrollWellBonusClaims:
          scrollWellBonusClaims ?? this.scrollWellBonusClaims,
      questRerollUtcDay: questRerollUtcDay ?? this.questRerollUtcDay,
      questRerollsToday: questRerollsToday ?? this.questRerollsToday,
      stashGoldBuys: stashGoldBuys ?? this.stashGoldBuys,
      stashCinderBuys: stashCinderBuys ?? this.stashCinderBuys,
      petErrandStockUtcDay: petErrandStockUtcDay ?? this.petErrandStockUtcDay,
      petErrandStockRemaining:
          petErrandStockRemaining ?? this.petErrandStockRemaining,
      petShipmentBonus: petShipmentBonus ?? this.petShipmentBonus,
      farmIntensity: farmIntensity ?? this.farmIntensity,
      farmTryUsesLeft: farmTryUsesLeft ?? this.farmTryUsesLeft,
      shopOfferStartedMs: shopOfferStartedMs ?? this.shopOfferStartedMs,
      cinderPouchDoubled: cinderPouchDoubled ?? this.cinderPouchDoubled,
      paidSeasonPass: paidSeasonPass ?? this.paidSeasonPass,
      adFree: adFree ?? this.adFree,
      roi2: roi2 ?? this.roi2,
      rewardedWatchCount: rewardedWatchCount ?? this.rewardedWatchCount,
      adFreeNudgeShown: adFreeNudgeShown ?? this.adFreeNudgeShown,
      campAdUtc: campAdUtc ?? this.campAdUtc,
      campAdClaims: campAdClaims ?? this.campAdClaims,
      extraTicketAdsUtc: extraTicketAdsUtc ?? this.extraTicketAdsUtc,
      extraTicketAdsToday: extraTicketAdsToday ?? this.extraTicketAdsToday,
      wispUnlocked: wispUnlocked ?? this.wispUnlocked,
      wispGiftUtcDay: wispGiftUtcDay ?? this.wispGiftUtcDay,
      wispGiftClaimsToday: wispGiftClaimsToday ?? this.wispGiftClaimsToday,
      wispNextSpawnMs: wispNextSpawnMs ?? this.wispNextSpawnMs,
      wispPendingWatchGold: wispPendingWatchGold ?? this.wispPendingWatchGold,
      wispPendingKeepGold: wispPendingKeepGold ?? this.wispPendingKeepGold,
      wispBossHold: wispBossHold ?? this.wispBossHold,
      shopStarterClaimed: shopStarterClaimed ?? this.shopStarterClaimed,
      shopBagBonusSlots: shopBagBonusSlots ?? this.shopBagBonusSlots,
      shopPermScrolls: shopPermScrolls ?? this.shopPermScrolls,
      shopLongAway: shopLongAway ?? this.shopLongAway,
      grantedShopPurchaseIds:
          grantedShopPurchaseIds ?? this.grantedShopPurchaseIds,
      redeemedCoupons: redeemedCoupons ?? this.redeemedCoupons,
      monthPassKey: monthPassKey ?? this.monthPassKey,
      monthlyBestTimedKey: monthlyBestTimedKey ?? this.monthlyBestTimedKey,
      monthlyBestGrTier: monthlyBestGrTier ?? this.monthlyBestGrTier,
      claimedMonthGoals: claimedMonthGoals ?? this.claimedMonthGoals,
      challengeBestBossRushKey:
          challengeBestBossRushKey ?? this.challengeBestBossRushKey,
      challengeBestNoFlaskKey:
          challengeBestNoFlaskKey ?? this.challengeBestNoFlaskKey,
      challengeBestTinyKey: challengeBestTinyKey ?? this.challengeBestTinyKey,
      worldBossWeekKey: worldBossWeekKey ?? this.worldBossWeekKey,
      worldBossTickets: worldBossTickets ?? this.worldBossTickets,
      worldBossClearedWeek: worldBossClearedWeek ?? this.worldBossClearedWeek,
      constellationNodes: constellationNodes ?? this.constellationNodes,
      constellationPointsEarned:
          constellationPointsEarned ?? this.constellationPointsEarned,
      constellationPointsSpent:
          constellationPointsSpent ?? this.constellationPointsSpent,
      constellationStarterGranted:
          constellationStarterGranted ?? this.constellationStarterGranted,
      paragonPointsEarned: paragonPointsEarned ?? this.paragonPointsEarned,
      paragonGold: paragonGold ?? this.paragonGold,
      paragonEssence: paragonEssence ?? this.paragonEssence,
      apexTrialMonthKey: apexTrialMonthKey ?? this.apexTrialMonthKey,
      apexTrialCleared: apexTrialCleared ?? this.apexTrialCleared,
      godHandSmashCount: godHandSmashCount ?? this.godHandSmashCount,
      claimedGodHandMastery:
          claimedGodHandMastery ?? this.claimedGodHandMastery,
      rosterExhibition: rosterExhibition ?? this.rosterExhibition,
      freshPrestige: freshPrestige ?? this.freshPrestige,
      funnelInstallMs: funnelInstallMs ?? this.funnelInstallMs,
      funnelLogged: funnelLogged ?? this.funnelLogged,
      notifyOptIn: notifyOptIn ?? this.notifyOptIn,
      notifyPrompted: notifyPrompted ?? this.notifyPrompted,
      notifyPingMs: notifyPingMs ?? this.notifyPingMs,
      reviewPrompted: reviewPrompted ?? this.reviewPrompted,
      reviewAskCount: reviewAskCount ?? this.reviewAskCount,
      reviewSnoozeUntilMs: reviewSnoozeUntilMs ?? this.reviewSnoozeUntilMs,
      sessionCount: sessionCount ?? this.sessionCount,
      dungeonEnterCount: dungeonEnterCount ?? this.dungeonEnterCount,
      awayFightTipSeen: awayFightTipSeen ?? this.awayFightTipSeen,
      awayPromiseUtc: awayPromiseUtc ?? this.awayPromiseUtc,
      friendCode: friendCode ?? this.friendCode,
      friendClaimsPaid: friendClaimsPaid ?? this.friendClaimsPaid,
      friendInviteUsed: friendInviteUsed ?? this.friendInviteUsed,
      friendReferrerChecked:
          friendReferrerChecked ?? this.friendReferrerChecked,
      friendReferrerTries: friendReferrerTries ?? this.friendReferrerTries,
      petErrandPetId: petErrandPetId ?? this.petErrandPetId,
      petErrandEndsMs: petErrandEndsMs ?? this.petErrandEndsMs,
      petErrandHours: petErrandHours ?? this.petErrandHours,
      petErrandGold: petErrandGold ?? this.petErrandGold,
      petErrandEssence: petErrandEssence ?? this.petErrandEssence,
      petErrandEmbers: petErrandEmbers ?? this.petErrandEmbers,
      comebackTier: comebackTier ?? this.comebackTier,
      reinstallPouchDue: reinstallPouchDue ?? this.reinstallPouchDue,
      reinstallPouchClaimed:
          reinstallPouchClaimed ?? this.reinstallPouchClaimed,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'sanctuaryXpLevel': sanctuaryXpLevel,
    'sanctuaryGoldPrestige': sanctuaryGoldPrestige,
    'sanctuaryPowerPrestige': sanctuaryPowerPrestige,
    'sanctuaryVitalityPrestige': sanctuaryVitalityPrestige,
    'sanctuaryXpPrestige': sanctuaryXpPrestige,
    'sanctuaryDefensePrestige': sanctuaryDefensePrestige,
    'stashBonusSlots': stashBonusSlots,
    'combinatorLuck': combinatorLuck,
    'godHandCdLevel': godHandCdLevel,
    'torchKeepLevel': torchKeepLevel,
    'legacyPoints': legacyPoints,
    'ascendBlessings': ascendBlessings,
    'ascendStreak': ascendStreak,
    'bestAscendStreak': bestAscendStreak,
    'titles': titles,
    'activeTitle': activeTitle,
    'relicTiers': relicTiers,
    'embers': embers,
    'cinders': cinders,
    'cinderWeekKey': cinderWeekKey,
    'cinderExchanges': cinderExchanges,
    'prestigePurchases': prestigePurchases,
    'weeklyKey': weeklyKey,
    'weeklyProgress': weeklyProgress,
    'weeklyClaimed': weeklyClaimed,
    'weeklyModifier': weeklyModifier,
    'weeklyBestTimedKey': weeklyBestTimedKey,
    'dailyVaultDate': dailyVaultDate,
    'dailyVaultClears': dailyVaultClears,
    'dailyBestTimedKey': dailyBestTimedKey,
    'dailyVaultClaimed': dailyVaultClaimed,
    'checkInDay': checkInDay,
    'vaultStreak': vaultStreak,
    'vaultStreakDay': vaultStreakDay,
    'pushPeakDate': pushPeakDate,
    'pushPeakFloor': pushPeakFloor,
    'prevPushPeakDate': prevPushPeakDate,
    'prevPushPeakFloor': prevPushPeakFloor,
    'favoritePetSpecies': favoritePetSpecies,
    'petRosterCapBonus': petRosterCapBonus,
    'zoneTrophies': zoneTrophies,
    'jobChainCount': jobChainCount,
    'dailyQuestDate': dailyQuestDate,
    'questWeekKey': questWeekKey,
    'bountyRung': bountyRung,
    'lifetimeFloorClears': lifetimeFloorClears,
    'lifetimeBossKills': lifetimeBossKills,
    'lifetimeAbilityCasts': lifetimeAbilityCasts,
    'lifetimePetHatches': lifetimePetHatches,
    'lifetimePetMerges': lifetimePetMerges,
    'lifetimeAscends': lifetimeAscends,
    'highestHardmodeCleared': highestHardmodeCleared,
    'gauntletBestFloor': gauntletBestFloor,
    'spireTrophies': spireTrophies,
    'lifetimeGauntletFloors': lifetimeGauntletFloors,
    'riftBestTier': riftBestTier,
    'riftPreferredTier': riftPreferredTier,
    'lifetimeRiftClears': lifetimeRiftClears,
    'claimedRiftMilestones': claimedRiftMilestones,
    'grBestTier': grBestTier,
    'grPreferredTier': grPreferredTier,
    'lifetimeGrClears': lifetimeGrClears,
    'claimedGrMilestones': claimedGrMilestones,
    'codexClaims': codexClaims,
    'soulboundRefine': soulboundRefine,
    'soulboundIsArmor': soulboundIsArmor,
    'heirloomAlBonus': heirloomAlBonus,
    'noWipeAscendReady': noWipeAscendReady,
    'relicRespecs': relicRespecs,
    'partySlot5Unlocked': partySlot5Unlocked,
    'unlockedSpecs': unlockedSpecs,
    'pendingHeroReveals': pendingHeroReveals,
    'claimedWillRanks': claimedWillRanks,
    'claimedGauntletMilestones': claimedGauntletMilestones,
    'godHandStyle': godHandStyle,
    'dailyEssenceBonusLevel': dailyEssenceBonusLevel,
    'gauntletGoldBonusLevel': gauntletGoldBonusLevel,
    'loadoutBonusSlots': loadoutBonusSlots,
    'marketDiscountLevel': marketDiscountLevel,
    'filterSpanLevel': filterSpanLevel,
    'offlineHighlightBonus': offlineHighlightBonus,
    'seasonKey': seasonKey,
    'claimedSeasonRewards': claimedSeasonRewards,
    'claimedWeekGoals': claimedWeekGoals,
    'leaderboardSeasonKey': leaderboardSeasonKey,
    'seasonBestTimedKey': seasonBestTimedKey,
    'seasonBestTimedClearMs': seasonBestTimedClearMs,
    'seasonBestGauntletFloor': seasonBestGauntletFloor,
    'seasonBestGrTier': seasonBestGrTier,
    'seasonBestGrClearMs': seasonBestGrClearMs,
    'cloudSaveUpdatedMs': cloudSaveUpdatedMs,
    'playGamesOptIn': playGamesOptIn,
    'cloudBackupSeal': cloudBackupSeal,
    'cloudBackupPreviousSeal': cloudBackupPreviousSeal,
    'dismissedPlayUpdateVersionCode': dismissedPlayUpdateVersionCode,
    'hubIdleSubSec': hubIdleSubSec,
    'hubAfkSec': hubAfkSec,
    'apexCraftClassId': apexCraftClassId,
    'apexCraftRoleTag': apexCraftRoleTag,
    'apexCraftSlot': apexCraftSlot,
    'apexTargetMatId': apexTargetMatId,
    'apexTargetProgress': apexTargetProgress,
    'adBoostUntilMs': adBoostUntilMs,
    'adTickets': adTickets,
    'adAtkUntilMs': adAtkUntilMs,
    'adGoldUntilMs': adGoldUntilMs,
    'adXpUntilMs': adXpUntilMs,
    'adMoveUntilMs': adMoveUntilMs,
    'adLootUntilMs': adLootUntilMs,
    'adSpeedUntilMs': adSpeedUntilMs,
    'adOfflineMulPending': adOfflineMulPending,
    'adOfflineMulExpiresMs': adOfflineMulExpiresMs,
    'adFreeDailyClaimUtc': adFreeDailyClaimUtc,
    'scrollWellUtcDay': scrollWellUtcDay,
    'scrollWellBonusClaims': scrollWellBonusClaims,
    'questRerollUtcDay': questRerollUtcDay,
    'questRerollsToday': questRerollsToday,
    'stashGoldBuys': stashGoldBuys,
    'stashCinderBuys': stashCinderBuys,
    'petErrandStockUtcDay': petErrandStockUtcDay,
    'petErrandStockRemaining': petErrandStockRemaining,
    'petShipmentBonus': petShipmentBonus,
    'farmIntensity': farmIntensity,
    'farmTryUsesLeft': farmTryUsesLeft,
    'shopOfferStartedMs': shopOfferStartedMs,
    'cinderPouchDoubled': cinderPouchDoubled,
    'paidSeasonPass': paidSeasonPass,
    'adFree': adFree,
    'roi2': roi2.toJson(),
    'rewardedWatchCount': rewardedWatchCount,
    'adFreeNudgeShown': adFreeNudgeShown,
    'campAdUtc': campAdUtc,
    'campAdClaims': campAdClaims,
    'extraTicketAdsUtc': extraTicketAdsUtc,
    'extraTicketAdsToday': extraTicketAdsToday,
    'wispUnlocked': wispUnlocked,
    'wispGiftUtcDay': wispGiftUtcDay,
    'wispGiftClaimsToday': wispGiftClaimsToday,
    'wispNextSpawnMs': wispNextSpawnMs,
    'wispPendingWatchGold': wispPendingWatchGold,
    'wispPendingKeepGold': wispPendingKeepGold,
    'wispBossHold': wispBossHold,
    'shopStarterClaimed': shopStarterClaimed,
    'shopBagBonusSlots': shopBagBonusSlots,
    'shopPermScrolls': shopPermScrolls,
    'shopLongAway': shopLongAway,
    'grantedShopPurchaseIds': grantedShopPurchaseIds,
    'redeemedCoupons': redeemedCoupons,
    'monthPassKey': monthPassKey,
    'monthlyBestTimedKey': monthlyBestTimedKey,
    'monthlyBestGrTier': monthlyBestGrTier,
    'claimedMonthGoals': claimedMonthGoals,
    'challengeBestBossRushKey': challengeBestBossRushKey,
    'challengeBestNoFlaskKey': challengeBestNoFlaskKey,
    'challengeBestTinyKey': challengeBestTinyKey,
    'worldBossWeekKey': worldBossWeekKey,
    'worldBossTickets': worldBossTickets,
    'worldBossClearedWeek': worldBossClearedWeek,
    'constellationNodes': constellationNodes,
    'constellationPointsEarned': constellationPointsEarned,
    'constellationPointsSpent': constellationPointsSpent,
    'constellationStarterGranted': constellationStarterGranted,
    'paragonPointsEarned': paragonPointsEarned,
    'paragonGold': paragonGold,
    'paragonEssence': paragonEssence,
    'apexTrialMonthKey': apexTrialMonthKey,
    'apexTrialCleared': apexTrialCleared,
    'godHandSmashCount': godHandSmashCount,
    'claimedGodHandMastery': claimedGodHandMastery,
    'rosterExhibition': rosterExhibition,
    'freshPrestige': freshPrestige,
    'funnelInstallMs': funnelInstallMs,
    'funnelLogged': funnelLogged,
    'notifyOptIn': notifyOptIn,
    'notifyPrompted': notifyPrompted,
    'notifyPingMs': notifyPingMs,
    'reviewPrompted': reviewPrompted,
    'reviewAskCount': reviewAskCount,
    'reviewSnoozeUntilMs': reviewSnoozeUntilMs,
    'sessionCount': sessionCount,
    if (dungeonEnterCount > 0) 'dungeonEnterCount': dungeonEnterCount,
    'awayFightTipSeen': awayFightTipSeen,
    'awayPromiseUtc': awayPromiseUtc,
    'friendCode': friendCode,
    'friendClaimsPaid': friendClaimsPaid,
    'friendInviteUsed': friendInviteUsed,
    'friendReferrerChecked': friendReferrerChecked,
    'friendReferrerTries': friendReferrerTries,
    'petErrandPetId': petErrandPetId,
    'petErrandEndsMs': petErrandEndsMs,
    'petErrandHours': petErrandHours,
    'petErrandGold': petErrandGold,
    'petErrandEssence': petErrandEssence,
    'petErrandEmbers': petErrandEmbers,
    'comebackTier': comebackTier,
    'reinstallPouchDue': reinstallPouchDue,
    'reinstallPouchClaimed': reinstallPouchClaimed,
  };

  factory MetaDepthState.fromJson(Map<String, dynamic>? json) {
    if (json == null) return empty;
    final tiersRaw = json['relicTiers'];
    final tiers = <String, int>{};
    if (tiersRaw is Map) {
      for (final e in tiersRaw.entries) {
        tiers['${e.key}'] = (e.value as num?)?.toInt() ?? 0;
      }
    }
    final adMig = _migrateLegacyAdBoost(json);
    return MetaDepthState(
      sanctuaryXpLevel: (json['sanctuaryXpLevel'] as num?)?.toInt() ?? 0,
      sanctuaryGoldPrestige:
          (json['sanctuaryGoldPrestige'] as num?)?.toInt() ?? 0,
      sanctuaryPowerPrestige:
          (json['sanctuaryPowerPrestige'] as num?)?.toInt() ?? 0,
      sanctuaryVitalityPrestige:
          (json['sanctuaryVitalityPrestige'] as num?)?.toInt() ?? 0,
      sanctuaryXpPrestige: (json['sanctuaryXpPrestige'] as num?)?.toInt() ?? 0,
      sanctuaryDefensePrestige:
          (json['sanctuaryDefensePrestige'] as num?)?.toInt() ?? 0,
      stashBonusSlots: (json['stashBonusSlots'] as num?)?.toInt() ?? 0,
      combinatorLuck: (json['combinatorLuck'] as num?)?.toInt() ?? 0,
      godHandCdLevel: (json['godHandCdLevel'] as num?)?.toInt() ?? 0,
      torchKeepLevel: (json['torchKeepLevel'] as num?)?.toInt() ?? 0,
      legacyPoints: (json['legacyPoints'] as num?)?.toInt() ?? 0,
      ascendBlessings: (json['ascendBlessings'] as num?)?.toInt() ?? 0,
      ascendStreak: (json['ascendStreak'] as num?)?.toInt() ?? 0,
      bestAscendStreak: (json['bestAscendStreak'] as num?)?.toInt() ?? 0,
      titles: [
        for (final raw
            in (json['titles'] as List<dynamic>?) ?? const <dynamic>[])
          _retiredTitle(raw as String),
      ],
      activeTitle: _retiredTitle((json['activeTitle'] as String?) ?? ''),
      relicTiers: tiers,
      embers: (json['embers'] as num?)?.toInt() ?? 0,
      cinders: (json['cinders'] as num?)?.toInt() ?? 0,
      cinderWeekKey: json['cinderWeekKey'] as String? ?? '',
      cinderExchanges: (json['cinderExchanges'] as num?)?.toInt() ?? 0,
      prestigePurchases:
          (json['prestigePurchases'] as List<dynamic>?)?.cast<String>() ??
          const [],
      weeklyKey: (json['weeklyKey'] as String?) ?? '',
      weeklyProgress: (json['weeklyProgress'] as num?)?.toInt() ?? 0,
      weeklyClaimed: (json['weeklyClaimed'] as bool?) ?? false,
      weeklyModifier: (json['weeklyModifier'] as String?) ?? '',
      weeklyBestTimedKey: ((json['weeklyBestTimedKey'] as num?)?.toInt() ?? 0)
          .clamp(0, kEndlessLadderBound),
      dailyVaultDate: (json['dailyVaultDate'] as String?) ?? '',
      dailyVaultClears: ((json['dailyVaultClears'] as num?)?.toInt() ?? 0)
          .clamp(0, 999),
      dailyBestTimedKey: ((json['dailyBestTimedKey'] as num?)?.toInt() ?? 0)
          .clamp(0, kEndlessLadderBound),
      dailyVaultClaimed: (json['dailyVaultClaimed'] as bool?) ?? false,
      checkInDay: ((json['checkInDay'] as num?)?.toInt() ?? 1).clamp(1, 7),
      vaultStreak: ((json['vaultStreak'] as num?)?.toInt() ?? 0).clamp(0, 9999),
      vaultStreakDay: (json['vaultStreakDay'] as String?) ?? '',
      pushPeakDate: (json['pushPeakDate'] as String?) ?? '',
      pushPeakFloor: ((json['pushPeakFloor'] as num?)?.toInt() ?? 0).clamp(
        0,
        999,
      ),
      prevPushPeakDate: (json['prevPushPeakDate'] as String?) ?? '',
      prevPushPeakFloor: ((json['prevPushPeakFloor'] as num?)?.toInt() ?? 0)
          .clamp(0, 999),
      favoritePetSpecies: (json['favoritePetSpecies'] as String?) ?? '',
      petRosterCapBonus: (json['petRosterCapBonus'] as num?)?.toInt() ?? 0,
      zoneTrophies:
          (json['zoneTrophies'] as List<dynamic>?)?.cast<String>() ?? const [],
      jobChainCount: (json['jobChainCount'] as num?)?.toInt() ?? 0,
      dailyQuestDate: (json['dailyQuestDate'] as String?) ?? '',
      questWeekKey: (json['questWeekKey'] as String?) ?? '',
      bountyRung: ((json['bountyRung'] as num?)?.toInt() ?? 0).clamp(0, 5),
      lifetimeFloorClears: (json['lifetimeFloorClears'] as num?)?.toInt() ?? 0,
      lifetimeBossKills: (json['lifetimeBossKills'] as num?)?.toInt() ?? 0,
      lifetimeAbilityCasts:
          (json['lifetimeAbilityCasts'] as num?)?.toInt() ?? 0,
      lifetimePetHatches: (json['lifetimePetHatches'] as num?)?.toInt() ?? 0,
      lifetimePetMerges: (json['lifetimePetMerges'] as num?)?.toInt() ?? 0,
      lifetimeAscends: (json['lifetimeAscends'] as num?)?.toInt() ?? 0,
      highestHardmodeCleared:
          ((json['highestHardmodeCleared'] as num?)?.toInt() ?? 0).clamp(
            0,
            kEndlessLadderBound,
          ),
      gauntletBestFloor: (json['gauntletBestFloor'] as num?)?.toInt() ?? 0,
      spireTrophies:
          (json['spireTrophies'] as List<dynamic>?)
              ?.map((e) => '$e')
              .toList() ??
          const <String>[],
      lifetimeGauntletFloors:
          (json['lifetimeGauntletFloors'] as num?)?.toInt() ?? 0,
      riftBestTier: ((json['riftBestTier'] as num?)?.toInt() ?? 0).clamp(
        0,
        kEndlessLadderBound,
      ),
      riftPreferredTier: ((json['riftPreferredTier'] as num?)?.toInt() ?? 1)
          .clamp(1, kEndlessLadderBound),
      lifetimeRiftClears: (json['lifetimeRiftClears'] as num?)?.toInt() ?? 0,
      claimedRiftMilestones:
          (json['claimedRiftMilestones'] as List<dynamic>?)?.cast<String>() ??
          const [],
      grBestTier: ((json['grBestTier'] as num?)?.toInt() ?? 0).clamp(
        0,
        kEndlessLadderBound,
      ),
      grPreferredTier: ((json['grPreferredTier'] as num?)?.toInt() ?? 1).clamp(
        1,
        kEndlessLadderBound,
      ),
      lifetimeGrClears: (json['lifetimeGrClears'] as num?)?.toInt() ?? 0,
      claimedGrMilestones:
          (json['claimedGrMilestones'] as List<dynamic>?)?.cast<String>() ??
          const [],
      codexClaims:
          (json['codexClaims'] as List<dynamic>?)?.cast<String>() ?? const [],
      soulboundRefine: (json['soulboundRefine'] as num?)?.toInt() ?? 0,
      soulboundIsArmor: (json['soulboundIsArmor'] as bool?) ?? false,
      heirloomAlBonus: (json['heirloomAlBonus'] as num?)?.toInt() ?? 0,
      noWipeAscendReady: (json['noWipeAscendReady'] as bool?) ?? true,
      relicRespecs: (json['relicRespecs'] as num?)?.toInt() ?? 0,
      partySlot5Unlocked: (json['partySlot5Unlocked'] as bool?) ?? false,
      unlockedSpecs:
          (json['unlockedSpecs'] as List<dynamic>?)?.cast<String>() ?? const [],
      pendingHeroReveals:
          (json['pendingHeroReveals'] as List<dynamic>?)?.cast<String>() ??
          const [],
      claimedWillRanks:
          (json['claimedWillRanks'] as List<dynamic>?)?.cast<String>() ??
          const [],
      claimedGauntletMilestones:
          (json['claimedGauntletMilestones'] as List<dynamic>?)
              ?.cast<String>() ??
          const [],
      godHandStyle: ((json['godHandStyle'] as num?)?.toInt() ?? 0).clamp(0, 2),
      dailyEssenceBonusLevel:
          (json['dailyEssenceBonusLevel'] as num?)?.toInt() ?? 0,
      gauntletGoldBonusLevel:
          (json['gauntletGoldBonusLevel'] as num?)?.toInt() ?? 0,
      loadoutBonusSlots: ((json['loadoutBonusSlots'] as num?)?.toInt() ?? 0)
          .clamp(0, 2),
      marketDiscountLevel: ((json['marketDiscountLevel'] as num?)?.toInt() ?? 0)
          .clamp(0, 5),
      filterSpanLevel: ((json['filterSpanLevel'] as num?)?.toInt() ?? 0).clamp(
        0,
        5,
      ),
      offlineHighlightBonus:
          ((json['offlineHighlightBonus'] as num?)?.toInt() ?? 0).clamp(0, 3),
      seasonKey: (json['seasonKey'] as String?) ?? '',
      claimedSeasonRewards:
          (json['claimedSeasonRewards'] as List<dynamic>?)?.cast<String>() ??
          const [],
      claimedWeekGoals:
          (json['claimedWeekGoals'] as List<dynamic>?)?.cast<String>() ??
          const [],
      leaderboardSeasonKey: (json['leaderboardSeasonKey'] as String?) ?? '',
      seasonBestTimedKey: ((json['seasonBestTimedKey'] as num?)?.toInt() ?? 0)
          .clamp(0, kEndlessLadderBound),
      seasonBestTimedClearMs:
          (json['seasonBestTimedClearMs'] as num?)?.toInt() ?? 0,
      seasonBestGauntletFloor:
          (json['seasonBestGauntletFloor'] as num?)?.toInt() ?? 0,
      seasonBestGrTier: ((json['seasonBestGrTier'] as num?)?.toInt() ?? 0)
          .clamp(0, kEndlessLadderBound),
      seasonBestGrClearMs: (json['seasonBestGrClearMs'] as num?)?.toInt() ?? 0,
      cloudSaveUpdatedMs: (json['cloudSaveUpdatedMs'] as num?)?.toInt() ?? 0,
      playGamesOptIn: (json['playGamesOptIn'] as bool?) ?? false,
      cloudBackupSeal: (json['cloudBackupSeal'] as String?) ?? '',
      cloudBackupPreviousSeal:
          (json['cloudBackupPreviousSeal'] as String?) ?? '',
      dismissedPlayUpdateVersionCode:
          (json['dismissedPlayUpdateVersionCode'] as num?)?.toInt() ?? 0,
      hubIdleSubSec: (json['hubIdleSubSec'] as num?)?.toInt() ?? 0,
      hubAfkSec: (json['hubAfkSec'] as num?)?.toInt() ?? 0,
      apexCraftClassId: (json['apexCraftClassId'] as String?) ?? '',
      apexCraftRoleTag: (json['apexCraftRoleTag'] as String?) ?? '',
      apexCraftSlot: (json['apexCraftSlot'] as String?) ?? '',
      apexTargetMatId: (json['apexTargetMatId'] as String?) ?? '',
      apexTargetProgress: (json['apexTargetProgress'] as num?)?.toInt() ?? 0,
      adBoostUntilMs: adMig.legacy,
      adTickets: ((json['adTickets'] as num?)?.toInt() ?? 0).clamp(0, 9999),
      adAtkUntilMs: adMig.atk,
      adGoldUntilMs: adMig.gold,
      adXpUntilMs: (json['adXpUntilMs'] as num?)?.toInt() ?? 0,
      adMoveUntilMs: (json['adMoveUntilMs'] as num?)?.toInt() ?? 0,
      adLootUntilMs: (json['adLootUntilMs'] as num?)?.toInt() ?? 0,
      adSpeedUntilMs: (json['adSpeedUntilMs'] as num?)?.toInt() ?? 0,
      adOfflineMulPending: (json['adOfflineMulPending'] as bool?) ?? false,
      adOfflineMulExpiresMs:
          (json['adOfflineMulExpiresMs'] as num?)?.toInt() ?? 0,
      adFreeDailyClaimUtc: (json['adFreeDailyClaimUtc'] as String?) ?? '',
      scrollWellUtcDay: (json['scrollWellUtcDay'] as String?) ?? '',
      scrollWellBonusClaims:
          ((json['scrollWellBonusClaims'] as num?)?.toInt() ?? 0).clamp(0, 3),
      questRerollUtcDay: (json['questRerollUtcDay'] as String?) ?? '',
      questRerollsToday: ((json['questRerollsToday'] as num?)?.toInt() ?? 0)
          .clamp(0, 2),
      stashGoldBuys: ((json['stashGoldBuys'] as num?)?.toInt() ?? 0).clamp(
        0,
        2,
      ),
      stashCinderBuys: ((json['stashCinderBuys'] as num?)?.toInt() ?? 0).clamp(
        0,
        1,
      ),
      petErrandStockUtcDay: (json['petErrandStockUtcDay'] as String?) ?? '',
      petErrandStockRemaining:
          ((json['petErrandStockRemaining'] as num?)?.toInt() ?? 3).clamp(0, 5),
      petShipmentBonus: ((json['petShipmentBonus'] as num?)?.toInt() ?? 0)
          .clamp(0, 2),
      farmIntensity: switch ((json['farmIntensity'] as num?)?.toInt() ?? 1) {
        2 => 2,
        4 => 4,
        _ => 1,
      },
      farmTryUsesLeft: ((json['farmTryUsesLeft'] as num?)?.toInt() ?? 2).clamp(
        0,
        9,
      ),
      shopOfferStartedMs: _nonNegativeMs(json['shopOfferStartedMs']),
      cinderPouchDoubled: (json['cinderPouchDoubled'] as bool?) ?? false,
      paidSeasonPass: (json['paidSeasonPass'] as bool?) ?? false,
      adFree: (json['adFree'] as bool?) ?? false,
      roi2: Roi2Persist.fromJson(
        json['roi2'],
        adFree: (json['adFree'] as bool?) ?? false,
      ),
      rewardedWatchCount: ((json['rewardedWatchCount'] as num?)?.toInt() ?? 0)
          .clamp(0, 9999),
      adFreeNudgeShown: (json['adFreeNudgeShown'] as bool?) ?? false,
      campAdUtc: json['campAdUtc'] as String? ?? '',
      campAdClaims: ((json['campAdClaims'] as num?)?.toInt() ?? 0).clamp(0, 9),
      extraTicketAdsUtc: (json['extraTicketAdsUtc'] as String?) ?? '',
      extraTicketAdsToday:
          ((json['extraTicketAdsToday'] as num?)?.toInt() ?? 0).clamp(0, 99),
      wispUnlocked: (json['wispUnlocked'] as bool?) ?? false,
      wispGiftUtcDay: (json['wispGiftUtcDay'] as String?) ?? '',
      wispGiftClaimsToday: ((json['wispGiftClaimsToday'] as num?)?.toInt() ?? 0)
          .clamp(0, 99),
      wispNextSpawnMs: (json['wispNextSpawnMs'] as num?)?.toInt() ?? 0,
      wispPendingWatchGold:
          ((json['wispPendingWatchGold'] as num?)?.toInt() ?? 0).clamp(
            0,
            999999999,
          ),
      wispPendingKeepGold: ((json['wispPendingKeepGold'] as num?)?.toInt() ?? 0)
          .clamp(0, 999999999),
      wispBossHold: (json['wispBossHold'] as bool?) ?? false,
      shopStarterClaimed: (json['shopStarterClaimed'] as bool?) ?? false,
      shopBagBonusSlots: ((json['shopBagBonusSlots'] as num?)?.toInt() ?? 0)
          .clamp(0, 20),
      shopPermScrolls: ((json['shopPermScrolls'] as num?)?.toInt() ?? 0).clamp(
        0,
        127,
      ),
      shopLongAway: (json['shopLongAway'] as bool?) ?? false,
      grantedShopPurchaseIds: _shopPurchaseIds(json['grantedShopPurchaseIds']),
      redeemedCoupons:
          (json['redeemedCoupons'] as List<dynamic>?)?.cast<String>() ??
          const [],
      monthPassKey: (json['monthPassKey'] as String?) ?? '',
      monthlyBestTimedKey: ((json['monthlyBestTimedKey'] as num?)?.toInt() ?? 0)
          .clamp(0, kEndlessLadderBound),
      monthlyBestGrTier: ((json['monthlyBestGrTier'] as num?)?.toInt() ?? 0)
          .clamp(0, kEndlessLadderBound),
      claimedMonthGoals:
          (json['claimedMonthGoals'] as List<dynamic>?)?.cast<String>() ??
          const [],
      challengeBestBossRushKey:
          ((json['challengeBestBossRushKey'] as num?)?.toInt() ?? 0).clamp(
            0,
            kEndlessLadderBound,
          ),
      challengeBestNoFlaskKey:
          ((json['challengeBestNoFlaskKey'] as num?)?.toInt() ?? 0).clamp(
            0,
            kEndlessLadderBound,
          ),
      challengeBestTinyKey:
          ((json['challengeBestTinyKey'] as num?)?.toInt() ?? 0).clamp(
            0,
            kEndlessLadderBound,
          ),
      worldBossWeekKey: (json['worldBossWeekKey'] as String?) ?? '',
      worldBossTickets: ((json['worldBossTickets'] as num?)?.toInt() ?? 3)
          .clamp(0, 3),
      worldBossClearedWeek: (json['worldBossClearedWeek'] as bool?) ?? false,
      constellationNodes:
          (json['constellationNodes'] as List<dynamic>?)?.cast<String>() ??
          const [],
      constellationPointsEarned:
          (json['constellationPointsEarned'] as num?)?.toInt() ??
          (json['constellationPointsSpent'] as num?)?.toInt() ??
          0,
      constellationPointsSpent:
          (json['constellationPointsSpent'] as num?)?.toInt() ?? 0,
      constellationStarterGranted:
          (json['constellationStarterGranted'] as bool?) ??
          (json['constellationPointsEarned'] != null),
      paragonPointsEarned:
          (json['paragonPointsEarned'] as num?)?.toInt() ?? 0,
      paragonGold: (json['paragonGold'] as num?)?.toInt() ?? 0,
      paragonEssence: (json['paragonEssence'] as num?)?.toInt() ?? 0,
      apexTrialMonthKey: (json['apexTrialMonthKey'] as String?) ?? '',
      apexTrialCleared: (json['apexTrialCleared'] as bool?) ?? false,
      godHandSmashCount: (json['godHandSmashCount'] as num?)?.toInt() ?? 0,
      claimedGodHandMastery:
          (json['claimedGodHandMastery'] as List<dynamic>?)?.cast<String>() ??
          const [],
      rosterExhibition: (json['rosterExhibition'] as bool?) ?? false,
      freshPrestige: (json['freshPrestige'] as bool?) ?? false,
      funnelInstallMs: (json['funnelInstallMs'] as num?)?.toInt() ?? 0,
      funnelLogged:
          (json['funnelLogged'] as List<dynamic>?)?.cast<String>() ??
          const <String>[],
      notifyOptIn: (json['notifyOptIn'] as bool?) ?? false,
      notifyPrompted: (json['notifyPrompted'] as bool?) ?? false,
      notifyPingMs:
          (json['notifyPingMs'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const <int>[],
      reviewPrompted: (json['reviewPrompted'] as bool?) ?? false,
      reviewAskCount: (json['reviewAskCount'] as num?)?.toInt() ?? 0,
      reviewSnoozeUntilMs: (json['reviewSnoozeUntilMs'] as num?)?.toInt() ?? 0,
      sessionCount: (json['sessionCount'] as num?)?.toInt() ?? 0,
      dungeonEnterCount: (json['dungeonEnterCount'] as num?)?.toInt() ?? 0,
      awayFightTipSeen: (json['awayFightTipSeen'] as bool?) ?? false,
      awayPromiseUtc: json['awayPromiseUtc'] as String? ?? '',
      friendCode: _friendCode(json['friendCode'] as String?),
      friendClaimsPaid: ((json['friendClaimsPaid'] as num?)?.toInt() ?? 0)
          .clamp(0, 30),
      friendInviteUsed: _friendCode(json['friendInviteUsed'] as String?),
      friendReferrerChecked: (json['friendReferrerChecked'] as bool?) ?? false,
      friendReferrerTries: ((json['friendReferrerTries'] as num?)?.toInt() ?? 0)
          .clamp(0, 30),
      petErrandPetId: json['petErrandPetId'] as String? ?? '',
      petErrandEndsMs: (json['petErrandEndsMs'] as num?)?.toInt() ?? 0,
      petErrandHours: (json['petErrandHours'] as num?)?.toInt() ?? 0,
      petErrandGold: (json['petErrandGold'] as num?)?.toInt() ?? 0,
      petErrandEssence: (json['petErrandEssence'] as num?)?.toInt() ?? 0,
      petErrandEmbers: (json['petErrandEmbers'] as num?)?.toInt() ?? 0,
      comebackTier: (json['comebackTier'] as num?)?.toInt() ?? 0,
      reinstallPouchDue: json['reinstallPouchDue'] as bool? ?? false,
      reinstallPouchClaimed: json['reinstallPouchClaimed'] as bool? ?? false,
    );
  }

  /// Same alphabet and length as FriendReferral codes. Cap is 30 friends.
  static final RegExp _friendCodeRe = RegExp(
    r'^[ABCDEFGHJKLMNPQRSTUVWXYZ23456789]{8}$',
  );

  static String _friendCode(String? raw) {
    final n = (raw ?? '').toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    if (!_friendCodeRe.hasMatch(n)) return '';
    return n;
  }

  /// Old saves only had [adBoostUntilMs] (bundled ×2 gold + ATK). Copy into
  /// split timers when the new fields are absent / zero.
  static ({int atk, int gold, int legacy}) _migrateLegacyAdBoost(
    Map<String, dynamic> json,
  ) {
    final legacy = (json['adBoostUntilMs'] as num?)?.toInt() ?? 0;
    var atk = (json['adAtkUntilMs'] as num?)?.toInt() ?? 0;
    var gold = (json['adGoldUntilMs'] as num?)?.toInt() ?? 0;
    final hasSplitKeys =
        json.containsKey('adAtkUntilMs') || json.containsKey('adGoldUntilMs');
    if (!hasSplitKeys && legacy > 0 && atk == 0 && gold == 0) {
      atk = legacy;
      gold = legacy;
    }
    return (atk: atk, gold: gold, legacy: legacy);
  }
}

/// Retired player title. The list key stays `titles`.
String _retiredTitle(String raw) =>
    raw == 'Infinity Bound' ? 'Spirebound' : raw;

/// Epoch milliseconds. Missing or negative becomes 0.
///
/// Do not cap this near 999999999999. That instant is September 2001, so every
/// modern SHOP-window stamp was rewritten into the past on load and the 24h
/// offer looked already finished.
int _nonNegativeMs(Object? raw) {
  final n = (raw as num?)?.toInt() ?? 0;
  return n < 0 ? 0 : n;
}

/// Play purchase ids already granted. Missing or junk → empty.
/// Every id is kept. Dropping the oldest let a later load grant that
/// purchase again. The field stays a list of strings.
List<String> _shopPurchaseIds(Object? raw) {
  if (raw is! List) return const [];
  final ids = <String>[];
  for (final item in raw) {
    if (item is! String) continue;
    final id = item.trim();
    if (id.isEmpty || ids.contains(id)) continue;
    ids.add(id);
  }
  return ids;
}
