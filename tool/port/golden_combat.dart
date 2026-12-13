import 'dart:math';

import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/models/dungeon_def.dart';
import 'package:idle_party/models/hero.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/spatial/tile_map.dart';

import '../sim_harness.dart';
import 'port_json.dart';

/// Golden combat traces for the Godot port.
///
/// Each scenario builds a party and a floor with fixed seeds, then steps
/// `SpatialCombat` at the live rate (1/60 s) with no director extras (no
/// flask, God Hand or auto-equip). Every step is written down: each actor's
/// position, HP, resource and cooldowns, and how many numbers the combat RNG
/// drew. Godot loads the same `initialState`, resets its RNG the same way,
/// steps its port and writes the same format. `tool/port/compare_golden.py`
/// then names the first step and field that differ.
///
/// Output: `$PORT_OUT/golden/combat/<scenario>.json`.

/// Wall clock stamped on many [GameState] copies during combat; golden JSON
/// uses a fixed value so back-to-back runs match.
final DateTime goldenStateWallClock = DateTime.utc(2026, 8, 1, 12, 0, 0);

Map<String, Object?> goldenStateJson(GameState state) =>
    state.copyWith(lastUpdated: goldenStateWallClock).toJson();

class GoldenCombatScenario {
  const GoldenCombatScenario({
    required this.name,
    required this.party,
    required this.band,
    required this.partyLevel,
    required this.floor,
    required this.seed,
    this.dungeonId = 'sandy',
    this.dungeonIndex,
    this.steps = 600,
  });

  final String name;
  final List<HeroSpecId> party;

  /// `fresh`, `light` or `mid`, as in `tool/sim_harness.dart`.
  final String band;
  final int partyLevel;
  final String dungeonId;

  /// When set, the zone is `DungeonCatalog.all[dungeonIndex]` instead of
  /// [dungeonId], so the list follows the catalog without hardcoding ids.
  final int? dungeonIndex;
  final int floor;
  final int seed;

  /// 600 steps = 10 s of fight at 60 Hz.
  final int steps;

  String get resolvedDungeonId =>
      dungeonIndex == null ? dungeonId : DungeonCatalog.all[dungeonIndex!].id;
}

/// First set: one scenario per broad playstyle, early to mid game.
/// Add scenarios at the end; renaming one breaks the Godot comparison.
const List<GoldenCombatScenario> goldenCombatScenarios = [
  GoldenCombatScenario(
    name: 'c01_prot_holy_fire_sandy_f1',
    party: [HeroSpecId.protection, HeroSpecId.holyPriest, HeroSpecId.fire],
    band: 'fresh',
    partyLevel: 5,
    floor: 1,
    seed: 1001,
  ),
  GoldenCombatScenario(
    name: 'c02_paladins_sandy_f2_boss',
    party: [
      HeroSpecId.protPaladin,
      HeroSpecId.holyPaladin,
      HeroSpecId.retribution,
    ],
    band: 'light',
    partyLevel: 8,
    floor: 2,
    seed: 1002,
    steps: 1200,
  ),
  GoldenCombatScenario(
    name: 'c03_guardian_resto_mm_sandy_f5',
    party: [
      HeroSpecId.guardian,
      HeroSpecId.restorationShaman,
      HeroSpecId.marksmanship,
    ],
    band: 'light',
    partyLevel: 15,
    floor: 5,
    seed: 1003,
  ),
  GoldenCombatScenario(
    name: 'c04_blood_disc_affli_sandy_f10',
    party: [HeroSpecId.blood, HeroSpecId.discipline, HeroSpecId.affliction],
    band: 'mid',
    partyLevel: 25,
    floor: 10,
    seed: 1004,
  ),
  GoldenCombatScenario(
    name: 'c05_prot_rdruid_sub_sandy_f20',
    party: [
      HeroSpecId.protection,
      HeroSpecId.restorationDruid,
      HeroSpecId.subtlety,
    ],
    band: 'mid',
    partyLevel: 40,
    floor: 20,
    seed: 1005,
  ),
  GoldenCombatScenario(
    name: 'c06_protpal_holy_arcane_zone2_f5',
    party: [HeroSpecId.protPaladin, HeroSpecId.holyPriest, HeroSpecId.arcane],
    band: 'mid',
    partyLevel: 30,
    dungeonIndex: 1,
    floor: 5,
    seed: 1006,
  ),
];

