import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/dungeon_def.dart';
import '../models/dungeon_mode.dart';
import '../models/dungeon_room.dart';
import '../models/enemy.dart';
import '../models/stats.dart';
import '../models/gear_loadout.dart';
import '../models/hero.dart';
import '../models/hero_spec.dart';
import '../models/loot.dart';
import '../models/market_listing.dart';
import '../models/meta_depth.dart';
import '../models/mission.dart';
import '../models/pet.dart';
import 'ad_boost.dart';
import 'cinder_wallet.dart';
import 'day_clock.dart';
import 'day_migrate.dart';
import 'scroll_well.dart';
import 'ad_offer.dart';
import 'relic_ids.dart';
import 'relics.dart';
import 'dungeon_generator.dart';
import 'economy_service.dart';
import 'blessing_constellation.dart';
import 'paragon.dart';
import 'crash_report.dart';
import 'game_state.dart';
import 'tutorial_progress.dart';
import 'save_needs_update.dart';
import 'gauntlet_pact.dart';
import 'gauntlet_trophies.dart';
import 'check_in.dart';
import 'return_week.dart';
import 'comeback_chest.dart';
import 'keystone.dart';
import 'logic_notices.dart';
import 'rift.dart';
import 'greater_rift.dart';
import 'rift_progress.dart';
import 'apex_forge.dart';
import 'encounter_factory.dart';
import 'equipment_factory.dart';
import 'market_service.dart';
import 'market_listings_service.dart';
import 'gear/gear_cleanup.dart';
import 'gear_service.dart';
import 'mission_board.dart';
import 'month_pass.dart';
import 'loot_pipeline.dart';
import 'offline_progress.dart';
import 'pet_service.dart';
import 'pet_errand_stock.dart';
import 'run_stash_shop.dart';
import 'shop_hub_offer.dart';
import 'farm_intensity.dart';
import 'starter_gear.dart';
import 'local_season.dart';
import 'meta_systems.dart';
import 'play_games_bridge.dart';
import 'play_games_scores.dart';
import 'wipe_advice.dart';
import 'party_name_filter.dart';
import 'party_role_slots.dart';
import 'ashen_crown.dart';
import 'party_power.dart';

part 'game_logic_ascend.dart';
part 'game_logic_endgame.dart';
part 'game_logic_ladders.dart';
part 'game_logic_meta_season.dart';
part 'game_logic_forge.dart';
part 'game_logic_party.dart';
part 'game_logic_dungeon.dart';

class GameLogic {
  /// Injectable randomness for enemy targeting (seed in tests).
  static Random random = Random();

  /// Test-only clock. Production leaves this null, so callers use [DateTime.now].
  @visibleForTesting
  static DateTime? debugNow;

  static DateTime _clock([DateTime? now]) => now ?? debugNow ?? DateTime.now();

  static const String warBannerRelic = RelicIds.warBanner;
  static const String godHandFocusRelic = RelicIds.godHandFocus;
  static const String chamberLuckRelic = RelicIds.chamberLuck;
  static const String ironWillRelic = RelicIds.ironWill;
  static List<String> get relicOrder => [
    for (final def in RelicCatalog.all) def.id,
  ];
  static const Map<LootRarity, String> rarityNames = <LootRarity, String>{
    LootRarity.common: 'Common',
    LootRarity.uncommon: 'Uncommon',
    LootRarity.rare: 'Rare',
    LootRarity.epic: 'Epic',
    LootRarity.legendary: 'Legendary',
  };
  static Map<String, String> get relicNames => <String, String>{
    for (final def in RelicCatalog.all) def.id: def.name,
  };

  static String relicPerTierPayout(String relicId) =>
      RelicCatalog.byId(relicId)?.payoutAt(1) ?? '';

  static String relicOwnedPayout(GameState state, String relicId) {
    final def = RelicCatalog.byId(relicId);
    if (def == null) return '';
    return def.payoutAt(state.relicTierOf(relicId));
  }

  static const int starterPartySize = 3;

  static GameState createInitialState({
    DateTime? now,
    List<HeroSpecId>? partySpecs,
    String? partyName,
    HeroRace partyRace = HeroRace.human,
    List<HeroRace>? partyRaces,
    List<HeroSex>? partySexes,
  }) {
    final timestamp = now ?? DateTime.now();
    final layoutSeed = newLayoutSeed();
    final floor = DungeonGenerator.generateFloor(
      1,
      ascensionLevel: 0,
      dungeonId: 'sandy',
      layoutSeed: layoutSeed,
    );
    final firstRoom = floor.first;
    final specs = _normalizeStarterSpecs(partySpecs);
    final races = _normalizeStarterRaces(partyRaces, specs.length, partyRace);
    final sexes = _normalizeStarterSexes(partySexes, specs);
    final roster = <PartyHero>[
      for (var i = 0; i < specs.length; i++)
        PartyHero.starting(
          name: HeroSpecs.def(specs[i]).defaultName,
          specId: specs[i],
          stats: PartyHero.startingStatsForSpec(specs[i]),
          equipped: StarterGear.forSpec(specs[i]),
          race: races[i],
          sex: sexes[i],
        ),
    ];
    var state = GameState(
      heroRoster: roster,
      activeHeroIds: PartyRoleSlots.idsFromHeroesInRoleOrder(roster, 4),
      partyName:
          PartyNameFilter.sanitize(partyName ?? '') ??
          PartyNameFilter.defaultName,
      enemies: createEnemyGroup(firstRoom, dungeonId: 'sandy'),
      gold: 0,
      lifetimeGoldEarned: 0,
      essence: 0,
      bossVictories: 0,
      lastUpdated: timestamp,
      offlineSecondsRecovered: 0,
      attackBonus: 0,
      defenseBonus: 0,
      vitalityBonus: 0,
      moveSpeedBonus: 0,
      attackSpeedBonus: 0,
      critBonus: 0,
      masteryBonus: 0,
      recentLoot: <LootDrop>[],
      unlockedRelics: <String>[],
      currentRoom: firstRoom,
      dungeonFloor: floor,
      ascensionLevel: 0,
      equipped: const <EquipmentSlot, EquipmentItem>{},
      missions: createMissionBoard(ascensionLevel: 0),
      gearStash: const <EquipmentItem>[],
      dungeonMode: DungeonMode.push,
      highestFloorCleared: 0,
      highestDungeonCleared: -1,
      activePet: null,
      ownedPets: const <Pet>[],
      sanctuaryGoldLevel: 0,
      sanctuaryPowerLevel: 0,
      sanctuaryVitalityLevel: 0,
      sanctuaryDefenseLevel: 0,
      metaDepth: MetaDepthState(
        unlockedSpecs: [for (final s in specs) s.name],
        dailyQuestDate: MetaSystems.dailyDateKey(
          (now ?? DateTime.now()).toUtc(),
        ),
      ),
      inDungeon: false,
      dungeonId: 'sandy',
      soulboundFragments: 0,
      godHandLevel: 0,
      layoutSeed: layoutSeed,
      autoSellMaxPower: 0,
    );
    return state.copyWith(
      heroes: state.heroes
          .map((h) => h.copyWith(currentHp: state.effectiveHeroMaxHp(h)))
          .toList(),
      // Fresh saves already know this build — What's New is for upgrades.
      seenChangelogVersion: MetaSystems.currentVersion,
    );
  }

  static List<HeroSpecId> _normalizeStarterSpecs(List<HeroSpecId>? partySpecs) {
    final defaults = List<HeroSpecId>.from(HeroSpecs.starterUnlocked);
    final seen = <HeroSpecId>{};
    final picked = <HeroSpecId>[];
    if (partySpecs != null) {
      for (final id in partySpecs) {
        if (!seen.add(id)) continue;
        picked.add(id);
        if (picked.length >= starterPartySize) break;
      }
    }
    for (final id in defaults) {
      if (picked.length >= starterPartySize) break;
      if (seen.add(id)) picked.add(id);
    }
    final byRole = <PartyRoleBucket, HeroSpecId>{};
    for (final id in picked) {
      byRole.putIfAbsent(HeroSpecs.partyRole(id), () => id);
    }
    for (final id in defaults) {
      final role = HeroSpecs.partyRole(id);
      byRole.putIfAbsent(role, () => id);
    }
    return [
      byRole[PartyRoleBucket.tank] ?? defaults[0],
      byRole[PartyRoleBucket.healer] ?? defaults[1],
      byRole[PartyRoleBucket.dps] ?? defaults[2],
    ];
  }

  /// Parallel LOOK races for New Game. Pads / truncates to [count].
  static List<HeroRace> _normalizeStarterRaces(
    List<HeroRace>? partyRaces,
    int count,
    HeroRace fallback,
  ) {
    if (count <= 0) return const [];
    if (partyRaces == null || partyRaces.isEmpty) {
      return List<HeroRace>.filled(count, fallback);
    }
    final out = <HeroRace>[
      for (var i = 0; i < count; i++)
        i < partyRaces.length ? partyRaces[i] : fallback,
    ];
    return out;
  }

  /// Parallel sexes for New Game. A missing entry keeps the kit default
  /// (healer female, every other family male).
  static List<HeroSex?> _normalizeStarterSexes(
    List<HeroSex>? partySexes,
    List<HeroSpecId> specs,
  ) {
    return [
      for (var i = 0; i < specs.length; i++)
        partySexes != null && i < partySexes.length ? partySexes[i] : null,
    ];
  }

  /// New Game path: only [HeroSpecs.starterUnlocked] may be chosen.
  static List<HeroSpecId> normalizeNewGameParty(List<HeroSpecId> partySpecs) {
    final allowed = HeroSpecs.starterUnlocked.toSet();
    final seen = <HeroSpecId>{};
    final out = <HeroSpecId>[];
    for (final id in partySpecs) {
      if (!allowed.contains(id)) continue;
      if (!seen.add(id)) continue;
      out.add(id);
      if (out.length >= starterPartySize) break;
    }
    for (final id in HeroSpecs.starterUnlocked) {
      if (out.length >= starterPartySize) break;
      if (seen.add(id)) out.add(id);
    }
    return out;
  }

  static int newLayoutSeed() => random.nextInt(0x3fffffff);

  /// KEY / Rift / GR feed map + pack size. AL is applied in [DungeonGenerator].
  static int layoutKeyLevel(GameState state) {
    if (state.inGauntlet) return 0;
    if (state.inRift) return state.riftTier.clamp(0, 20);
    if (state.inGreaterRift) return state.grTier.clamp(0, 20);
    if (state.keystoneRunActive) {
      return state.keystoneRunLevel.clamp(0, 20);
    }
    return state.hardmodeLevel.clamp(0, 20);
  }

  /// Rift and GR kill quotas count bodies, so they keep one body per slot.
  static bool layoutCrowded(GameState state) =>
      !state.inRift && !state.inGreaterRift;

  /// AL gear skip per level — blunted by loot-find / HM / elite-boss relief.
  static const double ascensionDropPenalty = 0.10;

  static Map<String, String> get dungeonNames => {
    for (final d in DungeonCatalog.all) d.id: d.name,
  };

  /// First kill sits on the next floor after the gold, so one sitting can
  /// reach it. Later climbs use [DungeonGenerator.bossFloorFor] (5 + AL).
  static const int firstBossFloor = 2;

  static bool firstBossPending(GameState state) =>
      state.ascensionLevel <= 0 &&
      state.bossVictories <= 0 &&
      state.metaDepth.lifetimeBossKills <= 0;

  static int bossFloorFor(GameState state) => firstBossPending(state)
      ? firstBossFloor
      : DungeonGenerator.bossFloorFor(state.ascensionLevel);

  /// Zone pushes pass this so floor 2 is the boss only while [firstBossPending].
  /// Gauntlet and rifts keep their own boss cadence.
  static int? pushBossFloor(GameState state) {
    if (state.inGauntlet || state.inAnyRiftMode) return null;
    return bossFloorFor(state);
  }

  static GameState enterDungeon(
    GameState state, {
    String dungeonId = 'sandy',
  }) => _gameLogicEnterDungeon(state, dungeonId: dungeonId);

  /// Advances keystone timer (live ticks or offline). Stops after resolve.
  static GameState advanceKeystoneTimer(GameState state, int deltaMs) =>
      _gameLogicAdvanceKeystoneTimer(state, deltaMs);

  static GameState leaveDungeon(GameState state) =>
      _gameLogicLeaveDungeon(state);

  /// Leave dungeon/Gauntlet and restore party HP (wipe / hub exit).
  static GameState exitToHubHealed(GameState state) =>
      _gameLogicExitToHubHealed(state);

  /// Hard Ascend cap (Blessing / kit roadmap). Endgame content uses
  /// [endgameUnlocked] (party at [maxHeroLevel]), not this AL gate.
  static const int maxAscensionLevel = 20;

  /// Hero level hard cap — XP stops here; endgame unlocks when the
  /// active party is fully capped.
  static const int maxHeroLevel = 100;

  static bool isMaxAscension(GameState state) =>
      state.ascensionLevel >= maxAscensionLevel;

  /// Active party every hero at [maxHeroLevel].
  static bool partyAtMaxLevel(GameState state) {
    if (state.heroes.isEmpty) return false;
    for (final h in state.heroes) {
      if (h.level < maxHeroLevel) return false;
    }
    return true;
  }

  /// Mean level of the active party (zone unlock / softcap helpers).
  static int partyMeanLevel(GameState state) {
    if (state.heroes.isEmpty) return 1;
    final sum = state.heroes.fold<int>(0, (s, h) => s + h.level);
    return max(1, sum ~/ state.heroes.length);
  }

  /// Extra enemy HP/ATK when the party outscales the cave (#64 soft floor).
  /// Skips KEY / Gauntlet / Rift so endgame ladders stay honest.
  static double overgearThreatScale(GameState state) {
    if (state.inGauntlet ||
        state.inRift ||
        state.inGreaterRift ||
        state.keystoneRunActive ||
        state.inWorldBoss) {
      return 1.0;
    }
    final party = partyMeanLevel(state);
    final unlock = DungeonCatalog.unlockHeroLevel(
      DungeonCatalog.byId(state.dungeonId),
    );
    final levelGap = party - unlock;
    final gp = EncounterFactory.partyGearPressure(state);
    var scale = 1.0;
    if (levelGap >= 15) {
      scale = max(scale, 1.0 + (levelGap - 15) * 0.04);
    }
    if (gp >= 1.7) {
      scale = max(scale, 1.0 + (gp - 1.7) * 0.45);
    }
    return scale.clamp(1.0, 1.7);
  }

  /// Endgame modes unlock when every active hero is [maxHeroLevel] — not AL20 alone.
  /// Includes KEY jargon, Gauntlet, Rifts, Greater Rifts, and Ashen Crown.
  static bool endgameUnlocked(GameState state) => partyAtMaxLevel(state);

  static bool canEnterGauntlet(GameState state) =>
      endgameUnlocked(state) && !state.inDungeon;

  /// WARD for first clear; later the Spire trophy row with the fewest cells.
  static GauntletPact recommendedGauntletPact(GameState state) {
    if (state.metaDepth.gauntletBestFloor <= 0) return GauntletPact.ward;
    GauntletPact pick = GauntletPact.might;
    var minOwned = 999;
    for (final pact in GauntletPact.values) {
      final owned = GauntletTrophies.squeezesFor(
        pact,
      ).where((s) => GauntletTrophies.owned(state, pact, s)).length;
      if (owned < minOwned) {
        minOwned = owned;
        pick = pact;
      }
    }
    return pick;
  }

  static int recommendedRiftTier(GameState state) => Rift.pickerStart(
    preferred: state.metaDepth.riftPreferredTier,
    bestCleared: state.metaDepth.riftBestTier,
  );

  static int recommendedGreaterRiftTier(GameState state) =>
      GreaterRift.pickerStart(
        preferred: state.metaDepth.grPreferredTier,
        bestCleared: state.metaDepth.grBestTier,
      );

  static GameState claimMonthPass(GameState state, {DateTime? now}) =>
      _claimMonthPass(state, now: now);

  static GameState enterAshenCrown(
    GameState state, {
    bool practice = false,
    DateTime? now,
  }) => _enterAshenCrown(state, practice: practice, now: now);

  static GameState startApexTrial(GameState state) => _startApexTrial(state);

  static int partyPowerScore(GameState state) => PartyPower.score(state);

  /// Escalating threat: +10% enemy stats per floor beyond 1.
  static double gauntletThreatMul(int floor) => _gauntletThreatMul(floor);

  /// Escalating gold: +8% per floor beyond 1, plus prestige Spire Purse.
  static double gauntletGoldMul(int floor, {int prestigeBonusLevel = 0}) =>
      _gauntletGoldMul(floor, prestigeBonusLevel: prestigeBonusLevel);

  static int gauntletEssenceForFloor(int floor, {required bool boss}) =>
      _gauntletEssenceForFloor(floor, boss: boss);

  /// Updates best floor after a gauntlet attempt ends (wipe / leave).
  static GameState recordGauntletRun(
    GameState state, {
    required int reachedFloor,
  }) => _recordGauntletRun(state, reachedFloor: reachedFloor);

  /// Endless Spire climb at party Lv100 — Crystal Spire art, boss every 5
  /// floors. Wipe or leave returns to hub. Not a 16th PATH zone.
  static const int gauntletBossEvery = 5;

  static GameState enterGauntlet(GameState state, {GauntletPact? pact}) =>
      _enterGauntlet(state, pact: pact);

  static bool canEnterRift(GameState state) =>
      endgameUnlocked(state) && !state.inDungeon;

  /// Nephalem-style farm Rift — Stormwake, progress→Guardian, loot mid-run.
  static GameState enterRift(GameState state, {int? tier}) =>
      _enterRift(state, tier: tier);

  static GameState setRiftPreferredTier(GameState state, int tier) =>
      _setRiftPreferredTier(state, tier);

  /// Elapsed display clock (Farm has no timer fail).
  static GameState advanceRiftTimer(GameState state, int deltaMs) =>
      _advanceRiftTimer(state, deltaMs);

  static GameState noteRiftKills(GameState state, int kills) =>
      _noteRiftKills(state, kills);

  /// Spawn Guardian at 100% progress when needed.
  static GameState maybeActivateRiftGuardian(GameState state) =>
      _maybeActivateRiftGuardian(state);

  /// Success when Guardian is down; Farm never fails on timer.
  static GameState? tryResolveRift(GameState state) => _tryResolveRift(state);

  static bool canEnterGreaterRift(GameState state) =>
      endgameUnlocked(state) && !state.inDungeon;

  /// Greater-style ranked Rift — progress→Guardian under par, no mid-run gear.
  static GameState enterGreaterRift(GameState state, {int? tier}) =>
      _enterGreaterRift(state, tier: tier);

  static GameState setGrPreferredTier(GameState state, int tier) =>
      _setGrPreferredTier(state, tier);

  static GameState advanceGreaterRiftTimer(GameState state, int deltaMs) =>
      _advanceGreaterRiftTimer(state, deltaMs);

  static GameState noteGreaterRiftKills(GameState state, int kills) =>
      _noteGreaterRiftKills(state, kills);

  static GameState maybeActivateGreaterRiftGuardian(GameState state) =>
      _maybeActivateGreaterRiftGuardian(state);

  static GameState? tryResolveGreaterRift(GameState state, {DateTime? now}) =>
      _tryResolveGreaterRift(state, now: now);

  static int godHandUpgradeCost(int level) => 10 + level * 8;

