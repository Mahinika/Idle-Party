import 'dart:math';

import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/relics.dart';
import 'package:idle_party/core/shop_catalog.dart';
import 'package:idle_party/models/class_ability.dart';
import 'package:idle_party/models/dungeon_def.dart';
import 'package:idle_party/models/equip_stat_weights.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/models/loot.dart';

import '../sim_harness.dart';
import 'port_json.dart';

/// Balance export for the Godot port.
///
/// Dumps the game's tables and sampled formula outputs to JSON without
/// changing a single value. Godot reads these files instead of retyping
/// numbers, and the Godot port's own tests check that its formulas give the
/// same outputs as the `curves.json` samples.
///
/// Files (under `$PORT_OUT/balance/`):
/// - `specs.json`      31 specs: role, resource, armor, ranges, stats, weights
/// - `abilities.json`  every class ability with its cast gate
/// - `dungeons.json`   zones, bosses, unlock price and level
/// - `relics.json`     relic effects and per-tier value
/// - `shop.json`       product ids and offer shapes (ids must not change)
/// - `curves.json`     formula outputs over input grids (XP, item level, ...)
/// - `enemies.json`    generated enemy groups per zone and floor
/// - `dart_hash.json`  `String.hashCode` of ids used as RNG seeds
/// - `dart_random.json` Dart `Random(seed)` output vectors
/// - `constants.json`  caps and fixed numbers the formulas lean on
Map<String, Object?> buildBalanceExport() {
  return <String, Object?>{
    'specs.json': _specs(),
    'abilities.json': _abilities(),
    'dungeons.json': _dungeons(),
    'relics.json': _relics(),
    'shop.json': _shop(),
    'curves.json': _curves(),
    'enemies.json': _enemies(),
    'dart_hash.json': _dartHash(),
    'dart_random.json': _dartRandom(),
    'constants.json': _constants(),
  };
}

/// Writes every export file and returns their paths.
List<String> writeBalanceExport() {
  final export = buildBalanceExport();
  return [
    for (final e in export.entries)
      writePortJson('balance/${e.key}', <String, Object?>{
        'formatVersion': portFormatVersion,
        'data': e.value,
      }).path,
  ];
}

Map<String, Object?> _weights(EquipStatWeights w) => <String, Object?>{
      'str': w.str,
      'agi': w.agi,
      'sta': w.sta,
      'intel': w.intel,
      'spi': w.spi,
      'sp': w.sp,
      'armor': w.armor,
      'crit': w.crit,
      'aspd': w.aspd,
      'move': w.move,
      'mp5': w.mp5,
      'flatAtk': w.flatAtk,
    };

List<Object?> _specs() => [
      for (final s in HeroSpecs.all)
        <String, Object?>{
          'id': s.id.name,
          'classId': s.classId.name,
          'name': s.name,
          'shortLabel': s.shortLabel,
          'roleTag': s.roleTag.name,
          'resource': s.resource.name,
          'gearAffinity': s.gearAffinity.name,
          'armorTypes': [for (final a in s.armorTypes) a.name]..sort(),
          'ranged': s.ranged,
          'preferredRange': s.preferredRange,
          'attackRange': s.attackRange,
          'startingStats': s.startingStats.toJson(),
          'defaultName': s.defaultName,
          'statWeights': _weights(EquipStatWeights.forSpec(s)),
        },
    ];