/// Seeds both game RNG streams the way every golden run starts.
///
/// `GameLogic.random` drives combat damage and loot; `EquipmentFactory`
/// drives gear rolls. Godot must seed its `DartRandom` ports with the same
/// numbers at the same points.
void seedGoldenRng(int seed) {
  seedEquipmentRng(seed);
  GameLogic.random = Random(seed ^ 0x5EED);
}

/// Seed for the combat stream, reset right before `SpatialCombat.build`.
int combatRngSeed(int seed) => seed ^ 0xC0BA7;

/// Godot golden runs only: [ensureCombatConsumables] uses market flasks whose
/// ids embed `DateTime.now()`. Pin ids from [scenarioSeed] so two runs in one
/// process (and Godot replay) match without changing live market item creation.
GameState pinGoldenConsumableIds(GameState state, int scenarioSeed) {
  var salt = 0;
  String nextFlaskId() => 'flask_golden_${scenarioSeed}_${salt++}';

  final heroes = <PartyHero>[];
  for (final h in state.heroes) {
    final eq = Map<EquipmentSlot, EquipmentItem>.from(h.equipped);
    final cur = eq[EquipmentSlot.consumable];
    if (cur != null && cur.slot == EquipmentSlot.consumable) {
      eq[EquipmentSlot.consumable] = cur.copyWith(id: nextFlaskId());
    }
    heroes.add(h.copyWith(equipped: eq));
  }
  final stash = <EquipmentItem>[
    for (final g in state.gearStash)
      g.slot == EquipmentSlot.consumable ? g.copyWith(id: nextFlaskId()) : g,
  ];
  return state.copyWith(heroes: heroes, gearStash: stash);
}

GameState goldenSetupState(GoldenCombatScenario s) {
  seedGoldenRng(s.seed);
  var state = createPartyState(partySpecs: s.party);
  state = prepareSimParty(state, band: s.band, partyLevel: s.partyLevel);
  state = pinGoldenConsumableIds(state, s.seed);
  return enterFloor(
    state,
    dungeonId: s.resolvedDungeonId,
    floor: s.floor,
    seed: s.seed,
  );
}

String _tileChar(TileKind k) => switch (k) {
      TileKind.wall => '#',
      TileKind.floor => '.',
      TileKind.spawn => 'S',
      TileKind.exit => 'E',
      TileKind.gate => 'G',
    };

/// The floor as rows of characters, plus the points generation placed.
Map<String, Object?> mapSnapshot(TileMap map) => <String, Object?>{
      'cols': map.cols,
      'rows': map.rows,
      'layoutSeed': map.layoutSeed,
      'tiles': [
        for (var y = 0; y < map.rows; y++)
          [for (var x = 0; x < map.cols; x++) _tileChar(map.at(x, y))].join(),
      ],
      'spawnPoints': [for (final p in map.spawnPoints) [p.$1, p.$2]],
      'enemySpawns': [for (final p in map.enemySpawns) [p.$1, p.$2]],
      'exitPoint': [map.exitPoint.$1, map.exitPoint.$2],
      'roomCenters': [for (final p in map.roomCenters) [p.$1, p.$2]],
      'chamberCount': map.chambers.length,
      'gateCount': map.gates.length,
      'enemyChamberIndices': map.enemyChamberIndices,
      'lootChestPoints': [for (final p in map.lootChestPoints) [p.$1, p.$2]],
    };

