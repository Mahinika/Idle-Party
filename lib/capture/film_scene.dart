import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/dungeon_generator.dart';
import '../core/film_capture_gate.dart';
import '../core/film_runtime.dart';
import '../core/game_logic.dart';
import '../core/game_state.dart';
import '../models/dungeon_def.dart';
import '../models/dungeon_mode.dart';
import '../models/dungeon_room.dart';

/// Builds in-memory dungeon state for capture. Does not touch save ids/keys.
abstract final class FilmScene {
  static GameState primeParty(
    GameState state, {
    required bool winnable,
    int? heroLevel,
  }) {
    if (!filmCaptureActive) return state;
    return stagePartyForTest(state, winnable: winnable, heroLevel: heroLevel);
  }

  /// Ungated core of [primeParty]. Tests call it directly because the test
  /// binary is built without the capture define.
  @visibleForTesting
  static GameState stagePartyForTest(
    GameState state, {
    required bool winnable,
    int? heroLevel,
  }) {
    if (!winnable && heroLevel == null) return state;
    final level = (heroLevel ?? GameLogic.maxHeroLevel).clamp(
      1,
      GameLogic.maxHeroLevel,
    );
    final asc = heroLevel == null ? math.max(state.ascensionLevel, 8) : 0;
    var heroes = [
      for (final h in state.heroes)
        h.copyWith(
          level: level,
          xp: 0,
          currentHp: state.effectiveHeroMaxHp(h.copyWith(level: level)),
        ),
    ];
    if (heroes.isEmpty) {
      heroes = state.heroes;
    }
    return state.copyWith(
      ascensionLevel: asc,
      heroes: heroes,
      gold: math.max(state.gold, 50_000),
    );
  }

  /// Opens [dungeonId] in memory so a fresh capture save can film any zone.
  /// The capture save never persists while a scene runs.
  @visibleForTesting
  static GameState unlockZoneForTest(GameState state, String dungeonId) {
    final def = DungeonCatalog.byId(dungeonId);
    if (def.number <= 0) return state;
    final need = def.number - 1;
    if (state.highestDungeonCleared >= need) return state;
    return state.copyWith(highestDungeonCleared: need);
  }

  static GameState bossRoom({
    required GameState state,
    required String dungeonId,
    required int layoutSeed,
  }) {
    if (!filmCaptureActive) return state;
    return stageBossRoomForTest(
      state: state,
      dungeonId: dungeonId,
      layoutSeed: layoutSeed,
    );
  }

  @visibleForTesting
  static GameState stageBossRoomForTest({
    required GameState state,
    required String dungeonId,
    required int layoutSeed,
  }) {
    final def = DungeonCatalog.byId(dungeonId);
    final unlocked = DungeonCatalog.isUnlocked(
      dungeonId,
      GameLogic.partyMeanLevel(state),
      state.highestDungeonCleared,
    );
    if (!unlocked && def.number > 0) {
      return state;
    }
    final bossAt = GameLogic.bossFloorFor(state);
    final floor = DungeonGenerator.generateFloor(
      bossAt,
      ascensionLevel: state.ascensionLevel,
      dungeonId: dungeonId,
      layoutSeed: layoutSeed,
      keyLevel: GameLogic.layoutKeyLevel(state),
      crowded: GameLogic.layoutCrowded(state),
      bossFloor: bossAt,
    );
    DungeonRoom bossRoom;
    try {
      bossRoom = floor.firstWhere((r) => r.type == RoomType.boss);
    } catch (_) {
      bossRoom = floor.last.copyWith(type: RoomType.boss, floorNumber: bossAt);
    }
    final cleared = state.copyWith(
      keystoneRunActive: false,
      keystoneRunLevel: 0,
      inWorldBoss: false,
      inGauntlet: false,
      inRift: false,
      inGreaterRift: false,
    );
    return cleared.copyWith(
      inDungeon: true,
      dungeonId: dungeonId,
      // FARM: a boss clear stays in the cave (PUSH walks back to town,
      // which would end up in the clip).
      dungeonMode: DungeonMode.farm,
      highestFloorCleared: bossAt - 1,
      currentRoom: bossRoom,
      dungeonFloor: [bossRoom],
      layoutSeed: layoutSeed,
      enemies: GameLogic.createEnemyGroup(
        bossRoom,
        dungeonId: dungeonId,
        fromState: cleared,
      ),
      heroes: cleared.heroes
          .map(
            (hero) =>
                hero.copyWith(currentHp: cleared.effectiveHeroMaxHp(hero)),
          )
          .toList(),
      lastUpdated: DateTime.now(),
    );
  }

  static GameState? prepareCaptureScene({
    required GameState state,
    required String dungeonId,
    int? layoutSeed,
    required bool winnable,
    int? heroLevel,
  }) {
    if (!filmCaptureActive) return null;
    final seed = layoutSeed ?? FilmRuntime.sceneSeed ?? 42_001;
    FilmRuntime.sceneSeed = seed;
    FilmRuntime.sceneZoneId = dungeonId;
    FilmRuntime.sceneHeroLevel = heroLevel;
    return stageSceneForTest(
      state: state,
      dungeonId: dungeonId,
      layoutSeed: seed,
      winnable: winnable,
      heroLevel: heroLevel,
    );
  }

  /// Ungated: party level, zone unlock, then the boss room.
  @visibleForTesting
  static GameState stageSceneForTest({
    required GameState state,
    required String dungeonId,
    required int layoutSeed,
    required bool winnable,
    int? heroLevel,
  }) {
    var next = stagePartyForTest(
      state,
      winnable: winnable,
      heroLevel: heroLevel,
    );
    next = unlockZoneForTest(next, dungeonId);
    return stageBossRoomForTest(
      state: next,
      dungeonId: dungeonId,
      layoutSeed: layoutSeed,
    );
  }
}