Map<String, Object?> _gate(AbilityGate g) => <String, Object?>{
      'packMin': g.packMin,
      'executeHpFrac': g.executeHpFrac,
      'comboMin': g.comboMin,
      'minRange': g.minRange,
      'maxRange': g.maxRange,
      'minRangeMul': g.minRangeMul,
      'maxRangeMul': g.maxRangeMul,
      'maxRangePad': g.maxRangePad,
      'maintainDot': g.maintainDot,
      'holdLongCdOnTrash': g.holdLongCdOnTrash,
      'hotStreakOnly': g.hotStreakOnly,
      'hotStreakBlocks': g.hotStreakBlocks,
      'casterHpMax': g.casterHpMax,
      'requireFocus': g.requireFocus,
      'needClearCorridor': g.needClearCorridor,
      'notQueued': g.notQueued,
      'peelRange': g.peelRange,
      'peelScanRange': g.peelScanRange,
      'nearbyRadius': g.nearbyRadius,
      'nearPackLeader': g.nearPackLeader,
      'anyCombatWindow': g.anyCombatWindow,
      'needsPomTarget': g.needsPomTarget,
      'needsPiTarget': g.needsPiTarget,
      'needsPainTarget': g.needsPainTarget,
      'needsPenance': g.needsPenance,
      'arcaneChargesMin': g.arcaneChargesMin,
      'sliceAndDiceMin': g.sliceAndDiceMin,
      'focusRootMax': g.focusRootMax,
      'skipIfBleedAbove': g.skipIfBleedAbove,
      'skipIfBeaconAbove': g.skipIfBeaconAbove,
      'sunderRefresh': g.sunderRefresh,
      'livingBombRefresh': g.livingBombRefresh,
      'sliceAndDiceRefresh': g.sliceAndDiceRefresh,
      'fortitudeRefresh': g.fortitudeRefresh,
      'atkShoutRefresh': g.atkShoutRefresh,
    };

List<Object?> _abilities() => [
      for (final a in ClassKits.all)
        <String, Object?>{
          'id': a.id.name,
          'gearAffinity': a.gearAffinity.name,
          'specId': a.specId?.name,
          'name': a.name,
          'shortLabel': a.shortLabel,
          'unlockLevel': a.unlockLevel,
          'cooldown': a.cooldown,
          'resourceCost': a.resourceCost,
          'requiresShield': a.requiresShield,
          'showInHud': a.showInHud,
          'effect': a.effect.name,
          'tier': a.tier.name,
          'coeff': a.coeff,
          'boltStyle': a.boltStyle?.name,
          'fireMode': a.fireMode.name,
          'resolvedFireMode': a.resolvedFireMode.name,
          'runnerMayCast': a.runnerMayCast,
          'gate': _gate(a.gate),
          'customId': a.customId.name,
          'selfBuffKind': a.selfBuffKind?.name,
          'selfBuffDuration': a.selfBuffDuration,
          'aoeShape': a.aoeShape?.name,
          'usesSpellPower': a.usesSpellPower,
          'castDelaySeconds': a.castDelaySeconds,
          'passiveOutMul': a.passiveOutMul,
          'passiveInMul': a.passiveInMul,
          'passiveHealMul': a.passiveHealMul,
          'passiveHasteMul': a.passiveHasteMul,
          'passiveRootBonus': a.passiveRootBonus,
          'innerFire': a.innerFire,
          'summonCount': a.summonCount,
          'summonDuration': a.summonDuration,
          'summonAtkScale': a.summonAtkScale,
          'summonName': a.summonName,
          'summonIdPrefix': a.summonIdPrefix,
          'summonHasteSeconds': a.summonHasteSeconds,
        },
    ];

List<Object?> _dungeons() => [
      for (final d in DungeonCatalog.all)
        <String, Object?>{
          'number': d.number,
          'id': d.id,
          'name': d.name,
          'layout': d.layout.name,
          'bossId': d.bossId,
          'bossName': d.bossName,
          'unlockPrice': d.unlockPrice,
          'unlockHeroLevel': sample(() => DungeonCatalog.unlockHeroLevel(d)),
        },
    ];

List<Object?> _relics() => [
      for (final r in RelicCatalog.all)
        <String, Object?>{
          'id': r.id,
          'name': r.name,
          'effect': r.effect.name,
          'perTier': r.perTier,
        },
    ];

Map<String, Object?> _shop() => <String, Object?>{
      'offered': [
        for (final i in ShopCatalog.offered)
          <String, Object?>{
            'id': i.id,
            'name': i.name,
            'kind': i.kind.name,
            'boostHours': i.boostHours,
            'oneTime': i.oneTime,
            'bagSlots': i.bagSlots,
            'permMask': i.permMask,
            'cinderGrant': i.cinderGrant,
          },
      ],
      'playChargeableIds': ShopCatalog.playChargeableIds.toList()..sort(),
      'shelfAlwaysIds': ShopCatalog.shelfAlwaysIds.toList()..sort(),
      'retiredProductIds': ShopCatalog.retiredProductIds.toList()..sort(),
    };

List<int> _range(int from, int to) => [for (var i = from; i <= to; i++) i];

