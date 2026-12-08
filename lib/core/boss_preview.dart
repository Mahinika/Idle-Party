import 'first_climb_coach.dart';
import 'game_logic.dart';
import 'game_state.dart';

/// A2: the first boss is visible from floor 1 of the first climb.
///
/// The cave paints the zone's boss as a dark shape past the stairs out of
/// floor 1, with a small label, so the player sees what they are walking
/// towards. Presentation only: it is not an enemy, does not fight and is
/// not in the sim. Gone once that boss is dead (or after any Ascend).
abstract final class BossPreview {
  /// Floor 1 of the first climb, in a normal cave run.
  static bool show(GameState state) =>
      FirstClimbCoach.active(state) &&
      state.currentRoom.floorNumber < GameLogic.firstBossFloor;

  static String get label => 'BOSS · F${GameLogic.firstBossFloor}';

  /// Tiles from the stairs to the shape's centre. Far enough that the GO
  /// label over the stairs stays clear.
  static const double distanceTiles = 1.9;

  /// Shape size in tiles. Larger than a live boss (1.42) so it reads as
  /// something big waiting.
  static const double scale = 1.7;

  /// Which way to push the shape off the stairs: away from the middle of
  /// the floor, so it stands past the exit instead of inside the room.
  /// -1 is up (north), +1 is down (south).
  static int direction({required int exitY, required int rows}) =>
      exitY * 2 < rows ? -1 : 1;
}