  static GameState upgradeGodHand(GameState state) {
    final cost = godHandUpgradeCost(state.godHandLevel);
    if (state.essence < cost) {
      return state;
    }
    return MetaSystems.evaluateAchievements(
      state.copyWith(
        essence: state.essence - cost,
        godHandLevel: state.godHandLevel + 1,
        lastUpdated: DateTime.now(),
      ),
    );
  }

  static const Map<String, String> sanctuaryNames = <String, String>{
    'gold': 'Gold Find',
    'power': 'Attack',
    'vitality': 'Health (STA)',
    'defense': 'Defense (DEF)',
    'xp': 'XP Well',
  };

  static int sanctuaryCost(int level) => 15 + (level * 12);

  static const List<String> sanctuaryTrackOrder = [
    'gold',
    'power',
    'vitality',
    'defense',
    'xp',
  ];

  static int sanctuaryTrackLevel(GameState state, String track) =>
      switch (track) {
        'gold' => state.sanctuaryGoldLevel,
        'power' => state.sanctuaryPowerLevel,
        'vitality' => state.sanctuaryVitalityLevel,
        'defense' => state.sanctuaryDefenseLevel,
        'xp' => state.metaDepth.sanctuaryXpLevel,
        _ => 0,
      };

  /// Lowest-level CAMP track — same pick as cheapest next essence cost.
  static String recommendedSanctuaryTrack(GameState state) {
    var pick = sanctuaryTrackOrder.first;
    var pickLevel = sanctuaryTrackLevel(state, pick);
    for (final track in sanctuaryTrackOrder) {
      final level = sanctuaryTrackLevel(state, track);
      if (level < pickLevel) {
        pickLevel = level;
        pick = track;
      }
    }
    return pick;
  }

  /// Cheapest next CAMP click. Daily Vault pays at least this so a claim
  /// still buys one upgrade after the tracks get expensive.
  static int cheapestSanctuaryNextCost(GameState state) {
    final levels = <int>[
      state.sanctuaryGoldLevel,
      state.sanctuaryPowerLevel,
      state.sanctuaryVitalityLevel,
      state.sanctuaryDefenseLevel,
      state.metaDepth.sanctuaryXpLevel,
    ];
    var cheapest = levels.first;
    for (final level in levels) {
      if (level < cheapest) cheapest = level;
    }
    return sanctuaryCost(cheapest);
  }

  /// Essence from a PUSH floor. Farm and Gauntlet stay 0 so gold AFK cannot
  /// print unbounded CAMP/KEEP power. Boss pays more than a trash floor.
  static int pushClearEssence({required bool boss}) => boss ? 2 : 1;

  /// Forever bonus added per prestige stack already on a save (does not soft-cap).
  static int sanctuaryPrestigeKeepAmount(String track) => switch (track) {
    'gold' => 3,
    'xp' => 2,
    'power' => sanctuaryPowerPerLevel,
    'vitality' => sanctuaryVitalityPerLevel,
    'defense' => sanctuaryDefensePerLevel,
    _ => 0,
  };

  /// Softcapped track bonus only (no prestige). Used for "next level" labels.
  static int sanctuaryTrackBonusAt(String track, int level) {
    return switch (track) {
      'gold' => GameState.softForgePercent(
        level * sanctuaryGoldPctPerLevel,
        softAt: sanctuaryGoldSoftAt,
      ).round(),
      'power' => GameState.softForgePercent(
        level * sanctuaryPowerPerLevel,
        softAt: sanctuaryPowerSoftAt,
      ).round(),
      'vitality' => GameState.softForgePercent(
        level * sanctuaryVitalityPerLevel,
        softAt: sanctuaryVitalitySoftAt,
      ).round(),
      'xp' => GameState.softForgePercent(
        level * sanctuaryXpPctPerLevel,
        softAt: sanctuaryXpSoftAt,
      ).round(),
      'defense' => GameState.softForgePercent(
        level * sanctuaryDefensePerLevel,
        softAt: sanctuaryDefenseSoftAt,
      ).round(),
      _ => 0,
    };
  }

  static String sanctuaryBonusLabel(
    String track,
    int level, {
    int prestige = 0,
  }) {
    final soft = sanctuaryTrackBonusAt(track, level);
    final prestBonus = prestige * sanctuaryPrestigeKeepAmount(track);
    final total = soft + prestBonus;
    final unit = switch (track) {
      'gold' => '% gold find (hub + combat)',
      'power' => ' AP',
      'vitality' => ' STA',
      'defense' => ' Armor',
      'xp' => '% XP find',
      _ => '',
    };
    if (prestige > 0) {
      return '+$total$unit (Lv$level + P$prestige)';
    }
    return '+$total$unit';
  }

  static GameState upgradeSanctuary(GameState state, String track) {
    final level = switch (track) {
      'gold' => state.sanctuaryGoldLevel,
      'power' => state.sanctuaryPowerLevel,
      'vitality' => state.sanctuaryVitalityLevel,
      'defense' => state.sanctuaryDefenseLevel,
      'xp' => state.metaDepth.sanctuaryXpLevel,
      _ => -1,
    };
    if (level < 0) {
      return state;
    }
    final cost = sanctuaryCost(level);
    if (state.essence < cost) {
      return state;
    }
    var next = state.copyWith(essence: state.essence - cost);
    next = switch (track) {
      'gold' => next.copyWith(sanctuaryGoldLevel: level + 1),
      'power' => next.copyWith(sanctuaryPowerLevel: level + 1),
      'vitality' => next.copyWith(sanctuaryVitalityLevel: level + 1),
      'defense' => next.copyWith(sanctuaryDefenseLevel: level + 1),
      'xp' => next.copyWith(
        metaDepth: next.metaDepth.copyWith(sanctuaryXpLevel: level + 1),
      ),
      _ => state,
    };
    if (track == 'vitality') {
      next = next.copyWith(
        heroes: next.heroes
            .map(
              (hero) => hero.copyWith(
                currentHp: min(
                  next.effectiveHeroMaxHp(hero),
                  hero.currentHp + sanctuaryVitalityPerLevel,
                ),
              ),
            )
            .toList(),
      );
    }
    return MetaSystems.evaluateAchievements(
      next.copyWith(lastUpdated: DateTime.now()),
    );
  }

  /// Free CAMP levels from a rewarded ad, per local day.
  static const int campAdDailyCap = 5;

  static int campAdClaimsToday(GameState state, {DateTime? now}) {
    final day = AdBoost.utcDayKey(now, state.metaDepth.roi2);
    if (DayClock.isLaterDay(state.metaDepth.campAdUtc, day)) return 0;
    return state.metaDepth.campAdClaims;
  }

  /// One free level on the cheapest CAMP track. Does not spend essence.
  static GameState grantCampAdLevel(GameState state, {DateTime? now}) {
    final used = campAdClaimsToday(state, now: now);
    if (used >= campAdDailyCap) return state;
    final track = recommendedSanctuaryTrack(state);
    final level = sanctuaryTrackLevel(state, track);
    if (level < 0) return state;
    var next = switch (track) {
      'gold' => state.copyWith(sanctuaryGoldLevel: level + 1),
      'power' => state.copyWith(sanctuaryPowerLevel: level + 1),
      'vitality' => state.copyWith(sanctuaryVitalityLevel: level + 1),
      'defense' => state.copyWith(sanctuaryDefenseLevel: level + 1),
      'xp' => state.copyWith(
        metaDepth: state.metaDepth.copyWith(sanctuaryXpLevel: level + 1),
      ),
      _ => state,
    };
    if (identical(next, state)) return state;
    final depth = next.metaDepth.copyWith(
      campAdUtc: DayClock.laterDayKey(
        state.metaDepth.campAdUtc,
        AdBoost.utcDayKey(now, next.metaDepth.roi2),
      ),
      campAdClaims: used + 1,
    );
    return next.copyWith(metaDepth: depth);
  }

  /// How many consecutive [track] upgrades essence can afford (cap [maxLevels]).
  static int sanctuaryBulkAffordableLevels(
    GameState state,
    String track, {
    int maxLevels = 5,
  }) {
    var essence = state.essence;
    var level = switch (track) {
      'gold' => state.sanctuaryGoldLevel,
      'power' => state.sanctuaryPowerLevel,
      'vitality' => state.sanctuaryVitalityLevel,
      'defense' => state.sanctuaryDefenseLevel,
      'xp' => state.metaDepth.sanctuaryXpLevel,
      _ => -1,
    };
    if (level < 0) return 0;
    var count = 0;
    while (count < maxLevels) {
      final cost = sanctuaryCost(level);
      if (essence < cost) break;
      essence -= cost;
      level++;
      count++;
    }
    return count;
  }

  /// Total essence for [levels] consecutive upgrades from the track's current level.
  static int sanctuaryBulkCost(GameState state, String track, int levels) {
    var level = switch (track) {
      'gold' => state.sanctuaryGoldLevel,
      'power' => state.sanctuaryPowerLevel,
      'vitality' => state.sanctuaryVitalityLevel,
      'defense' => state.sanctuaryDefenseLevel,
      'xp' => state.metaDepth.sanctuaryXpLevel,
      _ => -1,
    };
    if (level < 0 || levels <= 0) return 0;
    var total = 0;
    for (var i = 0; i < levels; i++) {
      total += sanctuaryCost(level);
      level++;
    }
    return total;
  }

  /// Buy up to [maxLevels] sanctuary levels on one track while essence lasts.
  static GameState upgradeSanctuaryBulk(
    GameState state,
    String track, {
    int maxLevels = 5,
  }) {
    var next = state;
    for (var i = 0; i < maxLevels; i++) {
      final before = next;
      next = upgradeSanctuary(next, track);
      if (identical(next, before)) break;
    }
    return next;
  }

  static GameState setActiveTitle(GameState state, String title) {
    if (title.isEmpty) return state;
    if (!state.metaDepth.titles.contains(title)) return state;
    return state.copyWith(
      metaDepth: state.metaDepth.copyWith(activeTitle: title),
      lastUpdated: DateTime.now(),
    );
  }

  static GameState setDungeonMode(GameState state, DungeonMode mode) =>
      _gameLogicSetDungeonMode(state, mode);

  static bool canTravelToFloor(GameState state, int floorNumber) =>
      _gameLogicCanTravelToFloor(state, floorNumber);

  /// Jump to an unlocked floor wave (farm/push zone select).
  static GameState travelToFloor(GameState state, int floorNumber) =>
      _gameLogicTravelToFloor(state, floorNumber);

  /// Wipes on one new PUSH floor before the party farms the floor below.
  static const int pushWipesBeforeFarm = 2;

  /// Seconds the wipe card counts down before a normal cave retries.
  static const int wipeRetrySeconds = 3;

  /// Failed push: retreat to the highest cleared floor (or floor 1).
  /// Keeps PUSH mode so a caller can still choose to push.
  static GameState retreatFromFailedPush(GameState state) =>
      _gameLogicRetreatFromFailedPush(state);

  /// Offline wipe tally. Live wipes already go through [notePartyWipe].
  static GameState noteOfflineWipe(GameState state) =>
      _gameLogicNoteOfflineWipe(state);

  /// Keep fighting after a wipe.
  /// One miss on a new floor retries it. Two misses farm the floor below
  /// until that floor clears once, then PUSH returns to the missed floor.
  /// Gauntlet and rifts still end. Daily Run still restarts its floor.
  static GameState continueAfterWipe(GameState state) =>
      _gameLogicContinueAfterWipe(state);

  /// Bosses needed this run before Ascend unlocks.
  /// The button stays secondary until 2 bosses. Later Ascend levels ask
  /// for one more than the Ascend level when that is already above 2.
  static int bossesRequiredForAscension(int ascensionLevel) {
    final stepped = ascensionLevel + 1;
    return stepped < 2 ? 2 : stepped;
  }

  static bool canAscend(GameState state) =>
      !isMaxAscension(state) &&
      state.bossVictories >= bossesRequiredForAscension(state.ascensionLevel);

  /// Hub tracker: bosses this run until the next Ascend. Empty at the AL cap.
  static String ascendTrackLabel(GameState state) {
    if (isMaxAscension(state)) return '';
    final need = bossesRequiredForAscension(state.ascensionLevel);
    final have = state.bossVictories.clamp(0, need);
    if (have >= need) return 'Rebirth ready';
    return 'Rebirth $have/$need';
  }

  /// Hub / Ascend pick: NEXT frontier zone, else deepest unlocked.
  static String recommendedDungeonId(GameState state) {
    final mirror = LocalSeasonCatalog.mirrorZoneId(state);
    if (mirror != null) {
      final partyLv = partyMeanLevel(state);
      final highest = state.highestDungeonCleared;
      if (DungeonCatalog.isUnlocked(mirror, partyLv, highest)) {
        return mirror;
      }
    }
    final highest = state.highestDungeonCleared;
    final partyLv = partyMeanLevel(state);
    for (final d in DungeonCatalog.all) {
      final unlocked = DungeonCatalog.isUnlocked(d.id, partyLv, highest);
      final cleared = highest >= d.number;
      if (unlocked && !cleared && d.number == highest + 1) {
        return d.id;
      }
    }
    var bestId = DungeonCatalog.all.first.id;
    var bestNum = -1;
    for (final d in DungeonCatalog.all) {
      if (!DungeonCatalog.isUnlocked(d.id, partyLv, highest)) continue;
      if (d.number >= bestNum) {
        bestNum = d.number;
        bestId = d.id;
      }
    }
    return bestId;
  }

  /// Essence granted when ascending into [newLevel].
  ///
  /// The confirm dialog adds the milestone on top. AL1 shows 10, AL2 shows
  /// 30. From AL4 on, each shown reward is at least half again the last.
  static int ascendEssenceReward(int newLevel) =>
      _ascendEssenceStipend(newLevel);

  /// Flat ATK granted per Ascend Blessing stack (~2.5 forge ATK buys that keep).
  static const int ascendBlessingAtk = 5;

  /// Flat DEF granted per Ascend Blessing stack (percent armor needs chunks).
  static const int ascendBlessingDef = 20;

  /// Flat VIT granted per Ascend Blessing stack (HP, not gear STA ×10).
  static const int ascendBlessingVit = 60;

  /// Per-AL keep flats (same 1 ATK ≈ 4 DEF ≈ 12 HP as FORGE).
  static const int alAttackPerLevel = 1;
  static const int alDefensePerLevel = 4;
  static const int alVitalityPerLevel = 12;

  static const int relicMitigatePerTier = 8;
  static const int relicMaxTier = 6;

  /// Gold FORGE one-buy gains. Percent armor made +1 DEF / +6 HP a rounding
  /// error next to +2 ATK; CRIT was half of HASTE at the same gold.
  static const int forgeAttackGain = 2;
  static const int forgeDefenseGain = 8;
  static const int forgeVitalityGain = 24;
  static const int forgeMoveGain = 2;
  static const int forgeHasteGain = 2;
  static const int forgeCritGain = 2;
  static const int forgeMasteryGain = 4;

  /// Sheet knee after 40 buys. Raw track points still set the gold price.
  /// Combat reads [GameState.forgeAttackSheet] and the matching getters.
  static const double forgeAttackSoftAt = 80;
  static const double forgeDefenseSoftAt = 320;
  static const double forgeVitalitySoftAt = 960;
  static const double forgeMasterySoftAt = 160;

  /// CAMP (sanctuary) per-level gains. Same essence cost; Life Well HP must
  /// match War Altar ATK the way FORGE STA matches ATK.
  static const int sanctuaryGoldPctPerLevel = 5;
  static const int sanctuaryPowerPerLevel = 1;
  static const int sanctuaryVitalityPerLevel = 12;
  static const int sanctuaryXpPctPerLevel = 4;
  static const double sanctuaryPowerSoftAt = 40;
  static const double sanctuaryVitalitySoftAt = 480; // 40 levels × 12 HP
  static const double sanctuaryGoldSoftAt = 100;
  static const double sanctuaryXpSoftAt = 80;
  static const int sanctuaryDefensePerLevel = 4;
  static const double sanctuaryDefenseSoftAt = 160; // 40 levels × 4 DEF

  /// Gold-find percent granted per Ascend Blessing stack.
  static const int ascendBlessingGoldPct = 8;

  /// Optional POWERUPS: +[AdBoost.ticketsPerAd] Ad Ticket(s) from a finished ad.
  static GameState grantAdTicket(
    GameState state, {
    int count = AdBoost.ticketsPerAd,
  }) {
    if (count <= 0) return state;
    final next = (state.metaDepth.adTickets + count).clamp(0, 9999);
    if (next == state.metaDepth.adTickets) return state;
    return state.copyWith(metaDepth: state.metaDepth.copyWith(adTickets: next));
  }

  /// VIP: claim [AdBoost.adFreeDailyTickets] once per local day, no ad.
  static GameState claimAdFreeDailyTicket(GameState state, {DateTime? now}) {
    final clock = now ?? DateTime.now();
    if (!AdBoost.canClaimAdFreeDaily(state.metaDepth, now: clock)) {
      return state;
    }
    final day = AdBoost.utcDayKey(clock, state.metaDepth.roi2);
    final withTicket = grantAdTicket(state, count: AdBoost.adFreeDailyTickets);
    return withTicket.copyWith(
      metaDepth: withTicket.metaDepth.copyWith(adFreeDailyClaimUtc: day),
    );
  }

  /// SCROLLS Well: first daily bonus step is a free ticket (F2P only).
  static GameState claimScrollWellFree(GameState state, {DateTime? now}) {
    final clock = now ?? DateTime.now().toUtc();
    final md = ScrollWell.rollDay(state.metaDepth, now: clock);
    if (!ScrollWell.canClaimFree(md, now: clock)) return state;
    final day = AdBoost.utcDayKey(clock, state.metaDepth.roi2);
    final withTicket = grantAdTicket(state);
    final rolled = ScrollWell.rollDay(withTicket.metaDepth, now: clock);
    return withTicket.copyWith(
      metaDepth: rolled.copyWith(
        scrollWellUtcDay: day,
        scrollWellBonusClaims: 1,
      ),
      lastUpdated: DateTime.now(),
    );
  }

  /// SCROLLS Well: rewarded step 2 or 3 (+1 ticket).
  static GameState advanceScrollWellBonusAd(GameState state, {DateTime? now}) {
    final clock = now ?? DateTime.now().toUtc();
    final md = ScrollWell.rollDay(state.metaDepth, now: clock);
    if (!ScrollWell.canAdvanceWithAd(md, now: clock)) return state;
    final day = AdBoost.utcDayKey(clock, state.metaDepth.roi2);
    final nextClaims = (md.scrollWellBonusClaims + 1).clamp(
      0,
      ScrollWell.bonusSteps,
    );
    final withTicket = grantAdTicket(state);
    return withTicket.copyWith(
      metaDepth: withTicket.metaDepth.copyWith(
        scrollWellUtcDay: day,
        scrollWellBonusClaims: nextClaims,
      ),
      lastUpdated: DateTime.now(),
    );
  }