Map<String, Object?> _grid(List<int> inputs, Object? Function(int) f) =>
    <String, Object?>{for (final i in inputs) '$i': sample(() => f(i))};

Map<String, Object?> _curves() {
  const levelProbe = <int>[1, 2, 5, 10, 15, 20, 30, 40, 50, 60, 70, 80, 90, 100];
  final dungeonIds = [for (final d in DungeonCatalog.all) d.id];
  const tracks = <String>['gold', 'xp', 'power', 'vitality', 'defense'];

  return <String, Object?>{
    'xpPoolForLevel': _grid(_range(1, GameLogic.maxHeroLevel), GameLogic.xpPoolForLevel),
    'xpOverlevelMul': <String, Object?>{
      for (final h in levelProbe)
        '$h': _grid(levelProbe, (e) => GameLogic.xpOverlevelMul(h, e)),
    },
    'xpCatchUpMul': <String, Object?>{
      for (final h in levelProbe)
        '$h': _grid(levelProbe, (m) => GameLogic.xpCatchUpMul(h, m)),
    },
    // itemLevelFor[dungeon][rarity][battleNumber]
    'itemLevelFor': <String, Object?>{
      for (final id in dungeonIds)
        id: <String, Object?>{
          for (final r in LootRarity.values)
            r.name: _grid(
              _range(1, 250),
              (bn) => GameLogic.itemLevelFor(
                battleNumber: bn,
                rarity: r,
                dungeonId: id,
              ),
            ),
        },
    },
    // itemLevelFor on sandy, rare, with ascension / hardmode bonuses.
    'itemLevelForBonus': <String, Object?>{
      for (final asc in const [0, 1, 5, 10, 20])
        'asc$asc': <String, Object?>{
          for (final hard in const [0, 1, 3, 5])
            'hard$hard': _grid(
              const [1, 10, 50, 100, 150, 200, 250],
              (bn) => GameLogic.itemLevelFor(
                battleNumber: bn,
                rarity: LootRarity.rare,
                dungeonId: 'sandy',
                ascensionLevel: asc,
                hardmodeLevel: hard,
              ),
            ),
        },
    },
    'goldPouchBaseGold': _grid(_range(1, 250), GameLogic.goldPouchBaseGold),
    'godHandUpgradeCost': _grid(_range(0, 60), GameLogic.godHandUpgradeCost),
    'godHandCdUpgradeCost': _grid(_range(0, 60), GameLogic.godHandCdUpgradeCost),
    'sanctuaryCost': _grid(_range(0, 120), GameLogic.sanctuaryCost),
    'sanctuaryTrackBonusAt': <String, Object?>{
      for (final t in tracks)
        t: _grid(_range(0, 120), (l) => GameLogic.sanctuaryTrackBonusAt(t, l)),
    },
    'sanctuaryPrestigeKeepAmount': <String, Object?>{
      for (final t in tracks)
        t: sample(() => GameLogic.sanctuaryPrestigeKeepAmount(t)),
    },
    'relicTierUpgradeCost': _grid(_range(1, 30), GameLogic.relicTierUpgradeCost),
    'bossesRequiredForAscension': _grid(
      _range(0, GameLogic.maxAscensionLevel),
      GameLogic.bossesRequiredForAscension,
    ),
    'ascendEssenceReward': _grid(
      _range(0, GameLogic.maxAscensionLevel),
      GameLogic.ascendEssenceReward,
    ),
    'gauntletThreatMul': _grid(_range(1, 120), GameLogic.gauntletThreatMul),
    'gauntletGoldMul': <String, Object?>{
      for (final p in const [0, 1, 3, 5, 10])
        'prestige$p': _grid(
          _range(1, 120),
          (f) => GameLogic.gauntletGoldMul(f, prestigeBonusLevel: p),
        ),
    },
    'gauntletEssenceForFloor': <String, Object?>{
      'trash': _grid(
        _range(1, 120),
        (f) => GameLogic.gauntletEssenceForFloor(f, boss: false),
      ),
      'boss': _grid(
        _range(1, 120),
        (f) => GameLogic.gauntletEssenceForFloor(f, boss: true),
      ),
    },
    'pushClearEssence': <String, Object?>{
      'trash': sample(() => GameLogic.pushClearEssence(boss: false)),
      'boss': sample(() => GameLogic.pushClearEssence(boss: true)),
    },
    'offlineFloorBudget': _grid(
      const [0, 1, 30, 60, 300, 600, 1800, 3600, 7200, 14400, 28800, 43200, 86400, 172800, 259200],
      GameLogic.offlineFloorBudget,
    ),
    'bondPetCost': _grid(_range(0, 30), GameLogic.bondPetCost),
  };
}