Map<String, Object?> actorSnapshot(SpatialActor a) {
  final cds = a.abilityCd.keys.toList()..sort();
  return <String, Object?>{
    'id': a.id,
    'team': a.team.name,
    'spec': a.heroSpecId?.name,
    'x': a.x,
    'y': a.y,
    'hp': a.hp,
    'maxHp': a.maxHp,
    'effectiveMaxHp': a.effectiveMaxHp,
    'attack': a.attack,
    'defense': a.defense,
    'rage': a.rage,
    'dormant': a.dormant,
    'alive': a.isAlive,
    'cd': <String, Object?>{for (final k in cds) k: a.abilityCd[k]},
  };
}

Map<String, Object?> worldSnapshot(SpatialWorld w) => <String, Object?>{
      'combatElapsed': w.combatElapsed,
      'godHandCooldown': w.godHandCooldown,
      'hitStopSec': w.hitStopSec,
      'slowMoSec': w.slowMoSec,
      'activeChamber': w.activeChamber,
      'openGateIds': w.openGateIds.toList()..sort(),
      'clearedChambers': w.clearedChambers.toList()..sort(),
      'projectiles': w.projectiles.length,
      'groundLoot': w.groundLoot.length,
      'heroes': [for (final a in w.heroes) actorSnapshot(a)],
      'enemies': [for (final a in w.enemies) actorSnapshot(a)],
    };

/// Runs one scenario and returns the whole golden record.
Map<String, Object?> runGoldenCombat(GoldenCombatScenario s) {
  final setup = goldenSetupState(s);

  // Combat starts from here. Godot loads `initialState`, seeds its combat
  // RNG with `combatRngSeed` and builds the world from that state.
  final rng = CountingRandom(Random(combatRngSeed(s.seed)));
  GameLogic.random = rng;
  var state = setup;
  var world = SpatialCombat.build(state, afkAssist: false);
  final buildDraws = rng.draws;
  final map = mapSnapshot(world.map);
  final frame0 = worldSnapshot(world);

  final frames = <Object?>[];
  var outcome = 'timeout';
  var totalGold = 0;
  for (var i = 0; i < s.steps; i++) {
    final drawsBefore = rng.draws;
    final step = SpatialCombat.step(world, state, dt: 1 / 60);
    world = step.world;
    state = step.state;
    totalGold += step.goldFromKills;
    frames.add(<String, Object?>{
      'step': i + 1,
      'rngDraws': rng.draws - drawsBefore,
      'goldFromKills': step.goldFromKills,
      'kills': step.kills,
      'abilityCasts': step.abilityCasts,
      'roomCleared': step.roomCleared,
      'partyWiped': step.partyWiped,
      'world': worldSnapshot(world),
    });
    if (step.roomCleared) {
      outcome = 'cleared';
      break;
    }
    if (step.partyWiped || world.heroes.every((h) => !h.isAlive)) {
      outcome = 'wiped';
      break;
    }
  }

  return <String, Object?>{
    'formatVersion': portFormatVersion,
    'scenario': <String, Object?>{
      'name': s.name,
      'party': [for (final p in s.party) p.name],
      'band': s.band,
      'partyLevel': s.partyLevel,
      'dungeonId': s.resolvedDungeonId,
      'floor': s.floor,
      'seed': s.seed,
      'setupRngSeeds': <String, Object?>{
        'equipment': s.seed,
        'gameLogic': s.seed ^ 0x5EED,
      },
      'combatRngSeed': combatRngSeed(s.seed),
      'dt': 1 / 60,
      'steps': s.steps,
      'mode': 'bare',
    },
    'initialState': goldenStateJson(setup),
    'map': map,
    'frame0': frame0,
    'buildRngDraws': buildDraws,
    'frames': frames,
    'result': <String, Object?>{
      'outcome': outcome,
      'stepsRun': frames.length,
      'goldFromKills': totalGold,
      'rngDrawsTotal': rng.draws,
      'finalState': goldenStateJson(state),
    },
  };
}

/// Writes every scenario and returns the file paths.
List<String> writeGoldenCombat({
  List<GoldenCombatScenario> scenarios = goldenCombatScenarios,
}) =>
    [
      for (final s in scenarios)
        writePortJson('golden/combat/${s.name}.json', runGoldenCombat(s)).path,
    ];