  /// One extra ticket ad after the daily well. Caps at [ScrollWell.extraAdCap].
  /// Wipe tickets stay on [grantAdTicket] and do not move this counter.
  static GameState grantExtraTicketAd(GameState state, {DateTime? now}) {
    final clock = now ?? DateTime.now().toUtc();
    if (!ScrollWell.canWatchExtraAd(state.metaDepth, now: clock)) return state;
    final used = ScrollWell.extraAdsToday(state.metaDepth, now: clock);
    final withTicket = grantAdTicket(state);
    if (withTicket.metaDepth.adTickets == state.metaDepth.adTickets) {
      return state;
    }
    return withTicket.copyWith(
      metaDepth: withTicket.metaDepth.copyWith(
        extraTicketAdsUtc: AdBoost.utcDayKey(clock, state.metaDepth.roi2),
        extraTicketAdsToday: used + 1,
      ),
      lastUpdated: DateTime.now(),
    );
  }

  /// Spend tickets on a POWERUPS catalog row.
  static GameState spendAdBuff(GameState state, AdBuffId id, {int? nowMs}) {
    final offer = AdBuffCatalog.byId(id);
    final md = state.metaDepth;
    if (md.adTickets < offer.ticketCost) return state;
    final now = nowMs ?? AdBoost.nowMs();
    var tickets = md.adTickets - offer.ticketCost;
    var atk = md.adAtkUntilMs;
    var gold = md.adGoldUntilMs;
    var xp = md.adXpUntilMs;
    var move = md.adMoveUntilMs;
    var loot = md.adLootUntilMs;
    var speed = md.adSpeedUntilMs;
    var offlinePending = md.adOfflineMulPending;
    var offlineExp = md.adOfflineMulExpiresMs;
    switch (id) {
      case AdBuffId.atk:
        if (AdBoost.atStackCap(atk, nowMs: now)) return state;
        atk = AdBoost.extendUntil(atk, offer.durationMs, nowMs: now);
      case AdBuffId.gold:
        if (AdBoost.atStackCap(gold, nowMs: now)) return state;
        gold = AdBoost.extendUntil(gold, offer.durationMs, nowMs: now);
      case AdBuffId.xp:
        if (AdBoost.atStackCap(xp, nowMs: now)) return state;
        xp = AdBoost.extendUntil(xp, offer.durationMs, nowMs: now);
      case AdBuffId.move:
        if (AdBoost.atStackCap(move, nowMs: now)) return state;
        move = AdBoost.extendUntil(move, offer.durationMs, nowMs: now);
      case AdBuffId.loot:
        if (AdBoost.atStackCap(loot, nowMs: now)) return state;
        loot = AdBoost.extendUntil(loot, offer.durationMs, nowMs: now);
      case AdBuffId.speed:
        if (AdBoost.atStackCap(speed, nowMs: now)) return state;
        speed = AdBoost.extendUntil(speed, offer.durationMs, nowMs: now);
      case AdBuffId.bundle:
        if (AdBoost.atStackCap(atk, nowMs: now) &&
            AdBoost.atStackCap(gold, nowMs: now)) {
          return state;
        }
        atk = AdBoost.extendUntil(atk, offer.durationMs, nowMs: now);
        gold = AdBoost.extendUntil(gold, offer.durationMs, nowMs: now);
      case AdBuffId.offline:
        offlinePending = true;
        offlineExp = now + offer.durationMs;
    }
    final legacy = atk > gold ? atk : gold;
    return state.copyWith(
      metaDepth: md.copyWith(
        adTickets: tickets,
        adAtkUntilMs: atk,
        adGoldUntilMs: gold,
        adXpUntilMs: xp,
        adMoveUntilMs: move,
        adLootUntilMs: loot,
        adSpeedUntilMs: speed,
        adOfflineMulPending: offlinePending,
        adOfflineMulExpiresMs: offlineExp,
        adBoostUntilMs: legacy,
      ),
    );
  }

  /// Extend Full Boost (both ATK + gold timers) by [hours]. Used by SHOP.
  static MetaDepthState grantFullBoostHours(
    MetaDepthState md,
    int hours, {
    int? nowMs,
  }) {
    if (hours <= 0) return md;
    final now = nowMs ?? AdBoost.nowMs();
    final add = hours * AdBoost.hourMs;
    final atk = AdBoost.extendUntil(md.adAtkUntilMs, add, nowMs: now);
    final gold = AdBoost.extendUntil(md.adGoldUntilMs, add, nowMs: now);
    final legacy = atk > gold ? atk : gold;
    return md.copyWith(
      adAtkUntilMs: atk,
      adGoldUntilMs: gold,
      adBoostUntilMs: legacy,
    );
  }

  /// Welcome Back watch: ×[AdOffer.welcomeMul] [baseGold] and [baseEssence]
  /// already credited, with a hub-gold floor on the gold.
  ///
  /// VIP grants this automatically. Plain Ad-free uses the same pile when
  /// the player taps the card (no ad). Forever Rest is already ×3.
  static GameState grantWelcomeBackWatchGold(
    GameState state,
    int baseGold, {
    int baseEssence = 0,
    bool allowAdFree = false,
    int? minutesAway,
  }) {
    if (baseGold <= 0 && baseEssence <= 0) return state;
    final md = state.metaDepth;
    if ((!allowAdFree && md.hasVipPerks) ||
        AdBoost.hasPerm(md, AdBoost.permRest)) {
      return state;
    }
    if (!showDailyChase(state)) return state;
    final extraGold = AdOffer.welcomeExtraGold(
      state,
      baseGold,
      minutesAway: minutesAway,
    );
    final extraEssence = AdOffer.welcomeExtraEssence(baseEssence);
    if (extraGold <= 0 && extraEssence <= 0) return state;
    return state.copyWith(
      gold: state.gold + extraGold,
      essence: state.essence + extraEssence,
      lifetimeGoldEarned: state.lifetimeGoldEarned + extraGold,
      lastUpdated: DateTime.now(),
    );
  }

  /// After offline gold credit: consume Away Bonus to multiply the gold gained.
  static GameState applyAwayBonusToOfflineGold(
    GameState before,
    GameState after, {
    int? nowMs,
  }) {
    if (!AdBoost.awayBonusReady(before.metaDepth, nowMs: nowMs)) {
      return after;
    }
    final gained = after.gold - before.gold;
    if (gained <= 0) return after;
    final extra = gained * (AdBoost.awayGoldMul - 1);
    final keepTicket = AdBoost.hasPerm(before.metaDepth, AdBoost.permRest);
    return after.copyWith(
      gold: after.gold + extra,
      lifetimeGoldEarned: after.lifetimeGoldEarned + extra,
      metaDepth: keepTicket
          ? after.metaDepth
          : after.metaDepth.copyWith(
              adOfflineMulPending: false,
              adOfflineMulExpiresMs: 0,
            ),
    );
  }

  /// Applies Ascension + Sanctuary + Blessing + gear + pet gold bonuses.
  static int applyGoldGain(GameState state, int baseGold) =>
      EconomyService.applyGoldGain(state, baseGold);

  /// Credit kill / God Hand gold immediately (survives wipe; matches floaters).
  /// Includes Gauntlet floor mul + [applyGoldGain] bonuses.
  static GameState creditCombatGold(GameState state, int baseGold) {
    if (baseGold <= 0) return state;
    final mul = state.inGauntlet
        ? gauntletGoldMul(
            state.currentRoom.floorNumber,
            prestigeBonusLevel: state.metaDepth.gauntletGoldBonusLevel,
          )
        : 1.0;
    final farmMul = FarmIntensity.rewardMult(state);
    final gained = applyGoldGain(state, (baseGold * mul * farmMul).round());
    if (gained <= 0) return state;
    EconomyService.logGoldDelta(gained, source: 'combat');
    final paid = state.copyWith(
      gold: state.gold + gained,
      lifetimeGoldEarned: state.lifetimeGoldEarned + gained,
    );
    // Earn-gold missions previously tracked clear-time awards only.
    return applyMissionProgress(paid, goldEarned: gained);
  }

  /// Prestige: raise AL / Blessing / kits and reset gold, forge, drops, floors.
  static GameState ascend(GameState state, {DateTime? now}) =>
      _ascendGameState(state, now: now);

  /// AL20 optional Reborn — same bag wipe, no extra AL or Blessing.
  static bool canRebornAtCap(GameState state) => isMaxAscension(state);

  static int rebornEssenceReward() => ascendEssenceReward(maxAscensionLevel);

  static GameState rebornAtCap(GameState state, {DateTime? now}) =>
      _rebornAtCapGameState(state, now: now);

  /// TODAY skip KEY / Gauntlet / Rift until real drops raise gear pressure.
  static bool isFreshPrestigeGear(GameState state) =>
      state.metaDepth.freshPrestige &&
      EncounterFactory.partyGearPressure(state) <=
          EncounterFactory.freshPrestigeGearMax;

  /// Mean level used when seeding a newly unlocked roster hero.
  static int rosterSeedLevel(GameState state) {
    final pool = state.heroes.isNotEmpty ? state.heroes : state.heroRoster;
    if (pool.isEmpty) return 1;
    final sum = pool.fold<int>(0, (s, h) => s + h.level);
    return max(1, (sum / pool.length).round());
  }

  /// Unlocks Shade (Combat) on the roster when [rogueUnlocked].
  static GameState ensureRogueHero(GameState state) =>
      _gameLogicEnsureRogueHero(state);

  static const int partySlot5EssenceCost = 80;
  static const int partySlot5MinAscension = 2;

  /// Unlocks the 5th active party slot (80e, AL ≥ 2).
  static GameState unlockPartySlot5(GameState state) =>
      _gameLogicUnlockPartySlot5(state);

  /// Sets the active party lineup by roster hero ids (hub / out of dungeon).
  static GameState setActiveParty(GameState state, List<String> heroIds) =>
      _gameLogicSetActiveParty(state, heroIds);

  /// Sets one fixed role slot (out of dungeon). Pass null/empty to bench.
  static GameState setPartySlot(
    GameState state,
    int slotIndex, {
    String? heroId,
  }) => _gameLogicSetPartySlot(state, slotIndex, heroId: heroId);

  /// Whether the player has met the meta gate for [specId].
  static bool canUnlockSpec(GameState state, HeroSpecId specId) =>
      _gameLogicCanUnlockSpec(state, specId);

  /// Auto-unlock every eligible spec into the roster (after clear / ascend).
  static GameState syncSpecUnlocks(GameState state) =>
      _gameLogicSyncSpecUnlocks(state);

  /// Unlocks [specId] into meta + adds a starting hero to the roster.
  static GameState unlockSpec(GameState state, HeroSpecId specId) =>
      _gameLogicUnlockSpec(state, specId);

  /// Race stamped on new roster entries so a Night Elf party stays Night Elf.
  static HeroRace _rosterRace(GameState state) =>
      state.heroRoster.isEmpty ? HeroRace.human : state.heroRoster.first.race;

  /// Paper-doll look. Used at New Game / roster unlock / tests — GEAR cannot
  /// retint race after START. Changing race snaps sex to the kit family
  /// default (healer female; other families male).
  static GameState setHeroLook(
    GameState state, {
    required String heroId,
    HeroRace? race,
    HeroSex? sex,
  }) {
    var changed = false;
    final roster = <PartyHero>[];
    for (final hero in state.heroRoster) {
      if (hero.id != heroId) {
        roster.add(hero);
        continue;
      }
      final nextRace = race ?? hero.race;
      final nextSex =
          sex ??
          (race != null ? HeroSex.defaultFor(hero.gearAffinity) : hero.sex);
      if (nextRace == hero.race && nextSex == hero.sex) {
        roster.add(hero);
        continue;
      }
      changed = true;
      roster.add(hero.copyWith(race: nextRace, sex: nextSex));
    }
    if (!changed) return state;
    return state.copyWith(heroRoster: roster, lastUpdated: DateTime.now());
  }

  /// Clears hub “Meet new hero” queue (player opened PARTY / acknowledged).
  static GameState ackPendingHeroReveals(GameState state) =>
      _gameLogicAckPendingHeroReveals(state);

  /// Restarts the current floor wave with a healed party.
  /// Daily echo keeps today's layout seed so claim + wipe-retry stay valid.
  static GameState restartFloor(GameState state) =>
      _gameLogicRestartFloor(state);

  static int forgeTrackTier(GameState state, PartyUpgradeType type) =>
      _gameLogicForgeTrackTier(state, type);

  /// Any bought forge track (used for home SPLIT default).
  static bool hasForgePurchases(GameState state) =>
      _gameLogicHasForgePurchases(state);

  static int upgradeCostFor(GameState state, PartyUpgradeType type) =>
      _gameLogicUpgradeCostFor(state, type);

  /// Wallet gold budget for a FORGE GOLD spend mode (×1 uses next buy cost).
  static int forgeGoldBudget(GameState state, ForgeGoldSpendMode mode) =>
      _gameLogicForgeGoldBudget(state, mode);

  static bool canForgeGoldSpend(
    GameState state,
    PartyUpgradeType type,
    ForgeGoldSpendMode mode,
  ) => _gameLogicCanForgeGoldSpend(state, type, mode);

  static bool canForgeGoldSpendEven(GameState state) =>
      _gameLogicCanForgeGoldSpendEven(state);

  /// How many buys / gold a spend mode would use on [type] from [state].
  static ({int buys, int spent}) previewForgeGoldSpend(
    GameState state,
    PartyUpgradeType type,
    ForgeGoldSpendMode mode,
  ) => _gameLogicPreviewForgeGoldSpend(state, type, mode);

  /// Buy one track once, or dump a % of wallet gold into that track.
  static GameState upgradeWithSpendMode(
    GameState state, {
    required PartyUpgradeType type,
    required ForgeGoldSpendMode mode,
  }) => _gameLogicUpgradeWithSpendMode(state, type: type, mode: mode);

  /// Spend wallet gold round-robin across ATK/DEF/STA/MOVE/HASTE/CRIT/MASTERY.
  static GameState upgradeSpendAllEvenly(GameState state) =>
      _gameLogicUpgradeSpendAllEvenly(state);

  /// Gold Train (+1 Lv party-wide) is retired — levels come from combat XP only.
  static GameState upgradeAttack(GameState state) =>
      _gameLogicUpgradeAttack(state);

  static GameState upgradeDefense(GameState state) =>
      _gameLogicUpgradeDefense(state);

  static GameState upgradeVitality(GameState state) =>
      _gameLogicUpgradeVitality(state);

  static GameState upgradeMoveSpeed(GameState state) =>
      _gameLogicUpgradeMoveSpeed(state);

  static GameState upgradeAttackSpeed(GameState state) =>
      _gameLogicUpgradeAttackSpeed(state);

  static GameState upgradeCrit(GameState state) => _gameLogicUpgradeCrit(state);

  static GameState upgradeMastery(GameState state) =>
      _gameLogicUpgradeMastery(state);

  /// Hearth at the Stairs — a percent of max HP when the exit opens.
  static GameState healPartyAtStairs(GameState state) {
    final pct = state.relicStairHealPercent;
    if (pct <= 0) return state;
    final heroes = [
      for (final h in state.heroRoster)
        h.currentHp <= 0
            ? h
            : h.copyWith(
                currentHp: min(
                  state.effectiveHeroMaxHp(h),
                  h.currentHp +
                      max(1, (state.effectiveHeroMaxHp(h) * pct) ~/ 100),
                ),
              ),
    ];
    return state.copyWith(heroRoster: heroes);
  }

  static String? nextRelicId(GameState state) {
    for (final id in relicOrder) {
      if (!state.hasRelic(id)) return id;
    }
    return null;
  }

  /// Discover [relicId] when it is the next one and Embers cover the cost.
  static GameState unlockRelic(GameState state, String relicId) {
    if (RelicCatalog.byId(relicId) == null) return state;
    if (state.hasRelic(relicId) || nextRelicId(state) != relicId) return state;
    final cost = RelicCatalog.discoverCost(state.unlockedRelics.length);
    if (state.metaDepth.embers < cost) return state;
    final unlocked = List<String>.from(state.unlockedRelics)..add(relicId);
    final tiers = Map<String, int>.from(state.metaDepth.relicTiers);
    tiers[relicId] = max(1, tiers[relicId] ?? 0);
    return MetaSystems.evaluateAchievements(
      state.copyWith(
        unlockedRelics: unlocked,
        metaDepth: state.metaDepth.copyWith(
          embers: state.metaDepth.embers - cost,
          relicTiers: tiers,
        ),
        lastUpdated: DateTime.now(),
      ),
    );
  }

  static GameState discoverNextRelic(GameState state) {
    final id = nextRelicId(state);
    if (id == null) return state;
    return unlockRelic(state, id);
  }

  static int relicTierUpgradeCost(int nextTier) =>
      RelicCatalog.tierCost(nextTier);

  static GameState upgradeRelicTier(GameState state, String relicId) {
    if (!state.hasRelic(relicId) || RelicCatalog.byId(relicId) == null) {
      return state;
    }
    final current = max(1, state.relicTierOf(relicId));
    if (current >= relicMaxTier) return state;
    final nextTier = current + 1;
    final cost = relicTierUpgradeCost(nextTier);
    if (state.metaDepth.embers < cost) return state;
    final tiers = Map<String, int>.from(state.metaDepth.relicTiers);
    tiers[relicId] = nextTier;
    return state.copyWith(
      metaDepth: state.metaDepth.copyWith(
        embers: state.metaDepth.embers - cost,
        relicTiers: tiers,
      ),
      lastUpdated: DateTime.now(),
    );
  }

  static const int salvageCinderCost = 2;
  static const int cinderExchangeCost = 4;
  static const int cinderExchangeWeeklyCap = 3;
  static const int cindersPerTicketPair = 1;
  static const int ticketCostPerCinder = 2;

  /// Remove one relic. Half the Embers that bought it come back. Costs Cinders.
  static GameState salvageRelic(GameState state, String relicId) {
    if (!state.hasRelic(relicId)) return state;
    if (state.metaDepth.cinders < salvageCinderCost) return state;
    final index = relicOrder.indexOf(relicId);
    final tier = state.relicTierOf(relicId);
    final refund = index < 0 ? 0 : RelicCatalog.embersSpent(index, tier) ~/ 2;
    final unlocked = [
      for (final id in state.unlockedRelics)
        if (id != relicId) id,
    ];
    final tiers = Map<String, int>.from(state.metaDepth.relicTiers)
      ..remove(relicId);
    return state.copyWith(
      unlockedRelics: unlocked,
      metaDepth: state.metaDepth.copyWith(
        cinders: state.metaDepth.cinders - salvageCinderCost,
        embers: state.metaDepth.embers + refund,
        relicTiers: tiers,
        relicRespecs: state.metaDepth.relicRespecs + 1,
      ),
      lastUpdated: DateTime.now(),
    );
  }

  static int cinderExchangesUsed(GameState state, {DateTime? now}) {
    final week = isoWeekKey((now ?? DateTime.now()).toUtc());
    if (state.metaDepth.cinderWeekKey != week) return 0;
    return state.metaDepth.cinderExchanges;
  }

  /// 4 Cinders → 1 Ember, at most 3 times this ISO week.
  static GameState exchangeCinders(GameState state, {DateTime? now}) {
    final week = isoWeekKey((now ?? DateTime.now()).toUtc());
    final used = cinderExchangesUsed(state, now: now);
    if (used >= cinderExchangeWeeklyCap) return state;
    if (state.metaDepth.cinders < cinderExchangeCost) return state;
    return state.copyWith(
      metaDepth: state.metaDepth.copyWith(
        cinders: state.metaDepth.cinders - cinderExchangeCost,
        embers: state.metaDepth.embers + 1,
        cinderWeekKey: week,
        cinderExchanges: used + 1,
      ),
      lastUpdated: now ?? DateTime.now(),
    );
  }

