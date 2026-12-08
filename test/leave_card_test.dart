import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/away_fight_tip.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/home_layout.dart';
import 'package:idle_party/core/leave_card.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/ui/shell/leave_card_dialog.dart';
import 'package:idle_party/ui/shell/play_shell.dart';

GameState _fresh() => GameLogic.createInitialState();

GameState _afterBoss({bool claimed = false, int clears = 0}) {
  final s = _fresh();
  return s.copyWith(
    bossVictories: 1,
    metaDepth: s.metaDepth.copyWith(
      dailyVaultClaimed: claimed,
      dailyVaultClears: clears,
    ),
  );
}

void main() {
  group('LeaveCard.of', () {
    test('before the first boss it names the boss and where they fight', () {
      final card = LeaveCard.of(_fresh());
      expect(card.waits, 'Next time: the first boss on floor 2.');
      expect(card.vault, isFalse);
      expect(card.away, LeaveCard.hubAway);

      final cave = LeaveCard.of(_fresh().copyWith(inDungeon: true));
      expect(cave.away, AwayFightTip.line);
    });

    test('claimed vault names tomorrow by check-in and prize', () {
      final s = _afterBoss(claimed: true);
      final pay = GameLogic.checkInPayout(s);
      final card = LeaveCard.of(s);
      expect(card.title, 'See you tomorrow');
      expect(card.waits, 'Tomorrow: ${pay.name} · ${pay.prize}.');
      expect(card.waits, contains('Check-in'));
      expect(card.vault, isTrue);
    });

    test('a claimable vault says claim it today, not tomorrow', () {
      final s = _afterBoss(clears: GameLogic.dailyVaultClearTarget);
      expect(GameLogic.canClaimDailyVault(s), isTrue);
      final card = LeaveCard.of(s);
      expect(card.title, 'Before you go');
      expect(card.waits, contains('Claim it before the day ends'));
      expect(card.waits, contains(GameLogic.checkInPayout(s).name));
      expect(card.waits.toLowerCase(), isNot(contains('tomorrow')));
    });

    test('no clear yet today says one clear fills the vault', () {
      final s = _afterBoss();
      expect(GameLogic.canClaimDailyVault(s), isFalse);
      final card = LeaveCard.of(s);
      expect(card.waits, startsWith('One clear today fills the vault:'));
      expect(card.waits, contains(GameLogic.checkInPayout(s).prize));
    });
  });

  testWidgets('card shows the picture and lines; EXIT leaves, STAY stays', (
    tester,
  ) async {
    final director = GameDirector.preview(
      initialState: _afterBoss(claimed: true),
    );
    addTearDown(director.dispose);
    var exits = 0;
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    final card = LeaveCard.of(director.state);

    unawaited(showLeaveCard(ctx, director, onExit: () => exits++));
    await tester.pumpAndSettle();
    expect(find.text('See you tomorrow'), findsOneWidget);
    expect(find.text(card.waits), findsOneWidget);
    expect(find.text(card.away), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(LeaveCardBody),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text(LeaveCard.stayLabel));
    await tester.pumpAndSettle();
    expect(find.text('See you tomorrow'), findsNothing);
    expect(exits, 0);

    unawaited(showLeaveCard(ctx, director, onExit: () => exits++));
    await tester.pumpAndSettle();
    await tester.tap(find.text(LeaveCard.exitLabel));
    await tester.pumpAndSettle();
    expect(exits, 1);
  });

  testWidgets('back at the home root opens the leave card', (tester) async {
    final director = GameDirector.preview(
      initialState: GameLogic.createInitialState().copyWith(
        homeLayout: HomeLayout.home,
      ),
    );
    var directorLive = true;
    addTearDown(() {
      if (directorLive) director.dispose();
    });
    final router = MenuRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp(home: PlayShell(director: director, router: router)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final pop = find.descendant(
      of: find.byType(PlayShell),
      matching: find.byWidgetPredicate((w) => w is PopScope),
    );
    final scope = tester.widget<PopScope>(pop.first);
    expect(scope.canPop, isFalse);
    scope.onPopInvokedWithResult?.call(false, null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(LeaveCardBody), findsOneWidget);
    expect(find.text(LeaveCard.exitLabel), findsOneWidget);
    expect(find.text(LeaveCard.stayLabel), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    director.dispose();
    directorLive = false;
    await tester.pump(const Duration(milliseconds: 400));
  });
}
