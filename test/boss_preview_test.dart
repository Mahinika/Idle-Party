import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/boss_preview.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/models/dungeon_room.dart';

GameState _onFloor(GameState s, int floor) => s.copyWith(
  inDungeon: true,
  currentRoom: DungeonRoom(
    floorNumber: floor,
    roomIndex: 0,
    type: floor == GameLogic.firstBossFloor ? RoomType.boss : RoomType.normal,
    enemyLevel: 1,
  ),
);

void main() {
  test('shows on floor 1 of the first climb only', () {
    final fresh = GameLogic.createInitialState();
    expect(BossPreview.show(_onFloor(fresh, 1)), isTrue);
    expect(BossPreview.show(_onFloor(fresh, GameLogic.firstBossFloor)), isFalse);
  });

  test('gone after the first boss or an Rebirth', () {
    final fresh = GameLogic.createInitialState();
    expect(BossPreview.show(_onFloor(fresh.copyWith(bossVictories: 1), 1)), isFalse);
    expect(
      BossPreview.show(_onFloor(fresh.copyWith(ascensionLevel: 1), 1)),
      isFalse,
    );
  });

  test('label names the boss floor', () {
    expect(BossPreview.label, 'BOSS · F${GameLogic.firstBossFloor}');
  });

  test('the shape stands past the stairs, away from the floor middle', () {
    expect(BossPreview.direction(exitY: 2, rows: 40), -1);
    expect(BossPreview.direction(exitY: 37, rows: 40), 1);
    // Clear of the GO label (about half a tile over the stairs).
    expect(BossPreview.distanceTiles, greaterThan(1.5));
  });
}