  /// Two Ad Tickets become one Cinder.
  static GameState buyCinderWithTickets(GameState state) {
    if (state.metaDepth.adTickets < ticketCostPerCinder) return state;
    return state.copyWith(
      metaDepth: state.metaDepth.copyWith(
        adTickets: state.metaDepth.adTickets - ticketCostPerCinder,
        cinders: CinderWallet.earn(
          state.metaDepth.cinders,
          cindersPerTicketPair,
        ),
      ),
      lastUpdated: DateTime.now(),
    );
  }

  static int godHandCdUpgradeCost(int level) => 12 + level * 10;

  static GameState upgradeGodHandCd(GameState state) {
    if (state.metaDepth.godHandCdLevel >= 8) return state;
    final cost = godHandCdUpgradeCost(state.metaDepth.godHandCdLevel);
    if (state.essence < cost) return state;
    return MetaSystems.evaluateAchievements(
      state.copyWith(
        essence: state.essence - cost,
        metaDepth: state.metaDepth.copyWith(
          godHandCdLevel: state.metaDepth.godHandCdLevel + 1,
        ),
        lastUpdated: DateTime.now(),
      ),
    );
  }

  static GameState buyPrestigeShopItem(GameState state, String id) {
    PrestigeShopItem? item;
    for (final candidate in PrestigeShopCatalog.all) {
      if (candidate.id == id) {
        item = candidate;
        break;
      }
    }
    if (item == null) return state;
    if (state.ascensionLevel < item.minAl) return state;
    if (state.essence < item.cost) return state;

    final md = state.metaDepth;
    if (PrestigeShopCatalog.atCap(md, id)) return state;

    var nextMd = switch (id) {
      'stash_slot' => md.copyWith(
        stashBonusSlots: min(20, md.stashBonusSlots + 2),
      ),
      'combine_luck' => md.copyWith(
        combinatorLuck: min(5, md.combinatorLuck + 1),
      ),
      'torch_keep' => md.copyWith(
        torchKeepLevel: min(10, md.torchKeepLevel + 1),
      ),
      'gh_cdr' => md.copyWith(godHandCdLevel: min(8, md.godHandCdLevel + 1)),
      'roster_cap' => md.copyWith(
        petRosterCapBonus: min(10, md.petRosterCapBonus + 2),
      ),
      'loadout_slot' => md.copyWith(
        loadoutBonusSlots: min(2, md.loadoutBonusSlots + 1),
      ),
      'flask_discount' => md.copyWith(
        marketDiscountLevel: min(5, md.marketDiscountLevel + 1),
      ),
      'filter_span' => md.copyWith(
        filterSpanLevel: min(5, md.filterSpanLevel + 1),
      ),
      'offline_ledger' => md.copyWith(
        offlineHighlightBonus: min(3, md.offlineHighlightBonus + 1),
      ),
      'legacy_spark' => md.copyWith(legacyPoints: min(30, md.legacyPoints + 1)),
      'daily_essence' => md.copyWith(
        dailyEssenceBonusLevel: min(10, md.dailyEssenceBonusLevel + 1),
      ),
      'gauntlet_gold' => md.copyWith(
        gauntletGoldBonusLevel: min(10, md.gauntletGoldBonusLevel + 1),
      ),
      _ => md,
    };
    // Track ownership once via levels; keep a de-duplicated purchase mark.
    if (!nextMd.prestigePurchases.contains(id)) {
      nextMd = nextMd.copyWith(
        prestigePurchases: [...nextMd.prestigePurchases, id],
      );
    }
    return state.copyWith(
      essence: state.essence - item.cost,
      metaDepth: nextMd,
      lastUpdated: DateTime.now(),
    );
  }

  /// ISO week key (`yyyy-Www`) for weekly contract / local season rotation.
  static String isoWeekKey(DateTime utc) => _isoWeekKey(utc);

  /// Calendar-month season key (`yyyy-MM`) for local offline seasons.
  static String isoMonthKey(DateTime utc) => _isoMonthKey(utc);

  /// Reset Play Games seasonal PBs when the calendar month rolls.
  static GameState ensureLeaderboardSeason(GameState state, {DateTime? now}) =>
      _ensureLeaderboardSeason(state, now: now);

  /// Display season label (ISO week + month), e.g. `2026-W32 · 2026-08`.
  static String seasonLabel(DateTime utc) => _seasonLabel(utc);

  static GameState ensureWeeklyContract(GameState state, {DateTime? now}) =>
      _ensureWeeklyContract(state, now: now);

  /// Resets daily vault progress when the UTC calendar day rolls.
  /// First touch on legacy saves (empty [dailyVaultDate]) migrates weekly
  /// vault progress into today's daily fields instead of wiping it.
  static GameState ensureDailyVault(GameState state, {DateTime? now}) =>
      _ensureDailyVault(state, now: now);

  static const int dailyVaultClearTarget = 1;

  /// Extra vault / Daily Run essence per Dawn Tithe shop level.
  static const int dawnTitheEssencePerLevel = 5;

  /// Daily Run clear base essence before Dawn Tithe.
  static const int dailyRunBaseEssence = 25;

  /// Daily Run claim payout (base + Dawn Tithe). Matches [_claimDailyIfEligible].
  static int dailyRunClaimEssence(GameState state) =>
      dailyRunBaseEssence +
      state.metaDepth.dailyEssenceBonusLevel * dawnTitheEssencePerLevel;

  /// Player-facing Daily Run reward (`+25e` or `+30e` with Dawn Tithe).
  static String dailyRunRewardLabel(GameState state, {bool plain = false}) {
    final e = dailyRunClaimEssence(state);
    return plain ? '+$e essence' : '+${e}e';
  }

  /// Daily vault claim payout (timed-key table + Dawn Tithe).
  static int dailyVaultClaimEssence(GameState state) =>
      _dailyVaultClaimEssence(state);

  /// Check-in prizes start after the first boss or Ascend.
  static bool checkInActive(GameState state) => showDailyChase(state);

  /// Streak the next vault claim would make (1 after a skipped day).
  static int vaultStreakNext(GameState state, {DateTime? now}) {
    final md = state.metaDepth;
    final clock = now ?? DateTime.now();
    return CheckIn.streakAfterClaim(
      streak: md.vaultStreak,
      lastDay: md.vaultStreakDay,
      today: MetaSystems.dailyDateKey(clock, md.roi2),
      yesterday: MetaSystems.dailyDateKey(
        clock.subtract(const Duration(days: 1)),
        md.roi2,
      ),
    );
  }

  /// Extra essence the next vault claim adds for the streak.
  static int vaultStreakBonus(GameState state, {DateTime? now}) =>
      CheckIn.streakBonusEssence(
        vaultStreakNext(state, now: now),
        cheapestSanctuaryNextCost(state),
      );

  static CheckInPayout checkInPayout(GameState state, {int? day}) {
    final zone = max(1, state.highestDungeonCleared + 1);
    return CheckIn.payout(
      day: day ?? state.metaDepth.checkInDay,
      sanctuaryCost: cheapestSanctuaryNextCost(state),
      zoneScale: zone,
    );
  }

  /// Return line markers: the wallet covers the next buy.
  static const String returnCanBuy = 'You can buy';
  static const String returnCampBuy = 'a CAMP upgrade now';

  /// What this return's gold or essence can actually pay for.
  ///
  /// Uses the wallet after the credit and the next forge or CAMP price.
  /// Does not spend anything. [canOpenGold] / [canOpenEssence] are true
  /// only when the screen can open that existing panel.
  static String returnGainLine(
    GameState state, {
    required int goldGained,
    required int essenceGained,
    bool canOpenGold = false,
    bool canOpenEssence = false,
    bool prizeWaiting = false,
    String nextLabel = 'ENTER DUNGEON',
  }) {
    if (goldGained <= 0 && essenceGained <= 0) {
      // A chest / check-in / pet prize still waits: do not say "nothing"
      // right above "+400 essence" (polish7 P016).
      if (prizeWaiting) return 'No fight loot this time. Your prize is below.';
      return 'No gold or essence this time. $nextLabel is the next fight.';
    }
    PartyUpgradeType? cheapest;
    var cost = 1 << 30;
    for (final type in PartyUpgradeType.values) {
      final next = upgradeCostFor(state, type);
      if (next < cost) {
        cost = next;
        cheapest = type;
      }
    }
    final name = _returnForgeName(cheapest ?? PartyUpgradeType.attack);
    final camp = cheapestSanctuaryNextCost(state);
    if (goldGained > 0 && state.gold >= cost) {
      // Plain copy, "83g" like everywhere else (audit F086). The OPEN GOLD
      // button under the text is the way there.
      return 'You brought back ${OfflineProgressResult.groupedCount(goldGained)} gold. '
          '$returnCanBuy $name now (${OfflineProgressResult.groupedCount(cost)}g).';
    }
    if (essenceGained > 0 && state.essence >= camp) {
      final brought = goldGained > 0
          ? 'You brought back ${OfflineProgressResult.groupedCount(goldGained)} gold and ${OfflineProgressResult.groupedCount(essenceGained)} essence. '
          : 'You brought back ${OfflineProgressResult.groupedCount(essenceGained)} essence. ';
      return '$brought$returnCanBuy $returnCampBuy '
          '(${OfflineProgressResult.groupedCount(camp)} essence).';
    }
    if (goldGained > 0) {
      final short = cost - state.gold;
      return 'You brought back ${OfflineProgressResult.groupedCount(goldGained)} gold. The next $name still '
          'needs ${OfflineProgressResult.groupedCount(short)} g.';
    }
    final short = camp - state.essence;
    return 'You brought back ${OfflineProgressResult.groupedCount(essenceGained)} essence. The next CAMP buy still '
        'needs ${OfflineProgressResult.groupedCount(short)} essence. The fight earns the rest.';
  }

  static String _returnForgeName(PartyUpgradeType type) => switch (type) {
    PartyUpgradeType.attack => 'AP',
    PartyUpgradeType.defense => 'Armor',
    PartyUpgradeType.vitality => 'STA',
    PartyUpgradeType.moveSpeed => 'MOVE',
    PartyUpgradeType.attackSpeed => 'HASTE',
    PartyUpgradeType.crit => 'CRIT',
    PartyUpgradeType.mastery => 'MASTERY',
  };

  /// Welcome Back line. Empty in the first hour.
  /// A prize waits on the vault only when it can be claimed now.
  /// An empty vault needs one cave. After the claim, names tomorrow.
  static String checkInWelcomeLine(GameState state) {
    if (!checkInActive(state)) return '';
    if (ReturnWeek.active(state)) return ReturnWeek.welcomeLine(state);
    final pay = checkInPayout(state);
    final md = state.metaDepth;
    if (md.dailyVaultClaimed) {
      return '${pay.tomorrowLine} Streak ${md.vaultStreak}: '
          'come back tomorrow to keep it.';
    }
    final next = vaultStreakNext(state);
    final bonus = vaultStreakBonus(state);
    final streak = bonus > 0 ? ' Streak day $next: +$bonus essence extra.' : '';
    if (canClaimDailyVault(state)) return '${pay.waitingLine}$streak';
    return 'One cave fills the vault. Then ${pay.name}: ${pay.prize}.$streak';
  }

  /// Essence shown on CLAIM VAULT — same as [claimDailyVault], including
  /// the first-of-month season bonus when it is still unclaimed.
  static int dailyVaultClaimPreviewEssence(GameState state, {DateTime? now}) =>
      _dailyVaultClaimPreviewEssence(state, now: now);

  /// Endgame players see KEY / weekly affix jargon; earlier stays vault-simple.
  ///
  /// KEY unlocks with Gauntlet / Rift when the active party hits max level.
  static bool showKeystoneJargon(GameState state) => endgameUnlocked(state);

  /// Daily / vault-start / KEY habit as TODAY after the first boss or first Ascend.
  ///
  /// New saves chase growing the party in the starter zone — not a Daily
  /// or KEY handshake they have not earned yet.
  static bool showDailyChase(GameState state) =>
      state.ascensionLevel > 0 || state.bossVictories > 0;

  /// Vault claim is on the hub once today's clear is banked, even before a boss.
  /// SHOP, the rating ask, and plain chrome still wait for [showDailyChase].
  static bool showDailyVault(GameState state) =>
      showDailyChase(state) || canClaimDailyVault(state);

  /// Daily Run is extra — not the day-2–7 job. Hub hunt and DAILY RUN chrome
  /// wait until first Ascend (or endgame). Until then TODAY is one cave clear.
  static bool showDailyRunOnHub(GameState state) =>
      showDailyChase(state) &&
      (state.ascensionLevel >= 1 || endgameUnlocked(state));

  /// Plain-English chrome before first boss or Ascend — no RPG abbreviations yet.
  static bool plainPlayerChrome(GameState state) => !showDailyChase(state);

  /// First combat gold / floor / boss — GOLD / ESSENCE / pets wait until then.
  static bool earnedFirstReward(GameState state) =>
      state.lifetimeGoldEarned > 0 ||
      state.highestFloorCleared >= 1 ||
      state.metaDepth.lifetimeFloorClears >= 1 ||
      state.ascensionLevel >= 1 ||
      state.bossVictories > 0;

  /// Dungeon mode chip label (Repeat/Next vs FARM/PUSH).
  static String dungeonModeChipLabel(DungeonMode mode, GameState state) =>
      _dungeonModeChipLabel(mode, state);

  static String dungeonModeChipTip(DungeonMode mode, GameState state) =>
      _dungeonModeChipTip(mode, state);

  static String dungeonModeAfterClearHint(GameState state, DungeonMode mode) =>
      _dungeonModeAfterClearHint(state, mode);

  /// One-time essence when claiming the first vault of a calendar month.
  static const int seasonWeeklyBonusEssence = 12;

  /// Claim when 1 push clear **or** a timed KEY ≥2 today.
  static bool canClaimDailyVault(GameState state) => _canClaimDailyVault(state);

  static GameState claimDailyVault(GameState state, {DateTime? now}) =>
      _claimDailyVault(state, now: now);

  /// God Hand style: 0 balanced, 1 focus, 2 wide.
  static GameState setGodHandStyle(GameState state, int style) {
    final next = style.clamp(0, 2);
    if (state.metaDepth.godHandStyle == next) return state;
    return state.copyWith(
      metaDepth: state.metaDepth.copyWith(godHandStyle: next),
      lastUpdated: DateTime.now(),
    );
  }

  /// Claim Will-rank + Gauntlet milestone essence when thresholds are met.
  static GameState syncMetaPayoffs(GameState state) => _syncMetaPayoffs(state);

  /// Soft expected codex size for percentage milestone claims (soft goal).
  static const int expectedCodexEntries = 120;

  static const Map<String, ({int pct, int reward})> codexRewardTiers =
      <String, ({int pct, int reward})>{
        'codex_25pct': (pct: 25, reward: 8),
        'codex_50pct': (pct: 50, reward: 15),
        'codex_75pct': (pct: 75, reward: 22),
        'codex_100pct': (pct: 100, reward: 30),
      };

  static int codexCompletionPercent(GameState state) {
    final discovered = state.codexEnemies.length + state.codexItems.length;
    return min(100, (discovered * 100) ~/ expectedCodexEntries);
  }

  /// Discover names already worn or sitting in the bag (older saves).
  static GameState backfillCodexFromInventory(GameState state) {
    final names = <String>{};
    for (final item in state.gearStash) {
      names.add(item.name);
    }
    for (final hero in state.heroes) {
      for (final item in hero.equipped.values) {
        names.add(item.name);
      }
    }
    if (state.soulboundItem != null) {
      names.add(state.soulboundItem!.name);
    }
    if (names.isEmpty) return state;
    return MetaSystems.registerItemNames(state, names);
  }

  static GameState claimCodexReward(GameState state, String tierId) {
    final tier = codexRewardTiers[tierId];
    if (tier == null) return state;
    if (state.metaDepth.codexClaims.contains(tierId)) return state;
    if (codexCompletionPercent(state) < tier.pct) return state;
    final claims = List<String>.from(state.metaDepth.codexClaims)..add(tierId);
    return MetaSystems.evaluateAchievements(
      state.copyWith(
        essence: state.essence + tier.reward,
        metaDepth: state.metaDepth.copyWith(codexClaims: claims),
        lastUpdated: DateTime.now(),
      ),
    );
  }

  /// Clamp preferred keystone level (hub only — ignored while a run is locked).
  static GameState setHardmodeLevel(GameState state, int level) {
    if (state.inDungeon && state.keystoneRunActive) return state;
    if (!endgameUnlocked(state)) {
      return state.copyWith(hardmodeLevel: 0, lastUpdated: DateTime.now());
    }
    final capped = level.clamp(0, state.effectiveMaxHardmode);
    return MetaSystems.evaluateAchievements(
      state.copyWith(hardmodeLevel: capped, lastUpdated: DateTime.now()),
    );
  }

  static GameState dismissTip(GameState state, String tipId) {
    if (state.seenTips.contains(tipId)) return state;
    return state.copyWith(
      seenTips: [...state.seenTips, tipId],
      lastUpdated: DateTime.now(),
    );
  }

  static String wipeFloorKey(GameState state) {
    final g = state.inGauntlet ? ':g' : '';
    return '${state.dungeonId}:${state.currentRoom.floorNumber}$g';
  }

  static GameState clearWipeStreak(GameState state) {
    if (state.wipeStreakCount == 0 &&
        state.wipeAdviceLine.isEmpty &&
        state.wipeStreakKey.isEmpty) {
      return state;
    }
    return state.copyWith(
      wipeStreakKey: '',
      wipeStreakCount: 0,
      wipeAdviceLine: '',
      wipeScanLine: '',
    );
  }

  /// Live wipe only. Stacks the same floor; writes [GameState.wipeAdviceLine]
  /// from fight numbers. Bag / floor / early DEF can fire on wipe 1; GOLD
  /// ATK/STA wait for [WipeAdvice.streakNeeded]. Stays quiet with no proven gap.
  static GameState notePartyWipe(GameState state, WipeFightSnapshot fight) {
    final key = wipeFloorKey(state);
    final count = state.wipeStreakKey == key ? state.wipeStreakCount + 1 : 1;
    var line = '';
    final advice = WipeAdvice.lineFor(
      state: state,
      fight: fight,
      wipeStreak: count,
    );
    if (advice != null &&
        (WipeAdvice.isImmediate(advice) || count >= WipeAdvice.streakNeeded)) {
      line = advice;
    }
    if (line.isEmpty) {
      final preview = state.copyWith(
        wipeStreakKey: key,
        wipeStreakCount: count,
      );
      if (earlyWipeDamageMul(preview) < 1) {
        line = 'This floor hits softer now. Try again.';
      }
    }
    return state.copyWith(
      wipeStreakKey: key,
      wipeStreakCount: count,
      wipeAdviceLine: line,
      wipeScanLine: WipeAdvice.scanLine(fight),
    );
  }

  /// Wipe panel REVIVE ad — once per cave run; not Ranked GR / Rift / Daily Echo.
  static bool canWipeReviveAd(GameState state) {
    if (!state.inDungeon || state.wipeReviveUsed) return false;
    if (state.inGreaterRift || state.inRift || state.inWorldBoss) return false;
    if (MetaSystems.isActiveDailyRun(state)) return false;
    return true;
  }

  static const wipeReviveCinderCost = 15;

  static bool canWipeReviveWithCinders(GameState state) {
    if (!canWipeReviveAd(state)) return false;
    return state.metaDepth.cinders >= wipeReviveCinderCost;
  }

