import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/analytics_events.dart';
import 'package:idle_party/core/app_analytics.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/play_games_bridge.dart';
import 'package:idle_party/core/play_games_scores.dart';
import 'package:idle_party/core/play_leaderboard_ids.dart';
import 'package:idle_party/core/rank_change.dart';
import 'package:idle_party/core/remote_tune.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/ui/shell/rank_change_strip.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<GameDirector> _bootDirector() async {
  final director = GameDirector(
    InMemoryGameStorage(),
    enableSpatialLoop: false,
  );
  await director.boot();
  await director.startNewGame(HeroSpecs.starterUnlocked);
  return director;
}

const _month = '2027-01';

String get _party => PlayLeaderboardIds.partyPowerId;
String get _key => PlayLeaderboardIds.timedKeyId(_month);
String get _gauntlet => PlayLeaderboardIds.gauntletId(_month);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    RankChange.debugReset();
  });

  tearDown(() {
    RankChange.debugReset();
    RemoteTune.reset();
    PlayGamesBridge.debugLoadMyRanks = null;
    RankChange.debugRunInTests = false;
  });

  group('compare', () {
    final boards = RankChange.boardsFor(_month);

    test('live boards for a wired month, no duplicates', () {
      final kinds = boards.map((b) => b.kind).toList();
      expect(kinds, contains(PlayBoardKind.timedKey));
      expect(kinds, contains(PlayBoardKind.gauntlet));
      expect(kinds, contains(PlayBoardKind.partyPower));
      expect(boards.map((b) => b.id).toSet().length, boards.length);
    });

    test('no earlier rank or no move shows nothing', () {
      expect(
        RankChange.compare(boards: boards, before: {}, now: {_party: 12}),
        isNull,
      );
      expect(
        RankChange.compare(
          boards: boards,
          before: {_party: 12},
          now: {_party: 12},
        ),
        isNull,
      );
    });

    test('biggest climb wins over any drop', () {
      final line = RankChange.compare(
        boards: boards,
        before: {_party: 15, _key: 40, _gauntlet: 9},
        now: {_party: 12, _key: 30, _gauntlet: 20},
      )!;
      expect(line.label, 'KEY');
      expect(line.delta, 10);
      expect(line.rank, 30);
      expect(line.title, 'Up 10 places on KEY');
      expect(line.rankLine, 'Now #30');
    });

    test('only drops: players passed you', () {
      final line = RankChange.compare(
        boards: boards,
        before: {_party: 5},
        now: {_party: 7},
      )!;
      expect(line.up, isFalse);
      expect(line.title, '2 players passed you on PARTY');
      final one = RankChange.compare(
        boards: boards,
        before: {_party: 5},
        now: {_party: 6},
      )!;
      expect(one.title, '1 player passed you on PARTY');
      final up = RankChange.compare(
        boards: boards,
        before: {_party: 6},
        now: {_party: 5},
      )!;
      expect(up.title, 'Up 1 place on PARTY');
    });

    test('merge keeps a board this read missed', () {
      expect(RankChange.merge({_party: 3, _key: 9}, {_party: 2}), {
        _party: 2,
        _key: 9,
      });
      expect(RankChange.decode('not json'), isEmpty);
      expect(RankChange.decode('{"a":4,"b":"x","c":0}'), {'a': 4});
    });
  });

  group('checkOnce', () {
    test('first launch stores ranks, second launch shows the climb', () async {
      await RankChange.checkOnce(
        monthKey: _month,
        delay: Duration.zero,
        loadRanks: (_) async => {_party: 20},
      );
      expect(RankChange.line.value, isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString(RankChange.prefsKey)!), {_party: 20});

      // Same process: never twice.
      await RankChange.checkOnce(
        monthKey: _month,
        delay: Duration.zero,
        loadRanks: (_) async => {_party: 1},
      );
      expect(RankChange.line.value, isNull);

      // Next launch.
      RankChange.debugReset();
      await RankChange.checkOnce(
        monthKey: _month,
        delay: Duration.zero,
        loadRanks: (_) async => {_party: 17},
      );
      expect(RankChange.line.value?.title, 'Up 3 places on PARTY');
      RankChange.dismiss();
      expect(RankChange.line.value, isNull);
    });

    test('Remote Config off reads nothing', () async {
      SharedPreferences.setMockInitialValues({
        RankChange.prefsKey: jsonEncode({_party: 20}),
      });
      RemoteTune.apply(rankChangeStrip: false, fromRemote: true);
      var asked = false;
      await RankChange.checkOnce(
        monthKey: _month,
        delay: Duration.zero,
        loadRanks: (_) async {
          asked = true;
          return {_party: 2};
        },
      );
      expect(asked, isFalse);
      expect(RankChange.line.value, isNull);
    });

    test('not signed in (empty read) keeps the old ranks', () async {
      SharedPreferences.setMockInitialValues({
        RankChange.prefsKey: jsonEncode({_party: 20}),
      });
      await RankChange.checkOnce(
        monthKey: _month,
        delay: Duration.zero,
        loadRanks: (_) async => const {},
      );
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString(RankChange.prefsKey)!), {_party: 20});
      expect(RankChange.line.value, isNull);
    });

    test('shipped default is on', () {
      expect(RemoteTune.rankChangeStrip, isTrue);
      expect(RemoteTune.defaults[RemoteTune.keyRankChangeStrip], isTrue);
    });
  });

  testWidgets('strip shows the line, hides on tap and after a while', (
    tester,
  ) async {
    final director = await _bootDirector();
    SharedPreferences.setMockInitialValues({
      RankChange.prefsKey: jsonEncode({_party: 15}),
    });
    RankChange.debugRunInTests = true;
    PlayGamesBridge.debugLoadMyRanks = (_) async => {_party: 12};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RankChangeStrip(director: director, monthKey: _month),
        ),
      ),
    );
    expect(find.byKey(RankChangeStripKeys.strip), findsNothing);
    await tester.pump(RankChange.startDelay);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(RankChangeStripKeys.strip), findsOneWidget);
    expect(find.text('Up 3 places on PARTY'), findsOneWidget);
    expect(find.text('Now #12'), findsOneWidget);

    await tester.tap(find.byKey(RankChangeStripKeys.strip));
    await tester.pump();
    expect(find.byKey(RankChangeStripKeys.strip), findsNothing);

    // Next launch: it leaves by itself.
    RankChange.debugReset();
    SharedPreferences.setMockInitialValues({
      RankChange.prefsKey: jsonEncode({_party: 10}),
    });
    await tester.pumpWidget(const SizedBox());
    director.dispose();
    await tester.pump(RankChange.visibleFor);
    final director2 = await _bootDirector();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RankChangeStrip(director: director2, monthKey: _month),
        ),
      ),
    );
    await tester.pump(RankChange.startDelay);
    await tester.pump();
    await tester.pump();
    expect(find.text('2 players passed you on PARTY'), findsOneWidget);
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
    await tester.pump(RankChange.visibleFor);
    expect(find.byKey(RankChangeStripKeys.strip), findsNothing);
    await tester.pumpWidget(const SizedBox());
    director2.dispose();
    await tester.pump(RankChange.visibleFor);
  });

  testWidgets('climb plays a gold flash; battery saver keeps the line calm', (
    tester,
  ) async {
    final director = await _bootDirector();
    SharedPreferences.setMockInitialValues({
      RankChange.prefsKey: jsonEncode({_party: 15}),
    });
    RankChange.debugRunInTests = true;
    PlayGamesBridge.debugLoadMyRanks = (_) async => {_party: 12};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RankChangeStrip(director: director, monthKey: _month),
        ),
      ),
    );
    await tester.pump(RankChange.startDelay);
    await tester.pump();
    await tester.pump();
    expect(find.byType(TweenAnimationBuilder<double>), findsOneWidget);

    director.setBatterySaver(true);
    await tester.pump();
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
    expect(find.text('Up 3 places on PARTY'), findsOneWidget);
    RankChange.dismiss();
    await tester.pumpWidget(const SizedBox());
    director.dispose();
    await tester.pump(RankChange.visibleFor);
  });

  testWidgets('tap opens RANKS and the shown and tap events are counted', (
    tester,
  ) async {
    final director = await _bootDirector();
    SharedPreferences.setMockInitialValues({
      RankChange.prefsKey: jsonEncode({_party: 15}),
    });
    RankChange.debugRunInTests = true;
    PlayGamesBridge.debugLoadMyRanks = (_) async => {_party: 12};
    final events = <String>[];
    AppAnalytics.debugSink = (name, params) =>
        events.add('$name:${params?['dir']}');
    addTearDown(() => AppAnalytics.debugSink = null);
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RankChangeStrip(
            director: director,
            monthKey: _month,
            onOpen: () => opened++,
          ),
        ),
      ),
    );
    await tester.pump(RankChange.startDelay);
    await tester.pump();
    await tester.pump();
    expect(events, contains('${AnalyticsEvents.rankChangeShown}:up'));
    await tester.tap(find.byKey(RankChangeStripKeys.strip));
    await tester.pump();
    expect(opened, 1);
    expect(events, contains('${AnalyticsEvents.rankChangeTap}:up'));
    expect(find.byKey(RankChangeStripKeys.strip), findsNothing);
    await tester.pumpWidget(const SizedBox());
    director.dispose();
    await tester.pump(RankChange.visibleFor);
  });
}