/// Generated enemy groups. Uses the balance harness so the party, the floor
/// travel and the seeds match what the sims already measure.
List<Object?> _enemies() {
  const party = <HeroSpecId>[
    HeroSpecId.protection,
    HeroSpecId.holyPriest,
    HeroSpecId.fire,
  ];
  const floors = <int>[1, 2, 3, 5, 10, 20, 30, 50];
  const seed = 4242;
  final out = <Object?>[];
  var index = 0;
  for (final d in DungeonCatalog.all) {
    for (final floor in floors) {
      index++;
      seedEquipmentRng(42);
      GameLogic.random = Random(7000 + index);
      out.add(<String, Object?>{
        'dungeonId': d.id,
        'floor': floor,
        'layoutSeed': seed,
        'rngSeed': 7000 + index,
        'result': sample(() {
          final level = max(1, DungeonCatalog.unlockHeroLevel(d));
          var state = createPartyState(partySpecs: party);
          state = levelPartyTo(state, level);
          state = enterFloor(
            state,
            dungeonId: d.id,
            floor: floor,
            seed: seed,
          );
          return <String, Object?>{
            'partyLevel': level,
            'room': state.currentRoom.toJson(),
            'enemies': [for (final e in state.enemies) e.toJson()],
          };
        }),
      });
    }
  }
  return out;
}

/// `String.hashCode` values that seed `Random` in dungeon generation
/// (`tile_map.dart`, `floor_blueprint.dart`, `encounter_factory.dart`).
///
/// Dart does not promise these numbers across platforms or SDK versions.
/// Godot cannot compute them, so it reads them from here. Re-export after
/// every Flutter SDK upgrade and diff the file.
Map<String, Object?> _dartHash() => <String, Object?>{
      'note': 'String.hashCode on the Dart VM that ran the export',
      'dungeonIds': <String, Object?>{
        for (final d in DungeonCatalog.all) d.id: d.id.hashCode,
      },
    };

/// Output vectors of Dart's `Random(seed)`, so the Godot `DartRandom` port
/// can be checked number for number. Dungeon layouts depend on this exact
/// sequence: a different generator gives a different map for the same save.
Map<String, Object?> _dartRandom() {
  const seeds = <int>[
    0,
    1,
    2,
    42,
    1001,
    4242,
    0x5EED,
    0x3fffffff,
    123456789,
    -1,
    -987654321,
    1 << 40,
  ];
  const intMaxes = <int>[2, 3, 7, 10, 100, 1000, 1 << 16, 0x3fffffff, 1 << 32];
  const n = 24;
  return <String, Object?>{
    for (final s in seeds)
      '$s': <String, Object?>{
        'nextInt': <String, Object?>{
          for (final m in intMaxes)
            '$m': sample(() {
              final r = Random(s);
              return [for (var i = 0; i < n; i++) r.nextInt(m)];
            }),
        },
        'nextDouble': sample(() {
          final r = Random(s);
          return [for (var i = 0; i < n; i++) r.nextDouble()];
        }),
        'nextBool': sample(() {
          final r = Random(s);
          return [for (var i = 0; i < n; i++) r.nextBool()];
        }),
        // One stream mixing calls, the way combat code uses it.
        'mixed': sample(() {
          final r = Random(s);
          return <Object>[
            for (var i = 0; i < n; i++)
              switch (i % 3) {
                0 => r.nextInt(100),
                1 => r.nextDouble(),
                _ => r.nextBool(),
              },
          ];
        }),
      },
  };
}

Map<String, Object?> _constants() => <String, Object?>{
      'starterPartySize': GameLogic.starterPartySize,
      'maxHeroLevel': GameLogic.maxHeroLevel,
      'maxAscensionLevel': GameLogic.maxAscensionLevel,
      'firstBossFloor': GameLogic.firstBossFloor,
      'partySlot5EssenceCost': GameLogic.partySlot5EssenceCost,
      'combatStepSeconds': 1 / 60,
    };
