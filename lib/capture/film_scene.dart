import 'dart:math' as math;

import '../core/dungeon_generator.dart';
import '../core/game_logic.dart';
import '../core/game_state.dart';
import '../models/dungeon_mode.dart';
import '../models/dungeon_room.dart';
import '../models/dungeon_def.dart';
import 'film_capture_build.dart';
import 'film_mode_session.dart';

/// Builds in-memory dungeon state for capture. Does not touch save ids/keys.
abstract final class FilmScene {
  static GameState primeParty(GameState state, {required bool winnable}) {
    if (!filmCaptureActive) return state;
    if (!winnable) return state;
    final asc = math.max(state.ascensionLevel, 8);
    var heroes = [
      for (final h in state.heroes)
        h.copyWith(
          level: GameLogic.maxHeroLevel,
          xp: 0,
          currentHp: state.effectiveHeroMaxHp(
            h.copyWith(level: GameLogic.maxHeroLevel),
          ),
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

  /// One boss room in [dungeonId] with deterministic [layoutSeed].
  static GameState bossRoom({
    required GameState state,
    required String dungeonId,
    required int layoutSeed,
  }) {
    if (!filmCaptureActive) return state;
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
      dungeonMode: DungeonMode.push,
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

  static GameState prepareCaptureScene({
    required GameState state,
    required String dungeonId,
    int? layoutSeed,
    bool winnable = true,
  }) {
    if (!filmCaptureActive) return state;
    final seed = layoutSeed ?? FilmModeSession.instance.sceneSeed ?? 42_001;
    FilmModeSession.instance.sceneSeed = seed;
    FilmModeSession.instance.sceneZoneId = dungeonId;
    var next = primeParty(state, winnable: winnable);
    next = bossRoom(state: next, dungeonId: dungeonId, layoutSeed: seed);
    return next;
  }
}