  static GameState spendCindersForWipeRevive(GameState state) {
    if (!canWipeReviveWithCinders(state)) return state;
    return state.copyWith(
      metaDepth: state.metaDepth.copyWith(
        cinders: state.metaDepth.cinders - wipeReviveCinderCost,
      ),
      lastUpdated: DateTime.now(),
    );
  }

  /// Undo the streak bump from the last [notePartyWipe] so a revive is not a wipe.
  static GameState revertLiveWipeStreak(GameState state) {
    final count = state.wipeStreakCount;
    if (count <= 0) return state;
    if (count == 1) {
      return state.copyWith(
        wipeStreakKey: '',
        wipeStreakCount: 0,
        wipeAdviceLine: '',
        wipeScanLine: '',
      );
    }
    return state.copyWith(
      wipeStreakCount: count - 1,
      wipeAdviceLine: '',
      wipeScanLine: '',
    );
  }

  static GameState markWipeReviveUsed(GameState state) =>
      state.copyWith(wipeReviveUsed: true, lastUpdated: DateTime.now());

  static GameState healPartyHalfHp(GameState state) {
    return state.copyWith(
      heroes: [
        for (final h in state.heroes)
          h.copyWith(
            currentHp: max(1, (state.effectiveHeroMaxHp(h) * 0.5).round()),
          ),
      ],
      lastUpdated: DateTime.now(),
    );
  }

  /// Before the first boss, Sandy's first floors ease off after repeat wipes.
  /// 1 means no change. Offline and live share it so a retry is the same fight.
  static double earlyWipeDamageMul(GameState state) {
    if (state.bossVictories > 0 || state.ascensionLevel > 0) return 1;
    if (state.dungeonId != 'sandy') return 1;
    if (state.currentRoom.floorNumber > 3) return 1;
    if (state.wipeStreakKey != wipeFloorKey(state)) return 1;
    final n = state.wipeStreakCount;
    if (n >= 6) return 0.6;
    if (n >= 4) return 0.7;
    if (n >= 2) return 0.85;
    return 1;
  }

  static int recommendedForgeUpgrade(GameState state) {
    // Pick the forge track most behind relative to cost (equal combat tiers).
    // Skip CRIT once the party is at the Auto Equip fade (sheet 70+ / 75 cap).
    final skipCrit = _partyMeanCritAtCap(state);
    final scores = <(int, double)>[
      for (final type in PartyUpgradeType.values)
        if (!(skipCrit && type == PartyUpgradeType.crit))
          (
            type.index,
            forgeTrackTier(state, type) / max(1, upgradeCostFor(state, type)),
          ),
    ];
    scores.sort((a, b) => a.$2.compareTo(b.$2));
    return scores.first.$1;
  }

  static bool _partyMeanCritAtCap(GameState state) {
    if (state.heroes.isEmpty) return false;
    final mean =
        state.heroes.fold<int>(0, (s, h) => s + state.effectiveHeroCrit(h)) /
        state.heroes.length;
    return mean >= GearService.critScoreSoftSheet;
  }

  static int levelsUntilSoftcap(GameState state) {
    final mean =
        state.heroes.fold<int>(0, (s, h) => s + h.level) /
        max(1, state.heroes.length);
    final floor = state.currentRoom.floorNumber.toDouble();
    final gap = floor + 2 - mean;
    return max(0, gap.ceil());
  }

  /// Public room-clear: awards loot/gold and advances (farm loop or push).
  static GameState completeCurrentRoom(
    GameState state, {
    required int goldGain,
    bool skipLootRoll = false,
    List<LootDrop>? recentLoot,
  }) => _advanceToNextRoom(
    state,
    goldGain: goldGain,
    skipLootRoll: skipLootRoll,
    recentLoot: recentLoot,
  );

  /// Marks the current floor wave cleared, awards gold/loot and advances.
  /// Farm loops the same floor; push goes to the next floor.
  /// Clearing the boss floor (5+AL) counts a boss victory; push returns to hub.
  static GameState _advanceToNextRoom(
    GameState state, {
    required int goldGain,
    bool skipLootRoll = false,
    List<LootDrop>? recentLoot,
  }) {
    final room = state.currentRoom;
    final enemiesDefeated = state.enemies
        .fold<double>(0, (s, e) => s + e.rewardShare)
        .round();
    final bossesCleared = room.type == RoomType.boss ? 1 : 0;
    final elitesDefeated = state.enemies
        .where((e) => e.role == EnemyRole.elite || e.role == EnemyRole.boss)
        .fold<double>(0, (s, e) => s + e.rewardShare)
        .round();
    // R2-084 Daily jobs: the chest room, and a fought PUSH floor nobody fell
    // on (a FARM loop is a floor the party already beats, so it does not count).
    final chestsOpened = room.type == RoomType.treasure ? 1 : 0;
    final flawlessFloors =
        state.dungeonMode == DungeonMode.push &&
            room.type != RoomType.treasure &&
            state.enemies.isNotEmpty &&
            state.heroes.isNotEmpty &&
            state.heroes.every((h) => h.currentHp > 0)
        ? 1
        : 0;

    late GameState awarded;
    late List<LootDrop> drops;
    var lootReceipt = const LootGrantResult();
    // Floor fillers (sigil / pouch / relic / vial) once per clear.
    // Ranked GR: gold pouch only — copy promises no mid-run gear.
    final floorDrops = state.inGreaterRift
        ? rollFloorClearLoot(
            room.globalBattleNumber,
            roomType: room.type,
          ).where(LootPipeline.isWalletGoldDrop).toList()
        : rollFloorClearLoot(room.globalBattleNumber, roomType: room.type);
    if (skipLootRoll) {
      // Combat: kill gear already applied on pickup; still grant floor fillers.
      final lootResult = grantLoot(state, floorDrops);
      awarded = lootResult.state;
      drops = lootResult.resolved;
      lootReceipt = lootReceipt.merge(lootResult.receipt);
    } else {
      // Treasure (and any explicit full roll): chest gear + floor fillers.
      final rawDrops = LootPipeline.finalizeLootDrops([
        ...rollKillLoot(
          room.globalBattleNumber,
          ascensionLevel: state.ascensionLevel,
          lootFindPercent: state.combatLootFindPercent,
          hardmodeLevel: Keystone.combatLevel(state),
          party: state.heroes,
          dungeonId: state.dungeonId,
        ),
        ...floorDrops,
      ]);
      final lootResult = grantLoot(state, rawDrops);
      awarded = lootResult.state;
      drops = lootResult.resolved;
      lootReceipt = lootReceipt.merge(lootResult.receipt);
    }
    // Wallet gold already lands on the F CLEAR banner; extras are gear / sold / essence.
    final lootLine = lootReceipt.summaryLine(includeGold: false);
    if (lootLine.isNotEmpty) {
      LogicNotices.recordFloorLootLine(lootLine);
    }
    // recentLoot arg kept for call-site compat; clear loot is authoritative.
    if (recentLoot != null && recentLoot.isNotEmpty && drops.isEmpty) {
      drops = recentLoot;
    }
    final goldMul = awarded.inGauntlet
        ? gauntletGoldMul(
            room.floorNumber,
            prestigeBonusLevel: awarded.metaDepth.gauntletGoldBonusLevel,
          )
        : FarmIntensity.rewardMult(awarded);
    // Combat kill gold is credited live via [creditCombatGold]. Clear only
    // pays treasure/chest budgets (and any explicit leftover goldGain).
    final goldAwarded = applyGoldGain(awarded, (goldGain * goldMul).round());
    final farmLoop = awarded.dungeonMode == DungeonMode.farm;
    final clearedBoss = bossesCleared > 0;
    final gauntlet = awarded.inGauntlet;
    final rift = awarded.inAnyRiftMode;
    // Zone HFC only — Gauntlet climb lives on metaDepth.gauntletBestFloor
    // so Ascend fragments keep using real zone clears.
    final highest = (gauntlet || rift)
        ? awarded.highestFloorCleared
        : max(awarded.highestFloorCleared, room.floorNumber);
    awarded = grantBossCraftMats(awarded, clearedBoss: clearedBoss);
    // Loot stays in BAG — equip via PARTY → BAG / AUTO EQUIP (not on clear).

    // Push + boss floor clear → dungeon cleared, back to hub.
    // Gauntlet / Rift / Greater Rift never exit on boss — endless climb / kill waves.
    // Daily echo: claim on first clear, then return to hub (one floor).
    final wasDaily = MetaSystems.isActiveDailyRun(state);
    if (!farmLoop && clearedBoss && !gauntlet && !rift) {
      var preLeave = awarded;
      if (state.inWorldBoss) {
        final beforeAshen = preLeave.metaDepth.worldBossClearedWeek;
        preLeave = AshenCrown.onBossClear(preLeave);
        if (!beforeAshen && preLeave.metaDepth.worldBossClearedWeek) {
          LogicNotices.addMetaPayoffs([
            '${AshenCrown.titleReward} · +${AshenCrown.essenceReward}e · '
                '+1 STAR point · PRACTICE is free',
          ]);
        }
      }
      if (state.apexTrialActive && !preLeave.metaDepth.apexTrialCleared) {
        preLeave = preLeave.copyWith(
          essence: preLeave.essence + 20,
          metaDepth: preLeave.metaDepth.copyWith(apexTrialCleared: true),
        );
        preLeave = BlessingConstellation.grantPoints(
          preLeave,
          BlessingConstellation.apexTrialPointReward,
        );
        LogicNotices.addMetaPayoffs(const [
          'Craft Trial · +20e · +1 STAR point',
        ]);
      }
      final def = DungeonCatalog.byId(preLeave.dungeonId);
      var progressed = preLeave.copyWith(
        gold: preLeave.gold + goldAwarded,
        lifetimeGoldEarned: preLeave.lifetimeGoldEarned + goldAwarded,
        bossVictories: preLeave.bossVictories + bossesCleared,
        highestFloorCleared: highest,
        highestDungeonCleared: max(preLeave.highestDungeonCleared, def.number),
        inDungeon: false,
        inWorldBoss: false,
        worldBossPractice: false,
        apexTrialActive: false,
        recentLoot: drops,
        heroes: preLeave.heroes
            .map(
              (hero) =>
                  hero.copyWith(currentHp: preLeave.effectiveHeroMaxHp(hero)),
            )
            .toList(),
      );
      progressed = _clearKeystoneRun(progressed);
      progressed = _applyMetaProgress(state, progressed, drops);
      progressed = _applyRosterExhibition(progressed);
      return applyMissionProgress(
        progressed,
        enemiesDefeated: enemiesDefeated,
        bossesCleared: bossesCleared,
        goldEarned: goldAwarded,
        floorsCleared: 1,
        elitesDefeated: elitesDefeated,
        chestsOpened: chestsOpened,
        flawlessFloors: flawlessFloors,
      );
    }

    final resumePush = farmLoop && awarded.pushResumeFloor > room.floorNumber;
    final targetFloor = resumePush
        ? awarded.pushResumeFloor
        : (farmLoop ? room.floorNumber : room.floorNumber + 1);
    final layoutSeed = newLayoutSeed();
    final nextFloor = DungeonGenerator.generateFloor(
      targetFloor,
      ascensionLevel: awarded.ascensionLevel,
      dungeonId: awarded.dungeonId,
      layoutSeed: layoutSeed,
      bossEvery: gauntlet ? gauntletBossEvery : null,
      keyLevel: layoutKeyLevel(awarded),
      crowded: layoutCrowded(awarded),
      bossFloor: pushBossFloor(awarded),
    );
    final nextRoom = nextFloor.first;
    final gauntletEss = gauntlet
        ? GauntletPacts.essence(
            gauntletEssenceForFloor(room.floorNumber, boss: clearedBoss),
            GauntletPacts.parse(awarded.gauntletPact),
          )
        : 0;
    var progressed = awarded.copyWith(
      dungeonMode: resumePush ? DungeonMode.push : awarded.dungeonMode,
      pushResumeFloor: resumePush ? 0 : awarded.pushResumeFloor,
      gold: awarded.gold + goldAwarded,
      lifetimeGoldEarned: awarded.lifetimeGoldEarned + goldAwarded,
      essence: awarded.essence + gauntletEss,
      // Don't inflate ascend boss count from endless gauntlet bosses.
      bossVictories: gauntlet
          ? awarded.bossVictories
          : awarded.bossVictories + bossesCleared,
      highestFloorCleared: highest,
      enemies: createEnemyGroup(
        nextRoom,
        dungeonId: awarded.dungeonId,
        fromState: awarded,
      ),
      currentRoom: nextRoom,
      dungeonFloor: nextFloor,
      layoutSeed: layoutSeed,
      heroes: awarded.heroes
          .map(
            (hero) =>
                hero.copyWith(currentHp: awarded.effectiveHeroMaxHp(hero)),
          )
          .toList(),
      recentLoot: drops,
      metaDepth: gauntlet
          ? awarded.metaDepth.copyWith(
              gauntletBestFloor: max(
                awarded.metaDepth.gauntletBestFloor,
                room.floorNumber,
              ),
              seasonBestGauntletFloor: max(
                awarded.metaDepth.seasonBestGauntletFloor,
                room.floorNumber,
              ),
              lifetimeGauntletFloors:
                  awarded.metaDepth.lifetimeGauntletFloors + 1,
            )
          : awarded.metaDepth,
    );
    if (gauntlet &&
        room.floorNumber > awarded.metaDepth.seasonBestGauntletFloor) {
      final month = awarded.metaDepth.leaderboardSeasonKey.isNotEmpty
          ? awarded.metaDepth.leaderboardSeasonKey
          : isoMonthKey(DateTime.now().toUtc());
      PlayGamesBridge.noteGauntletPb(
        monthKey: month,
        floor: room.floorNumber,
        partyName: awarded.partyName,
      );
    }
    progressed = _applyMetaProgress(state, progressed, drops);
    if (gauntlet) {
      progressed = GauntletTrophies.onSqueezeClear(
        progressed,
        floor: room.floorNumber,
      );
    }

    // Daily echo ends after the first clear (reward claimed) — no PUSH climb.
    if (wasDaily && progressed.dailyClaimed) {
      progressed = _clearKeystoneRun(
        progressed.copyWith(
          inDungeon: false,
          heroes: progressed.heroes
              .map(
                (hero) => hero.copyWith(
                  currentHp: progressed.effectiveHeroMaxHp(hero),
                ),
              )
              .toList(),
        ),
      );
    }

    return applyMissionProgress(
      progressed,
      enemiesDefeated: enemiesDefeated,
      bossesCleared: gauntlet ? 0 : bossesCleared,
      goldEarned: goldAwarded,
      floorsCleared: 1,
      elitesDefeated: elitesDefeated,
      chestsOpened: chestsOpened,
      flawlessFloors: flawlessFloors,
      gauntletFloors: gauntlet ? 1 : 0,
      timedKeys:
          (state.keystoneRunActive &&
              state.keystoneOutcome.isEmpty &&
              progressed.keystoneOutcome == 'timed')
          ? 1
          : 0,
    );
  }

  /// Codex discovery, local achievements, and Daily Run claim — evaluated on
  /// every floor/boss clear. [before] is the pre-clear state (still holding
  /// the defeated enemy roster); [after] is the state post gold/loot award.
  static GameState _applyMetaProgress(
    GameState before,
    GameState after,
    List<LootDrop> drops,
  ) {
    var next = MetaSystems.registerEnemyEncounters(after, before.enemies);
    next = MetaSystems.registerItemDrops(next, drops);
    // Probe [before] — after already rolled a new layoutSeed on advance.
    next = _claimDailyIfEligible(next, dailyProbe: before);
    // Only clear when they beat the floor they kept wiping on. Clearing a
    // lower floor after a PUSH retreat must keep the wall streak (else advice
    // never reaches 3 on a cliff floor).
    if (before.wipeStreakKey.isEmpty ||
        before.wipeStreakKey == wipeFloorKey(before)) {
      next = clearWipeStreak(next);
    }
    final farmLoop = before.dungeonMode == DungeonMode.farm;
    // Gauntlet is endless — same mint rules as farm (no challenge/weekly cheese).
    final suppressMetaMint = farmLoop || before.inGauntlet;
    final challengeBonus = MetaSystems.challengeClearEssenceBonus(
      before,
      farmLoop: suppressMetaMint,
    );
    if (challengeBonus > 0) {
      next = next.copyWith(essence: next.essence + challengeBonus);
    }
    if (!suppressMetaMint) {
      final boss = before.currentRoom.type == RoomType.boss;
      final essenceGain =
          pushClearEssence(boss: boss) + (boss ? before.relicBossEssence : 0);
      next = next.copyWith(
        essence: next.essence + essenceGain,
        metaDepth: next.metaDepth.copyWith(
          embers: next.metaDepth.embers + (boss ? 1 : 0),
        ),
      );
    }
    final bossKill = before.currentRoom.type == RoomType.boss ? 1 : 0;
    // Zone trophies granted when a dungeon is fully cleared (push boss → hub).
    final trophies = List<String>.from(next.metaDepth.zoneTrophies);
    if (after.highestDungeonCleared > before.highestDungeonCleared) {
      if (!trophies.contains(before.dungeonId)) {
        trophies.add(before.dungeonId);
      }
    }
    // Daily vault: PUSH clears. Gauntlet clears count in endgame.
    // Farm loops never mint vault progress, including a FARM boss.
    final gauntletVault = before.inGauntlet && endgameUnlocked(before);
    final vaultBump = (!farmLoop && (!before.inGauntlet || gauntletVault))
        ? 1
        : 0;
    // PUSH peaks feed tomorrow's Daily Run floor (not farm / ladders / daily).
    final wasDaily = MetaSystems.isActiveDailyRun(before);
    if (!farmLoop &&
        !before.inGauntlet &&
        !before.inAnyRiftMode &&
        !wasDaily &&
        !before.inWorldBoss) {
      next = _notePushPeak(next, before.currentRoom.floorNumber);
    }
    final keyCleared = before.keystoneRunActive
        ? before.keystoneRunLevel
        : before.hardmodeLevel;
    final hmCleared = keyCleared.clamp(0, Keystone.maxLevel);
    next = ensureWeeklyContract(next);
    var bestTimed = next.metaDepth.dailyBestTimedKey;
    var weekBestTimed = next.metaDepth.weeklyBestTimedKey;
    var preferredKey = next.hardmodeLevel;
    var outcome = next.keystoneOutcome;
    var essence = next.essence;
    final keystoneNotices = <String>[];

    // Keystone boss clear: timed → upgrade + vault score; overtime → depleted.
    if (bossKill > 0 &&
        before.keystoneRunActive &&
        !before.inGauntlet &&
        !farmLoop &&
        before.keystoneOutcome.isEmpty) {
      final timed = before.keystoneTimerMs <= before.keystoneParMs;
      final key = before.keystoneRunLevel;
      if (timed) {
        final bonus = Paragon.scaleEssence(
          next,
          Keystone.timedClearBonus(key),
        );
        essence += bonus;
        preferredKey = min(Keystone.maxLevel, max(preferredKey, key + 1));
        bestTimed = max(bestTimed, key);
        weekBestTimed = max(weekBestTimed, key);
        outcome = 'timed';
        keystoneNotices.add(
          'KEY +$key TIMED · next KEY +$preferredKey · +${bonus}e',
        );
        final monthBest = max(next.metaDepth.monthlyBestTimedKey, key);
        if (monthBest != next.metaDepth.monthlyBestTimedKey) {
          next = next.copyWith(
            metaDepth: next.metaDepth.copyWith(monthlyBestTimedKey: monthBest),
          );
        }
        // Challenge PBs (personal toggles).
        var mdCh = next.metaDepth;
        if (before.challengeBossRush) {
          mdCh = mdCh.copyWith(
            challengeBestBossRushKey: max(mdCh.challengeBestBossRushKey, key),
          );
        }
        if (before.challengeNoFlask) {
          mdCh = mdCh.copyWith(
            challengeBestNoFlaskKey: max(mdCh.challengeBestNoFlaskKey, key),
          );
        }
        if (before.challengeTiny) {
          mdCh = mdCh.copyWith(
            challengeBestTinyKey: max(mdCh.challengeBestTinyKey, key),
          );
        }
        if (mdCh != next.metaDepth) {
          next = next.copyWith(metaDepth: mdCh);
        }
        final md = next.metaDepth;
        final clearMs = before.keystoneTimerMs;
        if (PlayGamesScores.isBetterTimed(
          newKey: key,
          newClearMs: clearMs,
          bestKey: md.seasonBestTimedKey,
          bestClearMs: md.seasonBestTimedClearMs,
        )) {
          next = next.copyWith(
            metaDepth: md.copyWith(
              seasonBestTimedKey: key,
              seasonBestTimedClearMs: clearMs,
            ),
          );
          PlayGamesBridge.noteTimedPb(
            partyName: next.partyName,
            monthKey: next.metaDepth.leaderboardSeasonKey.isNotEmpty
                ? next.metaDepth.leaderboardSeasonKey
                : isoMonthKey(DateTime.now().toUtc()),
            keyLevel: key,
            clearMs: clearMs,
          );
        }
      } else {
        outcome = 'depleted';
        final overMs = before.keystoneTimerMs - before.keystoneParMs;
        keystoneNotices.add(
          'KEY +$key depleted · ${Keystone.formatTimer(overMs)} over par',
        );
      }
    }

    next = next.copyWith(
      essence: essence,
      hardmodeLevel: preferredKey,
      keystoneOutcome: outcome,
      metaDepth: next.metaDepth.copyWith(
        lifetimeFloorClears: next.metaDepth.lifetimeFloorClears + 1,
        lifetimeBossKills: next.metaDepth.lifetimeBossKills + bossKill,
        highestHardmodeCleared: max(
          next.metaDepth.highestHardmodeCleared,
          hmCleared,
        ),
        zoneTrophies: trophies,
        dailyVaultClears: min(
          dailyVaultClearTarget,
          next.metaDepth.dailyVaultClears + vaultBump,
        ),
        dailyBestTimedKey: bestTimed,
        weeklyBestTimedKey: weekBestTimed,
      ),
    );
    next = MetaSystems.evaluateAchievements(next);
    next = syncMetaPayoffs(next);
    LogicNotices.addMetaPayoffs(keystoneNotices);
    return next;
  }

