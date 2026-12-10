import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/funnel_analytics.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/live_event.dart';
import 'package:idle_party/core/local_reminders.dart';
import 'package:idle_party/core/remote_tune.dart';
import 'package:idle_party/ui/shell/live_event_strip.dart';

void _publish({
  String id = 'winter_gold',
  double mul = 2,
  String start = '2026-12-12T10:00:00Z',
  String end = '2026-12-14T22:00:00Z',
  String name = '',
}) {
  RemoteTune.apply(
    liveEventId: id,
    liveEventMul: mul,
    liveEventStart: start,
    liveEventEnd: end,
    liveEventName: name,
    fromRemote: true,
  );
}

GameState _optedIn() {
  final now = DateTime.utc(2026, 9, 12, 14);
  var state = FunnelAnalytics.onNewInstall(
    GameLogic.createInitialState(now: now),
    now,
  ).state;
  state = FunnelAnalytics.onFirstEnter(state, now, dungeonId: 'sandy').state;
  state = FunnelAnalytics.onFirstReward(state).state;
  state = state.copyWith(
    bossVictories: 1,
    highestFloorCleared: 1,
    autoCaveOnLeave: false,
  );
  return LocalReminders.setOptIn(state, enabled: true);
}

void main() {
  tearDown(RemoteTune.reset);

  test('shipped defaults show no banner and plan no event ping', () {
    final now = DateTime.utc(2026, 12, 13);
    expect(LiveEvent.banner(now), isNull);
    expect(LiveEvent.upcomingStart(now), isNull);
    expect(RemoteTune.defaults[RemoteTune.keyLiveEventName], '');
    final ids = LocalReminders.plan(_optedIn(), now).map((p) => p.id);
    expect(ids, isNot(contains(LocalPing.liveEventId)));
  });

  test('banner names the event, the multiplier and the time left', () {
    _publish();
    expect(LiveEvent.banner(DateTime.utc(2026, 12, 12, 9, 59)), isNull);
    final on = LiveEvent.banner(DateTime.utc(2026, 12, 12, 10))!;
    expect(on.name, 'WINTER GOLD');
    expect(on.mulLabel, 'x2');
    expect(on.endsLine, 'Ends in 2d 12h');
    expect(on.endsAt, DateTime.utc(2026, 12, 14, 22));
    expect(LiveEvent.banner(DateTime.utc(2026, 12, 14, 22)), isNull);
    expect(LiveEvent.scaleGold(100, DateTime.utc(2026, 12, 13)), 200);
  });

  test('teaser shows only in the 48 h before the window', () {
    _publish();
    expect(LiveEvent.teaser(DateTime.utc(2026, 12, 10, 9)), isNull);
    final near = LiveEvent.teaser(DateTime.utc(2026, 12, 11, 5, 40))!;
    expect(near.upcoming, isTrue);
    expect(near.name, 'WINTER GOLD');
    expect(near.endsLine, 'Starts in 1d 4h');
    expect(LiveEvent.teaser(DateTime.utc(2026, 12, 12, 9, 59, 30))!.endsLine,
        'Starts in under a minute');
    // Window open: the live banner takes over, no teaser.
    expect(LiveEvent.teaser(DateTime.utc(2026, 12, 12, 10)), isNull);
    expect(LiveEvent.bannerOrTeaser(DateTime.utc(2026, 12, 12, 10))!.upcoming,
        isFalse);
    expect(LiveEvent.bannerOrTeaser(DateTime.utc(2026, 12, 15)), isNull);
  });

  test('published name wins over the id', () {
    _publish(name: 'Frost Fair', mul: 1.5);
    final on = LiveEvent.banner(DateTime.utc(2026, 12, 13))!;
    expect(on.name, 'Frost Fair');
    expect(on.mulLabel, 'x1.5');
  });

  test('countdown copy', () {
    final end = DateTime.utc(2026, 12, 14, 22);
    String at(Duration left) => LiveEvent.endsLine(end, end.subtract(left));
    expect(at(const Duration(days: 3)), 'Ends in 3d');
    expect(at(const Duration(hours: 5)), 'Ends in 5h');
    expect(at(const Duration(hours: 3, minutes: 20)), 'Ends in 3h 20m');
    expect(at(const Duration(minutes: 12)), 'Ends in 12m');
    expect(at(const Duration(seconds: 30)), 'Ends in under a minute');
  });

  test('a bad window or multiplier stays off', () {
    _publish(end: '2026-12-11T00:00:00Z');
    expect(LiveEvent.banner(DateTime.utc(2026, 12, 13)), isNull);
    _publish(mul: 1);
    expect(LiveEvent.banner(DateTime.utc(2026, 12, 13)), isNull);
    _publish(start: 'soon');
    expect(LiveEvent.banner(DateTime.utc(2026, 12, 13)), isNull);
  });

  test('opted-in players get one ping when the window opens', () {
    _publish();
    final now = DateTime.utc(2026, 12, 12, 8);
    final pings = LocalReminders.plan(_optedIn(), now);
    final event = pings.where((p) => p.id == LocalPing.liveEventId).single;
    expect(event.fireAt, DateTime.utc(2026, 12, 12, 10));
    expect(event.body, contains('WINTER GOLD'));
    expect(event.body, contains('x2 gold'));
    expect(LocalPing.kindFor(LocalPing.liveEventId), 'live_event');
  });

  test('no ping once the window is open or when it is past the horizon', () {
    _publish();
    final open = LocalReminders.plan(_optedIn(), DateTime.utc(2026, 12, 13));
    expect(open.map((p) => p.id), isNot(contains(LocalPing.liveEventId)));
    final early = LocalReminders.plan(_optedIn(), DateTime.utc(2026, 12, 1));
    expect(early.map((p) => p.id), isNot(contains(LocalPing.liveEventId)));
  });

  test('a short window that closes during quiet hours gets no ping', () {
    _publish(start: '2026-12-12T23:00:00Z', end: '2026-12-13T02:00:00Z');
    final pings = LocalReminders.plan(
      _optedIn(),
      DateTime.utc(2026, 12, 12, 12),
    );
    expect(pings.map((p) => p.id), isNot(contains(LocalPing.liveEventId)));
  });

  testWidgets('strip shows the teaser, then the live event, then nothing', (tester) async {
    var now = DateTime.utc(2026, 12, 9, 9);
    _publish();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LiveEventStrip(
            clock: () => now,
            period: const Duration(seconds: 5),
          ),
        ),
      ),
    );
    expect(find.byKey(LiveEventStripKeys.strip), findsNothing);
    now = DateTime.utc(2026, 12, 12, 9, 59, 50);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Starts in under a minute'), findsOneWidget);
    now = DateTime.utc(2026, 12, 12, 10);
    await tester.pump(const Duration(seconds: 5));
    expect(find.byKey(LiveEventStripKeys.strip), findsOneWidget);
    expect(find.text('WINTER GOLD · x2 GOLD'), findsOneWidget);
    expect(find.text('Ends in 2d 12h'), findsOneWidget);
    now = DateTime.utc(2026, 12, 14, 22);
    await tester.pump(const Duration(seconds: 5));
    expect(find.byKey(LiveEventStripKeys.strip), findsNothing);
  });
}
