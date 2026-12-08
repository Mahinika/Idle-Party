import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/ad_offer.dart';
import 'package:idle_party/core/analytics_events.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/models/dungeon_room.dart';

GameState _room(RoomType type, {bool inDungeon = true}) {
  final s = GameLogic.createInitialState();
  return s.copyWith(
    inDungeon: inDungeon,
    currentRoom: s.currentRoom.copyWith(type: type),
  );
}

void main() {
  test('boss-down moment: boss room, dead boss, in a cave', () {
    expect(
      AdOffer.bossDownMoment(_room(RoomType.boss), awaitingExit: true),
      isTrue,
    );
  });

  test('not while the boss lives, not on normal floors, not in town', () {
    expect(
      AdOffer.bossDownMoment(_room(RoomType.boss), awaitingExit: false),
      isFalse,
    );
    expect(
      AdOffer.bossDownMoment(_room(RoomType.normal), awaitingExit: true),
      isFalse,
    );
    expect(
      AdOffer.bossDownMoment(
        _room(RoomType.boss, inDungeon: false),
        awaitingExit: true,
      ),
      isFalse,
    );
  });

  test('own placement, same chip label family', () {
    expect(AnalyticsEvents.placementBossDown, 'boss_down');
    expect(AdOffer.bossDownLabel, startsWith(AdOffer.hudLabel));
  });

  test('boss floor holds for the chip only when it would show', () {
    final boss = _room(RoomType.boss).copyWith(bossVictories: 1);
    expect(
      AdOffer.holdForBossDown(boss, welcomeUp: false, wipeUp: false),
      isTrue,
    );
    expect(
      AdOffer.holdForBossDown(boss, welcomeUp: true, wipeUp: false),
      isFalse,
    );
    expect(
      AdOffer.holdForBossDown(
        _room(RoomType.normal).copyWith(bossVictories: 1),
        welcomeUp: false,
        wipeUp: false,
      ),
      isFalse,
    );
    final adFree = boss.copyWith(
      metaDepth: boss.metaDepth.copyWith(adFree: true),
    );
    expect(
      AdOffer.holdForBossDown(adFree, welcomeUp: false, wipeUp: false),
      isFalse,
    );
    expect(AdOffer.bossDownHoldSeconds, inInclusiveRange(2, 6));
  });
}