  /// Enters the free, seeded Daily Run — a single floor echo in whichever
  /// dungeon today's UTC date rotates to. Ignores normal unlock gating.
  /// Clearing the floor claims today's reward once and returns to hub.
  static GameState enterDaily(GameState state, {DateTime? now}) =>
      _enterDaily(state, now: now);

  /// One-shot line when a newer build wrote the file. Reading clears it.
  static String? takeSaveRefusal() {
    final message = _saveRefusal;
    _saveRefusal = null;
    return message;
  }

  static String? _saveRefusal;

  static void _noteSaveNeedsUpdate() {
    _saveRefusal = SaveNeedsAppUpdate.message;
  }

  /// True when [raw] is a save this build must not load or rewrite.
  /// Junk text is false so the caller can treat it as a failed parse.
  static bool rawSaveNeedsAppUpdate(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return false;
      return saveVersionOf(Map<String, dynamic>.from(decoded)) >
          GameState.saveVersion;
    } catch (e, st) {
      CrashReport.recordNonFatal(e, st, reason: 'game_logic:raw_save_version');
      return false;
    }
  }

  /// Parses a save this build understands.
  ///
  /// Legacy v1 saves (single `enemy` + stored `battleNumber`) migrate to
  /// the room-based model. A `version` above [GameState.saveVersion] throws
  /// [SaveNeedsAppUpdate] before any migration. Callers must not rewrite
  /// those bytes.
  static GameState stateFromJson(Map<String, dynamic> json) {
    if (saveVersionOf(json) > GameState.saveVersion) {
      _noteSaveNeedsUpdate();
      throw const SaveNeedsAppUpdate();
    }
    final loaded = saveVersionOf(json) <= 1
        ? _migrateV1(json)
        : _backfillLifetimeGold(GameState.fromJson(json));
    final clock = _clock().toUtc();
    final rebuildQuests = MissionBoard.needsQuestBoardRebuild(loaded.missions);
    var next = loaded.missions.isNotEmpty && !rebuildQuests
        ? loaded
        : loaded.copyWith(
            missions: createMissionBoardFor(loaded),
            metaDepth: loaded.metaDepth.copyWith(
              dailyQuestDate: MetaSystems.dailyDateKey(clock),
              questWeekKey: isoWeekKey(clock),
            ),
          );
    next = MissionBoard.ensureDailyQuest(next, now: clock);
    if (next.ascensionLevel > 0) {
      next = next.copyWith(rogueUnlocked: true);
    }
    // KEY is party-max-level endgame — clamp preferred keys before unlock.
    if (!endgameUnlocked(next) &&
        (next.hardmodeLevel > 0 || next.keystoneRunActive)) {
      next = _clearKeystoneRun(next.copyWith(hardmodeLevel: 0));
    }
    // Legacy saves may store hero levels above the hard cap.
    next = _clampHeroLevels(next);
    // Legacy / incomplete dungeon saves: preferred KEY was set but the run
    // never locked — re-begin so combat scaling matches hub KEY preference.
    if (next.inDungeon &&
        !next.inGauntlet &&
        !next.keystoneRunActive &&
        next.hardmodeLevel > 0) {
      next = _beginKeystoneRun(next);
    }
    next = DayMigrate.apply(next, _clock());
    final cleaned = MetaSystems.evaluateAchievements(
      syncSpecUnlocks(
        ensureRogueHero(
          GearService.normalizeVisualSetIds(
            GearService.clampStashToCap(
              unequipIllegalGear(ApexForge.normalizeApexDuplicates(next)),
            ),
          ),
        ),
      ),
    );
    // Load-time cleanups stamp `lastUpdated` like a live action. The away
    // credit measures time away from this field, so it must stay the saved
    // value or a load would erase the player's offline time.
    return cleaned.lastUpdated == loaded.lastUpdated
        ? cleaned
        : cleaned.copyWith(lastUpdated: loaded.lastUpdated);
  }

  /// Which save format this JSON is.
  ///
  /// Saves have written `version` since v2; before that the shape is the tell
  /// (v1 stored a single `enemy`, not an `enemies` list). Reading the field
  /// means a future format change has one place to branch on.
  static int saveVersionOf(Map<String, dynamic> json) {
    final stored = (json['version'] as num?)?.toInt();
    if (stored != null && stored > 0) return stored;
    return json.containsKey('enemies') ? 2 : 1;
  }

  /// Lifetime gold is tracked for achievements / stats. Older saves may
  /// under-count it vs gold already earned; raise it to the smallest honest
  /// floor so gold-milestone achievements stay fair.
  static GameState _backfillLifetimeGold(GameState state) {
    var floor = state.gold;
    for (final d in DungeonCatalog.all) {
      if (d.number <= state.highestDungeonCleared) {
        floor = max(floor, d.unlockPrice);
      }
    }
    if (state.lifetimeGoldEarned >= floor) return state;
    return state.copyWith(lifetimeGoldEarned: floor);
  }

  /// Cap roster levels at [maxHeroLevel] (legacy / bad saves).
  static GameState _clampHeroLevels(GameState state) {
    var dirty = false;
    final roster = <PartyHero>[];
    for (final h in state.heroRoster) {
      if (h.level > maxHeroLevel) {
        dirty = true;
        roster.add(h.copyWith(level: maxHeroLevel, xp: 0));
      } else {
        roster.add(h);
      }
    }
    return dirty ? state.copyWith(heroRoster: roster) : state;
  }

  // —— Save export / import (clipboard JSON, no server) ——————————

  /// Serializes [state] to a JSON string suitable for clipboard export.
  static String exportSaveJson(GameState state) => jsonEncode(state.toJson());

  /// Parses a previously-exported save string. Returns null on any parse
  /// failure so the caller can show a friendly error instead of crashing.
  static GameState? importSaveJson(
    String raw, {
    bool keepCombatRandom = false,
  }) {
    // A probe parse can roll quests and loot. That must not move the
    // generator the next fight uses. Dart's Random cannot be rewound,
    // so the probe borrows a separate one and puts the originals back.
    final logic = keepCombatRandom ? random : null;
    final gear = keepCombatRandom ? EquipmentFactory.random : null;
    if (keepCombatRandom) {
      final probe = Random(0x51A7E);
      random = probe;
      EquipmentFactory.random = probe;
    }
    try {
      final Object? decoded;
      try {
        decoded = jsonDecode(raw);
      } on FormatException catch (e, st) {
        // Not JSON at all (a bad paste or torn bytes). Not a code bug.
        if (kDebugMode) debugPrint('GameLogic.importSaveJson failed: $e\n$st');
        return null;
      }
      if (decoded is! Map<String, dynamic>) return null;
      if (saveVersionOf(decoded) > GameState.saveVersion) {
        _noteSaveNeedsUpdate();
        return null;
      }
      return stateFromJson(decoded);
    } on SaveNeedsAppUpdate {
      _noteSaveNeedsUpdate();
      return null;
    } catch (e, st) {
      // Valid JSON this build failed to migrate: a code bug that hides
      // behind the recovery gate. Crashlytics keeps one line per process.
      if (kDebugMode) debugPrint('GameLogic.importSaveJson failed: $e\n$st');
      CrashReport.recordNonFatal(e, st, reason: 'game_logic:import_save_json');
      return null;
    } finally {
      if (logic != null) {
        random = logic;
        EquipmentFactory.random = gear!;
      }
    }
  }

  static GameState _migrateV1(Map<String, dynamic> json) {
    final battleNumber = (json['battleNumber'] as int?) ?? 1;
    final floorNumber = max(1, battleNumber);
    final floor = DungeonGenerator.generateFloor(floorNumber);
    final room = floor.first;

    final recentLootJson = json['recentLoot'] as List<dynamic>?;
    final unlockedRelicsJson = json['unlockedRelics'] as List<dynamic>?;

    final heroes = (json['heroes'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(PartyHero.fromJson)
        .toList();

    return GameState(
      heroRoster: heroes,
      activeHeroIds: PartyRoleSlots.idsFromHeroesInRoleOrder(heroes, 4),
      enemies: createEnemyGroup(room),
      gold: json['gold'] as int,
      essence: (json['essence'] as int?) ?? 0,
      bossVictories: (json['bossVictories'] as int?) ?? 0,
      lastUpdated: DateTime.parse(json['lastUpdated'] as String),
      offlineSecondsRecovered: (json['offlineSecondsRecovered'] as int?) ?? 0,
      attackBonus: (json['attackBonus'] as int?) ?? 0,
      defenseBonus: (json['defenseBonus'] as int?) ?? 0,
      vitalityBonus: (json['vitalityBonus'] as int?) ?? 0,
      recentLoot: recentLootJson == null
          ? <LootDrop>[]
          : recentLootJson
                .cast<Map<String, dynamic>>()
                .map(LootDrop.fromJson)
                .toList(),
      unlockedRelics: unlockedRelicsJson == null
          ? <String>[]
          : unlockedRelicsJson.cast<String>(),
      currentRoom: room,
      dungeonFloor: floor,
      ascensionLevel: min(
        maxAscensionLevel,
        (json['ascensionLevel'] as int?) ?? 0,
      ),
      equipped: () {
        final map = <EquipmentSlot, EquipmentItem>{};
        if (json['equippedWeapon'] != null) {
          map[EquipmentSlot.weapon] = EquipmentItem.fromJson(
            json['equippedWeapon'] as Map<String, dynamic>,
          );
        }
        if (json['equippedArmor'] != null) {
          map[EquipmentSlot.cloak] = EquipmentItem.fromJson(
            json['equippedArmor'] as Map<String, dynamic>,
          );
        }
        return map;
      }(),
      metaDepth: MetaDepthState(
        unlockedSpecs: [
          for (final s in HeroSpecs.starterUnlocked) s.name,
          for (final h in heroes) h.specId.name,
        ],
      ),
      // Pre-tutorialProgress. Veteran cohort: satisfied steps pay 0.
      tutorialProgress: TutorialProgress.existingGame,
    );
  }

  // —— Starter gear: moved to starter_gear.dart ——
  static GameState fillMissingStarterGear(GameState state) =>
      StarterGear.fillMissingStarterGear(state);
  static GameState unequipIllegalGear(GameState state) =>
      GearService.unequipIllegalGear(state);
  static ArmorType? preferredArmorForSpec(HeroSpecDef spec, int level) =>
      StarterGear.preferredArmorForSpec(spec, level);
  // —— Loot pipeline: moved to loot_pipeline.dart ——
  static int goldPouchBaseGold(int battleNumber) =>
      LootPipeline.goldPouchBaseGold(battleNumber);
  static bool isWalletGoldDrop(LootDrop drop) =>
      LootPipeline.isWalletGoldDrop(drop);
  static List<LootDrop> rollKillLoot(
    int battleNumber, {
    int ascensionLevel = 0,
    int lootFindPercent = 0,
    int hardmodeLevel = 0,
    List<PartyHero>? party,
    String dungeonId = 'sandy',
    EnemyRole enemyRole = EnemyRole.normal,
  }) => LootPipeline.rollKillLoot(
    battleNumber,
    ascensionLevel: ascensionLevel,
    lootFindPercent: lootFindPercent,
    hardmodeLevel: hardmodeLevel,
    party: party,
    dungeonId: dungeonId,
    enemyRole: enemyRole,
  );
  static List<LootDrop> rollRoomChestLoot(GameState state, {Random? random}) =>
      LootPipeline.rollRoomChestLoot(state, random: random);
  static List<LootDrop> rollFloorClearLoot(
    int battleNumber, {
    required RoomType roomType,
  }) => LootPipeline.rollFloorClearLoot(battleNumber, roomType: roomType);
  static List<LootDrop> rollLoot(
    int battleNumber, {
    int ascensionLevel = 0,
    int lootFindPercent = 0,
    int hardmodeLevel = 0,
    List<PartyHero>? party,
    String dungeonId = 'sandy',
    EnemyRole enemyRole = EnemyRole.normal,
    RoomType? roomType,
  }) => LootPipeline.rollLoot(
    battleNumber,
    ascensionLevel: ascensionLevel,
    lootFindPercent: lootFindPercent,
    hardmodeLevel: hardmodeLevel,
    party: party,
    dungeonId: dungeonId,
    enemyRole: enemyRole,
    roomType: roomType,
  );
  static EquipmentItem createEquipment({
    required EquipmentSlot slot,
    required LootRarity rarity,
    required int battleNumber,
    HeroRole? bias,
    ArmorType? preferredArmor,
    SpecRoleTag? roleTag,
    HeroSpecId? lootSpecId,
    String? dungeonId,
    int ascensionLevel = 0,
    int hardmodeLevel = 0,
  }) => LootPipeline.createEquipment(
    slot: slot,
    rarity: rarity,
    battleNumber: battleNumber,
    bias: bias,
    preferredArmor: preferredArmor,
    roleTag: roleTag,
    lootSpecId: lootSpecId,
    dungeonId: dungeonId,
    ascensionLevel: ascensionLevel,
    hardmodeLevel: hardmodeLevel,
  );
  static int itemLevelFor({
    required int battleNumber,
    required LootRarity rarity,
    String? dungeonId,
    int ascensionLevel = 0,
    int hardmodeLevel = 0,
  }) => LootPipeline.itemLevelFor(
    battleNumber: battleNumber,
    rarity: rarity,
    dungeonId: dungeonId,
    ascensionLevel: ascensionLevel,
    hardmodeLevel: hardmodeLevel,
  );
  static int maxAutoSellIlvlCap(GameState state) =>
      LootPipeline.maxAutoSellIlvlCap(state);
  static EquipmentItem scaleSoulboundForAl(
    EquipmentItem item,
    int ascensionLevel,
  ) => LootPipeline.scaleSoulboundForAl(item, ascensionLevel);
  static int lootEssenceValue(LootDrop drop) =>
      LootPipeline.lootEssenceValue(drop);
  static int equipmentEssenceValue(EquipmentItem item) =>
      LootPipeline.equipmentEssenceValue(item);
  static int equipmentGoldValue(EquipmentItem item) =>
      LootPipeline.equipmentGoldValue(item);
  static int treasureGoldBudget(GameState state) =>
      LootPipeline.treasureGoldBudget(state);
  // —— Gear service: moved to gear_service.dart ——
  static const int maxGearStash = GearService.maxGearStash;
  static int maxGearStashFor(GameState state) =>
      GearService.maxGearStashFor(state);
  static GameState stashEquipment(GameState state, EquipmentItem item) =>
      GearService.stashEquipment(state, item);
  static ({GameState state, int overflowEssence, String? overflowName})
  stashEquipmentDetailed(GameState state, EquipmentItem item) =>
      GearService.stashEquipmentDetailed(state, item);
  static EquipmentItem? findGear(GameState state, String id) =>
      GearService.findGear(state, id);
  static EquipmentItem? findStashGear(GameState state, String id) =>
      GearService.findStashGear(state, id);
  static ({int heroIndex, EquipmentSlot slot})? findEquippedLocation(
    GameState state,
    String id,
  ) => GearService.findEquippedLocation(state, id);
  static GameState removeGear(GameState state, String id) =>
      GearService.removeGear(state, id);
  static List<EquipmentSlot> equipTargetsFor(EquipmentItem item) =>
      GearService.equipTargetsFor(item);
  static bool canHeroReceive(
    PartyHero hero,
    EquipmentItem item, {
    required EquipmentSlot slot,
  }) => GearService.canHeroReceive(hero, item, slot: slot);
  static GameState equipFromStash(
    GameState state,
    String itemId, {
    int heroIndex = 0,
    EquipmentSlot? intoSlot,
  }) {
    // Counts for the Daily "Wear upgrades" job only when AUTO EQUIP would
    // have worn this piece on this hero too.
    final upgrade =
        state.gearStash.any((g) => g.id == itemId) &&
        autoEquipWouldWear(state, itemId, heroIndex: heroIndex);
    final next = _seedAutoSellCeilingIfNewSave(
      GearService.equipFromStash(
        state,
        itemId,
        heroIndex: heroIndex,
        intoSlot: intoSlot,
      ),
    );
    final worn =
        upgrade &&
        !identical(next, state) &&
        !next.gearStash.any((g) => g.id == itemId);
    return worn ? applyMissionProgress(next, upgradesWorn: 1) : next;
  }

  /// New saves start at 0 until the first time worn gear changes.
  static GameState _seedAutoSellCeilingIfNewSave(GameState state) {
    if (state.autoSellMaxPower != 0) return state;
    final ceiling = GearCleanup.recommendAutoSellCeiling(state);
    if (ceiling == null) return state;
    return state.copyWith(autoSellMaxPower: ceiling);
  }

  static GameState unequipSlot(
    GameState state,
    EquipmentSlot slot, {
    int heroIndex = 0,
  }) => GearService.unequipSlot(state, slot, heroIndex: heroIndex);
  static GameState sellGear(GameState state, String itemId) =>
      GearService.sellGear(state, itemId);
  static int combineCost(
    EquipmentItem primary,
    EquipmentItem secondary, {
    int combinatorLuck = 0,
  }) => GearService.combineCost(
    primary,
    secondary,
    combinatorLuck: combinatorLuck,
  );
  static List<List<EquipmentSlot>> equipSlotGroups() =>
      GearService.equipSlotGroups();
  static int slotEquipScore(
    PartyHero hero,
    EquipmentItem? item, {
    required EquipmentSlot slot,
    List<EquipmentItem>? pairingStash,
  }) => GearService.slotEquipScore(
    hero,
    item,
    slot: slot,
    pairingStash: pairingStash,
  );
  static int bestPairingOffHandScore(
    PartyHero hero,
    List<EquipmentItem> stash, {
    String? excludeItemId,
  }) => GearService.bestPairingOffHandScore(
    hero,
    stash,
    excludeItemId: excludeItemId,
  );
  static ({EquipmentItem item, int score})? bestPairingOffHand(
    PartyHero hero,
    List<EquipmentItem> stash, {
    String? excludeItemId,
  }) =>
      GearService.bestPairingOffHand(hero, stash, excludeItemId: excludeItemId);
  static int specEquipScore(PartyHero hero, EquipmentItem item) =>
      GearService.specEquipScore(hero, item);
  static int itemBudgetScore(PartyHero hero, EquipmentItem item) =>
      GearService.itemBudgetScore(hero, item);
  static int roleEquipScore(
    HeroRole role,
    EquipmentItem item, {
    HeroSpecId? specId,
    int level = 100,
  }) => GearService.roleEquipScore(role, item, specId: specId, level: level);
  static ({
    int powerDelta,
    int atkDelta,
    int defDelta,
    int vitDelta,
    bool isUpgrade,
    EquipmentSlot intoSlot,
  })
  compareForHero(
    PartyHero hero,
    EquipmentItem candidate, {
    EquipmentSlot? intoSlot,
    List<EquipmentItem>? pairingStash,
  }) => GearService.compareForHero(
    hero,
    candidate,
    intoSlot: intoSlot,
    pairingStash: pairingStash,
  );
  static double roleRelevantStatMass(PartyHero hero, EquipmentItem item) =>
      GearService.roleRelevantStatMass(hero, item);
  static bool emptySlotWorthFilling(
    PartyHero hero,
    EquipmentItem item,
    int score,
  ) => GearService.emptySlotWorthFilling(hero, item, score);
  static bool isMeaningfulEquipUpgrade({
    required PartyHero hero,
    required EquipmentItem item,
    required int curScore,
    required int newScore,
    required bool slotEmpty,
    EquipmentItem? worn,
  }) => GearService.isMeaningfulEquipUpgrade(
    hero: hero,
    item: item,
    curScore: curScore,
    newScore: newScore,
    slotEmpty: slotEmpty,
    worn: worn,
  );
  static List<({int heroIndex, EquipmentSlot slot, String itemId, int delta})>
  planBiSAssignments(GameState state) => GearService.planBiSAssignments(state);
  static int gearPlanSignature(GameState state) =>
      GearService.gearPlanSignature(state);
  static GameState autoEquipBetterGear(GameState state) =>
      autoEquipBetterGearResult(state).state;

  static ({GameState state, int equipped, List<String> names})
  autoEquipBetterGearResult(GameState state) {
    final result = GearService.autoEquipBetterGearResult(state);
    var next = _seedAutoSellCeilingIfNewSave(result.state);
    if (result.equipped > 0) {
      next = applyMissionProgress(next, upgradesWorn: result.equipped);
    }
    if (identical(next, result.state)) return result;
    return (state: next, equipped: result.equipped, names: result.names);
  }

  /// Wear ready upgrades when AUTO EQUIP is on. Ranked GR never swaps mid-run.
  static GameState maybeAutoEquip(GameState state) {
    if (!state.autoEquipUpgrades || state.inGreaterRift) return state;
    if (state.gearStash.isEmpty) return state;
    return autoEquipBetterGearResult(state).state;
  }

  static bool autoEquipWouldWear(
    GameState state,
    String itemId, {
    int? heroIndex,
  }) => GearService.autoEquipWouldWear(state, itemId, heroIndex: heroIndex);

  static bool isBestPlannedStashItem(GameState state, String itemId) =>
      GearService.isBestPlannedStashItem(state, itemId);
  static String formatDelta(int value) => GearService.formatDelta(value);
  static bool canCombine(EquipmentItem primary, EquipmentItem secondary) =>
      GearService.canCombine(primary, secondary);
  static LootRarity mergedRarity(LootRarity primary, LootRarity secondary) =>
      GearService.mergedRarity(primary, secondary);
  static EquipmentItem mergeEquipment(
    EquipmentItem primary,
    EquipmentItem secondary,
  ) => GearService.mergeEquipment(primary, secondary);
  static EquipmentItem previewCombine(
    EquipmentItem primary,
    EquipmentItem secondary,
  ) => GearService.previewCombine(primary, secondary);
  static GameState combineGear(
    GameState state, {
    required String primaryId,
    required String secondaryId,
  }) => GearService.combineGear(
    state,
    primaryId: primaryId,
    secondaryId: secondaryId,
  );
  static ({GameState state, List<LootDrop> resolved}) applyLootDrops(
    GameState state,
    List<LootDrop> drops,
  ) => GearService.applyLootDrops(state, drops);

  static ({GameState state, List<LootDrop> resolved, LootGrantResult receipt})
  grantLoot(GameState state, List<LootDrop> drops) =>
      GearService.grantLoot(state, drops);
  static GameState unstickBagIfNeeded(GameState state) =>
      GearService.unstickBagIfNeeded(state);
  static GameState cleanBagJunk(
    GameState state, {
    bool unstickBag = false,
    bool mergeFirst = true,
    bool manualClean = false,
    Set<String> keepIds = const {},
  }) => GearService.cleanBagJunk(
    state,
    unstickBag: unstickBag,
    mergeFirst: mergeFirst,
    manualClean: manualClean,
    keepIds: keepIds,
  );
  static ({GameState state, int merges}) autoMergeJunk(
    GameState state, {
    int maxMerges = 40,
  }) => GearService.autoMergeJunk(state, maxMerges: maxMerges);

  static List<String> autoMergeKeptNames(GameState state, {int max = 3}) =>
      GearService.autoMergeKeptNames(state, max: max);

  static int autoMergeKeptCount(GameState state) =>
      GearService.autoMergeKeptCount(state);
  static GameState autoSellJunk(GameState state, {bool unstickBag = false}) =>
      GearService.autoSellJunk(state, unstickBag: unstickBag);
  static GameState autoDisassembleJunk(
    GameState state, {
    bool unstickBag = false,
  }) => GearService.autoDisassembleJunk(state, unstickBag: unstickBag);
  static String rarityFilterLabel(int rarityIndex) =>
      GearService.rarityFilterLabel(rarityIndex);
  // —— Offline progress: moved to offline_progress.dart ——
  static Future<OfflineProgressResult> applyOfflineProgressAsync(
    GameState state,
    Duration elapsed, {
    bool clockRolledBack = false,
    int? comebackAwaySec,
  }) => OfflineProgress.applyOfflineProgressAsync(
    state,
    elapsed,
    clockRolledBack: clockRolledBack,
    comebackAwaySec: comebackAwaySec,
  );
  static OfflineProgressResult applyOfflineProgress(
    GameState state,
    Duration elapsed, {
    bool clockRolledBack = false,
    int? comebackAwaySec,
  }) => OfflineProgress.applyOfflineProgress(
    state,
    elapsed,
    clockRolledBack: clockRolledBack,
    comebackAwaySec: comebackAwaySec,
  );
  static GameState applyHubIdleProgress(GameState state, int seconds) =>
      OfflineProgress.applyHubIdleProgress(state, seconds);
  static int offlineFloorBudget(int seconds, {int roomCap = 120}) =>
      OfflineProgress.offlineFloorBudget(seconds, roomCap: roomCap);

  /// Welcome Back: a new PUSH floor they already failed is not this sitting.
  /// Farm the highest cleared floor so the return can finish a floor.
  static GameState returnToClearableFloor(GameState state) =>
      _gameLogicReturnToClearableFloor(state);

  static ({
    GameState state,
    int roomsCleared,
    int kills,
    bool stoppedOnWipe,
    bool farmedSafeFloor,
  })
  simulateSpatialOffline(GameState state, int seconds) =>
      OfflineProgress.simulateSpatialOffline(state, seconds);

  // —— Pets: moved to pet_service.dart ——
  static int hatchPetCost(GameState state) => PetService.hatchPetCost(state);
  static GameState hatchPet(GameState state) => PetService.hatchPet(state);
  static GameState hatchPetWithCinders(GameState state) =>
      PetService.hatchPetWithCinders(state);
  static bool canMergePets(GameState state, String petIdA, String petIdB) =>
      PetService.canMergePets(state, petIdA, petIdB);
  static GameState mergePets(GameState state, String petIdA, String petIdB) =>
      PetService.mergePets(state, petIdA, petIdB);
  static GameState setFavoritePetSpecies(GameState state, String speciesId) =>
      PetService.setFavoritePetSpecies(state, speciesId);
  static int petFrameCost(PetFrame frame) => PetService.petFrameCost(frame);
  static GameState buyPetFrame(GameState state, String petId, PetFrame frame) =>
      PetService.buyPetFrame(state, petId, frame);
  static const int maxPetBondLevel = PetService.maxPetBondLevel;
  static const int maxPetLevel = PetService.maxPetLevel;
  static int bondPetCost(int bondLevel) => PetService.bondPetCost(bondLevel);
  static GameState bondPet(GameState state, String petId) =>
      PetService.bondPet(state, petId);
  static GameState setActivePet(GameState state, String petId) =>
      PetService.setActivePet(state, petId);
  static GameState renamePet(GameState state, String petId, String rawName) =>
      PetService.renamePet(state, petId, rawName);
  static int petLevelUpCost(Pet pet) => PetService.petLevelUpCost(pet);
  static GameState levelUpPet(GameState state, String petId) =>
      PetService.levelUpPet(state, petId);
  static GameState sendPetErrand(
    GameState state,
    String petId,
    int hours, {
    DateTime? now,
  }) => PetService.sendErrand(state, petId, hours, now: now);
  static GameState claimPetErrand(GameState state, {DateTime? now}) =>
      PetService.claimErrand(state, now: now);
  static bool petErrandReady(GameState state, [DateTime? now]) =>
      PetService.errandReady(state, now ?? DateTime.now());
  static bool returnCardWaiting(GameState state, [DateTime? now]) =>
      ComebackChest.isPending(state) || petErrandReady(state, now);

  static GameState buyGoldBagExpansion(GameState state) =>
      RunStashShop.buyGoldExpansion(state);

  static GameState buyCinderBagExpansion(GameState state) =>
      RunStashShop.buyCinderExpansion(state);

  static GameState buyPetShipmentBonus(GameState state, {DateTime? now}) =>
      PetErrandStock.buyShipmentBonus(state, now: now);

  static GameState setFarmIntensity(GameState state, int mult) {
    if (!FarmIntensity.canPick(state, mult)) return state;
    return state.copyWith(
      metaDepth: state.metaDepth.copyWith(farmIntensity: mult),
      farmTryMult: 0,
      lastUpdated: DateTime.now(),
    );
  }

  static GameState startFarmTry(GameState state, int mult) {
    if (!FarmIntensity.canTry(state, mult)) return state;
    return state.copyWith(
      farmTryMult: mult,
      metaDepth: state.metaDepth.copyWith(
        farmTryUsesLeft: state.metaDepth.farmTryUsesLeft - 1,
      ),
      lastUpdated: DateTime.now(),
    );
  }

  static GameState clearFarmTry(GameState state) {
    if (state.farmTryMult == 0) return state;
    return state.copyWith(farmTryMult: 0, lastUpdated: DateTime.now());
  }

  static GameState ensureShopHubOffer(GameState state, {DateTime? now}) =>
      ShopHubOffer.ensureWindow(state, now: now);

  /// Pays a waiting comeback chest and a pet that is already home.
  static GameState claimReturnRewards(GameState state, {DateTime? now}) {
    final chest = ComebackChest.claim(
      state,
      sanctuaryCost: cheapestSanctuaryNextCost(state),
    );
    return PetService.claimErrand(chest, now: now);
  }

  // —— Missions: moved to mission_board.dart ——
  static List<Mission> createMissionBoard({
    required int ascensionLevel,
    int highestDungeonCleared = 0,
    int highestFloorCleared = 1,
    int hardmodeLevel = 0,
    int bountyRung = 0,
    bool endgame = false,
    Random? random,
  }) => MissionBoard.createMissionBoard(
    ascensionLevel: ascensionLevel,
    highestDungeonCleared: highestDungeonCleared,
    highestFloorCleared: highestFloorCleared,
    hardmodeLevel: hardmodeLevel,
    bountyRung: bountyRung,
    endgame: endgame,
    random: random,
  );
  static List<Mission> createMissionBoardFor(
    GameState state, {
    Random? random,
  }) => MissionBoard.createMissionBoardFor(state, random: random);
  static GameState ensureDailyQuest(GameState state, {DateTime? now}) =>
      MissionBoard.ensureDailyQuest(state, now: now);
  static int missionDepthScore({
    required int ascensionLevel,
    int highestDungeonCleared = 0,
    int highestFloorCleared = 1,
    int hardmodeLevel = 0,
  }) => MissionBoard.missionDepthScore(
    ascensionLevel: ascensionLevel,
    highestDungeonCleared: highestDungeonCleared,
    highestFloorCleared: highestFloorCleared,
    hardmodeLevel: hardmodeLevel,
  );
  static Mission createMission({
    required MissionType type,
    required int ascensionLevel,
    int highestDungeonCleared = 0,
    int highestFloorCleared = 1,
    int hardmodeLevel = 0,
    Random? random,
    int slot = 0,
  }) => MissionBoard.createMission(
    type: type,
    ascensionLevel: ascensionLevel,
    highestDungeonCleared: highestDungeonCleared,
    highestFloorCleared: highestFloorCleared,
    hardmodeLevel: hardmodeLevel,
    random: random,
    slot: slot,
  );
  static Mission rollReplacementMission(
    GameState state, {
    MissionType? avoid,
    int slot = 0,
    Random? random,
  }) => MissionBoard.rollReplacementMission(
    state,
    avoid: avoid,
    slot: slot,
    random: random,
  );
  static GameState applyMissionProgress(
    GameState state, {
    int enemiesDefeated = 0,
    int bossesCleared = 0,
    int goldEarned = 0,
    int floorsCleared = 0,
    int elitesDefeated = 0,
    int timedKeys = 0,
    int gauntletFloors = 0,
    int riftClears = 0,
    int greaterRiftClears = 0,
    int ashenClears = 0,
    int chestsOpened = 0,
    int flasksUsed = 0,
    int flawlessFloors = 0,
    int upgradesWorn = 0,
  }) => MissionBoard.applyMissionProgress(
    state,
    enemiesDefeated: enemiesDefeated,
    bossesCleared: bossesCleared,
    goldEarned: goldEarned,
    floorsCleared: floorsCleared,
    elitesDefeated: elitesDefeated,
    timedKeys: timedKeys,
    gauntletFloors: gauntletFloors,
    riftClears: riftClears,
    greaterRiftClears: greaterRiftClears,
    ashenClears: ashenClears,
    chestsOpened: chestsOpened,
    flasksUsed: flasksUsed,
    flawlessFloors: flawlessFloors,
    upgradesWorn: upgradesWorn,
  );
  static GameState claimMission(
    GameState state,
    String missionId, {
    DateTime? now,
  }) => MissionBoard.claimMission(state, missionId, now: now);

  // —— Encounter budget: moved to encounter_factory.dart ——
  static ({int attack, int hp, int gold}) roomCombatBudget(
    DungeonRoom room, {
    String? dungeonId,
    int hardmodeLevel = 0,
    int ascensionLevel = 0,
    double gearPressure = 1.0,
  }) => EncounterFactory.roomCombatBudget(
    room,
    dungeonId: dungeonId,
    hardmodeLevel: hardmodeLevel,
    ascensionLevel: ascensionLevel,
    gearPressure: gearPressure,
  );
  static double appliedGearPressure(
    double gearPressure, {
    required int level,
    int ascensionLevel = 0,
  }) => EncounterFactory.appliedGearPressure(
    gearPressure,
    level: level,
    ascensionLevel: ascensionLevel,
  );
  static double partyGearPressure(GameState state) =>
      EncounterFactory.partyGearPressure(state);
  static int xpPoolForLevel(int level) =>
      EncounterFactory.xpPoolForLevel(level);

  /// 0–1 fill toward the next hero level.
  static double xpProgress(PartyHero hero) {
    final need = xpPoolForLevel(hero.level);
    if (need <= 0) return 0;
    return (hero.xp / need).clamp(0.0, 1.0);
  }

  static int xpForEnemy(EnemyUnit enemy) => EncounterFactory.xpForEnemy(enemy);
  static double xpOverlevelMul(int heroLevel, int enemyLevel) =>
      EncounterFactory.xpOverlevelMul(heroLevel, enemyLevel);
  static double xpCatchUpMul(int heroLevel, int partyMeanLevel) =>
      EncounterFactory.xpCatchUpMul(heroLevel, partyMeanLevel);
  static GameState awardPartyXp(
    GameState state,
    int amount, {
    int? enemyLevel,
  }) => EncounterFactory.awardPartyXp(state, amount, enemyLevel: enemyLevel);
  static GameState awardEnemyKillXp(GameState state, EnemyUnit enemy) =>
      EncounterFactory.awardEnemyKillXp(state, enemy);
  static List<EnemyUnit> createEnemyGroup(
    DungeonRoom room, {
    String? dungeonId,
    bool bossRush = false,
    double threatScale = 1.0,
    int hardmodeLevel = 0,
    int ascensionLevel = 0,
    double gearPressure = 1.0,
    GameState? fromState,
  }) => EncounterFactory.createEnemyGroup(
    room,
    dungeonId: dungeonId,
    bossRush: bossRush,
    threatScale: threatScale,
    hardmodeLevel: hardmodeLevel,
    ascensionLevel: ascensionLevel,
    gearPressure: gearPressure,
    fromState: fromState,
  );

  // —— Apex crafting: moved to apex_forge.dart ——
  static int craftMatCount(GameState state, String matId) =>
      ApexForge.craftMatCount(state, matId);
  static bool canAffordCraftCosts(GameState state, Map<String, int> costs) =>
      ApexForge.canAffordCraftCosts(state, costs);
  static GameState grantBossCraftMats(
    GameState state, {
    required bool clearedBoss,
  }) => ApexForge.grantBossCraftMats(state, clearedBoss: clearedBoss);
  static bool hasApexWeaponRank1(
    GameState state,
    HeroClassId classId,
    SpecRoleTag role,
  ) => ApexForge.hasApexWeaponRank1(state, classId, role);
  static bool canCraftApex(
    GameState state, {
    required HeroClassId classId,
    required SpecRoleTag role,
    required EquipmentSlot slot,
  }) => ApexForge.canCraftApex(state, classId: classId, role: role, slot: slot);
  static GameState craftApex(
    GameState state, {
    required HeroClassId classId,
    required SpecRoleTag role,
    required EquipmentSlot slot,
  }) => ApexForge.craftApex(state, classId: classId, role: role, slot: slot);
  static bool canUpgradeApex(GameState state, String itemId) =>
      ApexForge.canUpgradeApex(state, itemId);
  static GameState normalizeApexDuplicates(GameState state) =>
      ApexForge.normalizeApexDuplicates(state);
  static EquipmentItem? ownedApexPiece(GameState state, String pieceId) =>
      ApexForge.findOwnedApex(state, pieceId);
  static Map<String, int> apexMaterialGain(GameState before, GameState after) =>
      ApexForge.materialGain(before, after);
  static GameState upgradeApex(GameState state, String itemId) =>
      ApexForge.upgradeApex(state, itemId);
  static GameState equipFromApexVault(
    GameState state,
    String itemId, {
    int? heroIndex,
    EquipmentSlot? intoSlot,
  }) => _seedAutoSellCeilingIfNewSave(
    ApexForge.equipFromApexVault(
      state,
      itemId,
      heroIndex: heroIndex,
      intoSlot: intoSlot,
    ),
  );
  static GameState moveBagApexToVault(GameState state, String itemId) =>
      ApexForge.moveBagApexToVault(state, itemId);
  static ApexAutoEquipResult autoEquipAllApexVault(GameState state) =>
      ApexForge.autoEquipAllApexVault(state);
  static GameState setApexCraftGoal(
    GameState state, {
    required HeroClassId classId,
    required SpecRoleTag role,
    required EquipmentSlot slot,
  }) => ApexForge.setApexCraftGoal(
    state,
    classId: classId,
    role: role,
    slot: slot,
  );
  static GameState setApexTargetMat(GameState state, String matId) =>
      ApexForge.setApexTargetMat(state, matId);
  static GameState clearApexTargetMatOverride(GameState state) =>
      ApexForge.clearApexTargetMatOverride(state);
  static String? resolveApexTargetMatId(GameState state) =>
      ApexForge.resolveTargetMatId(state);
  static int apexBossesUntilTargetGrant(GameState state) =>
      ApexForge.bossesUntilTargetGrant(state);
  static String? apexEquipBlockReason(
    GameState state,
    String itemId, {
    int? heroIndex,
  }) => ApexForge.equipBlockReason(state, itemId, heroIndex: heroIndex);
  static int? apexBestHeroIndexForItem(GameState state, EquipmentItem item) =>
      ApexForge.bestHeroIndexForApex(state, item);
  static List<MapEntry<String, int>> apexSortedMatShortages(
    GameState state, {
    required HeroClassId classId,
    required SpecRoleTag role,
    required EquipmentSlot slot,
    int rank = 1,
    int fromRank = 0,
  }) => ApexForge.sortedMatShortages(
    state,
    classId: classId,
    role: role,
    slot: slot,
    rank: rank,
    fromRank: fromRank,
  );
  static Map<EquipmentSlot, EquipmentItem> keepApexOnly(PartyHero h) =>
      ApexForge.keepApexOnly(h);

  // —— Market and flasks: moved to market_service.dart ——
  static bool canUseConsumable(GameState state) =>
      MarketService.canUseConsumable(state);

  /// Drinks a flask (or bandage). In the cave it counts for the Daily
  /// "Use flasks" job.
  static GameState useConsumable(GameState state, {int? heroIndex}) {
    final next = MarketService.useConsumable(state, heroIndex: heroIndex);
    if (identical(next, state) || !state.inDungeon) return next;
    return applyMissionProgress(next, flasksUsed: 1);
  }

  static bool isBandageConsumable(EquipmentItem item) =>
      MarketService.isBandageConsumable(item);
  static int marketFlaskCost(GameState state) =>
      MarketService.marketFlaskCost(state);
  static EquipmentItem createMarketFlask({int salt = 0}) =>
      MarketService.createMarketFlask(salt: salt);
  static GameState buyMarketFlask(GameState state, {int salt = 0}) =>
      MarketService.buyMarketFlask(state, salt: salt);
  static GameState buyMarketFlasks(GameState state, {int count = 3}) =>
      MarketService.buyMarketFlasks(state, count: count);
  static int marketBandageCost(GameState state) =>
      MarketService.marketBandageCost(state);
  static EquipmentItem createMarketBandage({int salt = 0}) =>
      MarketService.createMarketBandage(salt: salt);
  static GameState buyMarketBandage(GameState state, {int salt = 0}) =>
      MarketService.buyMarketBandage(state, salt: salt);

  // —— Market gear listings (AH-style) ——
  static GameState ensureMarketListings(GameState state, {int? nowMs}) =>
      MarketListingsService.ensureFresh(state, nowMs: nowMs);
  static GameState buyMarketListing(GameState state, String listingId) =>
      MarketListingsService.buyListing(state, listingId);
  static GameState refreshMarketListingsPaid(GameState state, {int? nowMs}) =>
      MarketListingsService.paidRefresh(state, nowMs: nowMs);
  static int marketListingsPaidRefreshCost(GameState state) =>
      MarketListingsService.paidRefreshCost(state);
}

/// Snapshot of what AFK time awarded on a single apply.
///
/// Player contract ([ChaseContract] / offline Up next): **1 wow headline**,
/// **≤3 highlight rows**, then Up next via [ChaseContract] in the UI.
class OfflineProgressResult {
  const OfflineProgressResult({
    required this.state,
    required this.secondsApplied,
    required this.goldGained,
    required this.essenceGained,
    required this.roomsCleared,
    required this.highestFloorDelta,
    required this.bossDelta,
    this.levelsGained = 0,
    this.gearFinds = 0,
    this.rareFinds = 0,
    this.kills = 0,
    this.bestDrop = '',
    this.stoppedOnWipe = false,
    this.farmedSafeFloor = false,
    this.wasInDungeon = false,
    this.autoEnteredCave = false,
    this.secondsAway = 0,
    this.hubChestCapSec = 0,
    this.awayGoldMultiplied = false,
    this.materialsGained = const <String, int>{},
    this.newFinds = const <EquipmentItem>[],
  });

  static const int maxHighlightRows = 3;

  /// New pieces Welcome Back rolls out one at a time. Rarest first.
  static const int maxRevealFinds = 5;

  final GameState state;
  final int secondsApplied;
  final int goldGained;
  final int essenceGained;
  final int roomsCleared;
  final int highestFloorDelta;
  final int bossDelta;
  final int levelsGained;
  final int gearFinds;

  /// Rare or better pieces gained while away. A subset of new gear.
  final int rareFinds;

  /// Enemies the catch-up sim killed. 0 on a hub rest.
  final int kills;

  /// Name of the rarest new piece. Empty when nothing new landed.
  final String bestDrop;

  /// The catch-up ended because a hunt wipe sent the party home.
  final bool stoppedOnWipe;

  /// Two misses on a new floor, so the closed app farmed the floor below.
  final bool farmedSafeFloor;

  /// True when AFK started mid-dungeon (SpatialCombat catch-up), not hub.
  /// Also true when [autoEnteredCave] sent a hub absence into the last cave.
  final bool wasInDungeon;

  /// Hub was closed with Fight the last cave on, so the sim entered that cave.
  final bool autoEnteredCave;

  /// Real absence. [secondsApplied] is the credited slice (hub chest or 8h fight).
  final int secondsAway;

  /// Hub sanctuary chest length. 0 on a dungeon catch-up.
  final int hubChestCapSec;

  /// Scroll of Rest or Forever Rest already multiplied [goldGained].
  final bool awayGoldMultiplied;

  /// Craft materials gained while away, keyed by material id. Empty on a hub rest.
  final Map<String, int> materialsGained;

  /// The rarest new pieces from this absence, at most [maxRevealFinds],
  /// rarest first. [gearFinds] is the full count. Display only.
  final List<EquipmentItem> newFinds;

  /// Welcome Back line for [materialsGained]. Empty when nothing dropped.
  String get materialsLine => ApexForge.materialGainLine(materialsGained);

  /// Optional rewarded ad on this card. Triples this trip's gold and essence
  /// (gold at least 30 minutes of hub income).
  /// Hidden before the first boss, when Rest already multiplied the gold,
  /// and for ad-free or Forever Rest.
  bool get welcomeBackAdOffer {
    if ((goldGained <= 0 && essenceGained <= 0) || awayGoldMultiplied) {
      return false;
    }
    final md = state.metaDepth;
    if (md.hasVipPerks || AdBoost.hasPerm(md, AdBoost.permRest)) return false;
    return GameLogic.showDailyChase(state);
  }

  String get welcomeBackAdLabel => AdOffer.welcomeLabel;

  /// Clock shown on Welcome Back. The real absence when the chest stopped.
  int get awayForSeconds =>
      hubChestStopped && secondsAway > 0 ? secondsAway : secondsApplied;

  /// Hub gold filled the chest and later time paid nothing.
  bool get hubChestStopped =>
      !wasInDungeon && hubChestCapSec > 0 && secondsAway > hubChestCapSec;

  /// Hours named on the hub chest. Hand-built results use the live 12h cap.
  int get hubChestHours =>
      (hubChestCapSec > 0 ? hubChestCapSec : 12 * 3600) ~/ 3600;

  bool get foughtWhileAway =>
      wasInDungeon &&
      (roomsCleared > 0 ||
          highestFloorDelta > 0 ||
          bossDelta > 0 ||
          levelsGained > 0 ||
          gearFinds > 0);

  /// Why the catch-up stopped, when the cap or a wipe cut it short.
  String get stopReason {
    if (stoppedOnWipe) return 'Stopped on a wipe';
    if (wasInDungeon && secondsAway > secondsApplied && secondsApplied > 0) {
      final hours = secondsApplied ~/ 3600;
      return 'Stopped at the ${hours}h fight cap';
    }
    if (hubChestStopped) {
      return 'Stopped when the chest filled';
    }
    return '';
  }

  /// Floors, kills, levels, best drop, and why the catch-up stopped.
  String get awayReport {
    final bits = <String>[];
    if (roomsCleared > 0) {
      bits.add(roomsCleared == 1 ? '1 floor' : '$roomsCleared floors');
    }
    if (kills > 0) bits.add(kills == 1 ? '1 kill' : '$kills kills');
    if (levelsGained > 0) {
      bits.add(levelsGained == 1 ? '1 level' : '$levelsGained levels');
    }
    if (bestDrop.isNotEmpty) bits.add('Best $bestDrop');
    final why = stopReason;
    if (why.isNotEmpty) bits.add(why);
    return bits.join(' · ');
  }

  /// One honest line: the cave keeps fighting, the hub pays gold.
  String get afkWhereLine {
    if (autoEnteredCave) {
      return 'Left the hub · your party kept fighting in the last cave';
    }
    if (wasInDungeon) {
      return 'Left mid-dungeon · your party kept fighting';
    }
    return 'Rested at the hub · gold fills for $hubChestHours hours, then stops · essence after 10 min · your party keeps fighting in a cave';
  }

  /// Banner + Welcome Back share this gate.
  /// Gold / clears show even under 20s; other rewards need ≥20s away.
  /// A cave that was held for at least a minute still opens the card when
  /// nothing finished. The hub with no payout stays quiet.
  bool get hasSummary {
    final earned =
        goldGained > 0 ||
        essenceGained > 0 ||
        roomsCleared > 0 ||
        highestFloorDelta > 0 ||
        bossDelta > 0 ||
        levelsGained > 0 ||
        gearFinds > 0 ||
        materialsGained.isNotEmpty;
    if (!earned) return wasInDungeon && secondsApplied >= 60;
    if (goldGained > 0 ||
        roomsCleared > 0 ||
        bossDelta > 0 ||
        highestFloorDelta > 0 ||
        materialsGained.isNotEmpty) {
      return true;
    }
    return secondsApplied >= 20;
  }

  /// Compact hub banner — wow + away time (no number dump).
  String get headline {
    final away = formatOfflineDuration(secondsApplied);
    if (!hasSummary) {
      return wasInDungeon ? 'Dungeon held · Away $away' : 'Away $away';
    }
    if (bossDelta > 0) {
      return bossDelta == 1
          ? 'Boss fell · Away $away'
          : 'Bosses fell · Away $away';
    }
    if (farmedSafeFloor) return 'Farmed the safe floor · Away $away';
    if (levelsGained > 0) return 'Party grew · Away $away';
    if (wasInDungeon) {
      final held = !foughtWhileAway && goldGained == 0 && essenceGained == 0;
      return held ? 'Dungeon held · Away $away' : 'Party fought · Away $away';
    }
    if (hubChestStopped) return 'Gold full · stopped at ${hubChestHours}h';
    return 'Gold while away · Away $away';
  }

  /// Dialog lead — single feeling sentence (not a stat list).
  String get welcomeLead => _welcomeLeadCore;

  String get _welcomeLeadCore {
    if (bossDelta > 0) {
      // Before the first Ascend, TODAY is one cave. Naming Ascend here
      // sends a new player at the prestige button.
      if (state.ascensionLevel == 0 ||
          state.ascensionLevel >= GameLogic.maxAscensionLevel) {
        return bossDelta == 1
            ? 'A boss fell while you were away.'
            : '$bossDelta bosses fell while you were away.';
      }
      return bossDelta == 1
          ? 'A boss fell while you were away. Rebirth is a step closer.'
          : '$bossDelta bosses fell while you were away. Rebirth is closer.';
    }
    if (levelsGained > 0) {
      return levelsGained == 1
          ? 'Your party gained a level while you were away.'
          : 'Your party gained $levelsGained levels while you were away.';
    }
    if (farmedSafeFloor) {
      return 'Your party farmed the safe floor while the app was closed.';
    }
    if (foughtWhileAway) {
      if (highestFloorDelta > 0) {
        return highestFloorDelta == 1
            ? 'Your party pushed a floor while you were gone.'
            : 'Your party pushed +$highestFloorDelta floors while you were gone.';
      }
      if (roomsCleared > 0) {
        return roomsCleared == 1
            ? 'Your party cleared a floor while you were away.'
            : 'Your party cleared $roomsCleared floors while you were away.';
      }
      if (gearFinds > 0) {
        return gearFinds == 1
            ? 'Your party found new gear in the dungeon while you were away.'
            : 'Your party found gear in the dungeon while you were away.';
      }
    }
    if (wasInDungeon) {
      if (goldGained > 0) {
        return 'Your party kept fighting the dungeon and earned '
            '${groupedCount(goldGained)} gold while you were away.';
      }
      if (essenceGained > 0) {
        return 'Your party kept fighting the dungeon while you were away.';
      }
      return 'Your party held the dungeon floor while you were away.';
    }
    if (gearFinds > 0) {
      return gearFinds == 1
          ? 'Your party found new gear while you were away.'
          : 'Your party found gear while you were away.';
    }
    if (goldGained > 0) {
      if (hubChestStopped) {
        return 'Gold filled for $hubChestHours hours and then stopped. '
            'Your party earned ${groupedCount(goldGained)} gold.';
      }
      return 'Your party earned ${groupedCount(goldGained)} gold while you were away.';
    }
    if (essenceGained > 0) {
      return 'Your party earned ${groupedCount(essenceGained)} essence '
          'while you were away.';
    }
    return 'Welcome back.';
  }

  /// First line on Welcome Back: floors, rare gear, gold. Null when none landed.
  String? get lootLead {
    final bits = <String>[];
    if (roomsCleared > 0) {
      bits.add(
        roomsCleared == 1 ? '1 floor cleared' : '$roomsCleared floors cleared',
      );
    }
    if (rareFinds > 0) {
      bits.add(
        rareFinds == 1 ? '1 rare in the bag' : '$rareFinds rare in the bag',
      );
    } else if (gearFinds > 0) {
      bits.add(
        gearFinds == 1
            ? '1 new piece in the bag'
            : '$gearFinds new pieces in the bag',
      );
    }
    if (goldGained > 0) {
      bits.add('${groupedCount(goldGained)} gold');
    }
    if (bits.isEmpty) return null;
    return bits.join(' · ');
  }

  static String groupedCount(int n) {
    final negative = n < 0;
    final s = n.abs().toString();
    final buf = StringBuffer();
    if (negative) buf.write('-');
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  /// Top reward rows for the welcome dialog — bosses / levels first.
  List<(String, String)> get highlightRows {
    final ranked = <(int priority, String label, String value)>[];
    if (bossDelta > 0) {
      ranked.add((0, 'Bosses defeated', '$bossDelta'));
    }
    if (levelsGained > 0) {
      ranked.add((1, 'Party levels', '+$levelsGained'));
    }
    if (gearFinds > 0) {
      ranked.add((2, 'New gear', '+$gearFinds'));
    }
    if (highestFloorDelta > 0) {
      ranked.add((3, 'Floor progress', '+$highestFloorDelta'));
    }
    if (roomsCleared > 0) {
      ranked.add((4, 'Floors cleared', '$roomsCleared'));
    }
    if (essenceGained > 0) {
      ranked.add((5, 'Essence earned', '+$essenceGained'));
    }
    if (goldGained > 0) {
      final goldValue = hubChestStopped
          ? '+${groupedCount(goldGained)}g · full'
          : '+${groupedCount(goldGained)}g';
      ranked.add((6, wasInDungeon ? 'Combat gold' : 'Gold', goldValue));
    }
    ranked.sort((a, b) => a.$1.compareTo(b.$1));
    final take =
        maxHighlightRows + state.metaDepth.offlineHighlightBonus.clamp(0, 3);
    return [for (final row in ranked.take(take)) (row.$2, row.$3)];
  }

  static String formatOfflineDuration(int seconds) {
    if (seconds < 60) return '${seconds}s';
    if (seconds < 3600) {
      final m = seconds ~/ 60;
      final s = seconds % 60;
      return s == 0 ? '${m}m' : '${m}m ${s}s';
    }
    if (seconds >= 48 * 3600) {
      final d = seconds ~/ 86400;
      final h = (seconds % 86400) ~/ 3600;
      return h == 0 ? '${d}d' : '${d}d ${h}h';
    }
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }
}

enum PartyUpgradeType {
  attack,
  defense,
  vitality,
  moveSpeed,
  attackSpeed,
  crit,
  mastery,
}

/// How much wallet gold a FORGE GOLD row spends when tapped.
/// How much one FORGE tap buys. [x10] is up to ten buys at the usual
/// per-buy price (fewer when the wallet runs out). Not saved; the forge
/// opens on [one]. New values are appended, never reordered.
enum ForgeGoldSpendMode { one, pct5, pct25, pct50, pct100, x10 }

extension ForgeGoldSpendModeLabels on ForgeGoldSpendMode {
  String get chipLabel => switch (this) {
    ForgeGoldSpendMode.one => '×1',
    ForgeGoldSpendMode.pct5 => '5%',
    ForgeGoldSpendMode.pct25 => '25%',
    ForgeGoldSpendMode.pct50 => '50%',
    ForgeGoldSpendMode.pct100 => '100%',
    ForgeGoldSpendMode.x10 => '×10',
  };

  /// Most buys one tap makes; null means the gold budget is the only cap.
  int? get maxBuys => switch (this) {
    ForgeGoldSpendMode.one => 1,
    ForgeGoldSpendMode.x10 => 10,
    _ => null,
  };
}
