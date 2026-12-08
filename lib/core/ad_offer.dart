import 'dart:math';

import '../models/dungeon_room.dart';
import 'ad_boost.dart';
import 'game_state.dart';
import 'gold_income.dart';

/// Opt-in rewarded offers. One button on screen at a time. No auto-play.
abstract final class AdOffer {
  /// Welcome Back multiplies that trip's gold and essence by this.
  static const int welcomeMul = 3;

  /// The watch floor never counts more than this many minutes of hub gold.
  static const int welcomeFloorMinutes = 30;

  /// Welcome Back card stays hidden under this absence (R2-059).
  static const int welcomeCardMinMinutes = 5;

  /// Floor minutes: the absence, capped at [welcomeFloorMinutes].
  static int floorMinutesFor(int minutesAway) {
    if (minutesAway < 0) return 0;
    if (minutesAway > welcomeFloorMinutes) return welcomeFloorMinutes;
    return minutesAway;
  }

  /// Extra gold the watch adds on top of [baseGold] already credited.
  ///
  /// ×[welcomeMul] of the trip, and never under min(30, minutes away) of hub
  /// gold. Omit [minutesAway] only when the caller does not know the absence;
  /// that path keeps the 30-minute cap. Scroll of Rest stays its own ×3.
  static int welcomeExtraGold(
    GameState state,
    int baseGold, {
    int? minutesAway,
  }) {
    final scaled = baseGold > 0 ? baseGold * (welcomeMul - 1) : 0;
    final minutes = minutesAway == null
        ? welcomeFloorMinutes
        : floorMinutesFor(minutesAway);
    final floor = GoldIncome.hubGoldPerMinute(state) * minutes;
    return max(scaled, floor);
  }

  /// Extra essence so the trip lands on ×[welcomeMul]. No hub floor.
  static int welcomeExtraEssence(int baseEssence) =>
      baseEssence > 0 ? baseEssence * (welcomeMul - 1) : 0;

  /// Welcome Back. Triples the gold and essence from that absence.
  static const String welcomeLabel = 'Watch ad: 3× offline loot';

  /// Dungeon and hub HUD. One Ad Ticket. Hidden while another offer is up.
  static const String hudLabel = 'WATCH';

  /// E2: the same chip right after a boss dies, on the walk to the stairs.
  /// The player just won and wants more; the label names the prize.
  static const String bossDownLabel = 'WATCH +1 TICKET';

  /// Boss room, boss dead, stairs open. Normal caves and hunts alike.
  static bool bossDownMoment(GameState state, {required bool awaitingExit}) =>
      state.inDungeon &&
      awaitingExit &&
      state.currentRoom.type == RoomType.boss;

  /// E2: real seconds the party waits on a cleared boss floor while the
  /// chip is up, so it can be tapped before the walk to town.
  static const double bossDownHoldSeconds = 4;

  /// Hold the cleared boss floor only when the chip would actually show.
  static bool holdForBossDown(
    GameState state, {
    required bool welcomeUp,
    required bool wipeUp,
    int? nowMs,
  }) =>
      bossDownMoment(state, awaitingExit: true) &&
      showHudButton(
        state,
        welcomeUp: welcomeUp,
        wipeUp: wipeUp,
        fightLive: false,
        nowMs: nowMs,
      );

  /// After the first boss, with no combat scroll running, and no other ad
  /// offer already on screen. A live fight is not a break.
  static bool showHudButton(
    GameState state, {
    required bool welcomeUp,
    required bool wipeUp,
    required bool fightLive,
    int? nowMs,
  }) {
    if (welcomeUp || wipeUp || fightLive) return false;
    if (state.metaDepth.adFree) return false;
    // Same gate as SCROLLS: first boss or first Ascend.
    if (state.ascensionLevel <= 0 && state.bossVictories <= 0) return false;
    return !AdBoost.combatBoostActive(state.metaDepth, nowMs: nowMs);
  }
}
