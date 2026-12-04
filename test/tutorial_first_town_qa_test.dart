import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/home_layout.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/core/tutorial_machine.dart';
import 'package:idle_party/core/tutorial_progress.dart';
import 'package:idle_party/ui/shell/play_shell.dart';
import 'package:idle_party/ui/shell/tutorial_overlay.dart';
import 'package:idle_party/ui/shell/tutorial_spot.dart';

import 'shell_golden_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ensureShellGoldenFonts);

  test('OK dismisses every chain step card', () {
    for (final step in TutorialSteps.chain) {
      var state = TutorialMachine.sync(_chainCardState(step)).state;
      final ack = TutorialMachine.acknowledgeCard(state, step);
      expect(ack.state.tutorialProgress.cardDismissedId(step), isTrue);
      final shown = TutorialPresenter.card(ack.state);
      expect(shown == null || shown.id != step, isTrue, reason: step);
      expect(ack.state.tutorialProgress.status, TutorialStatus.active);
    }
  });

  testWidgets('train step card does not cover MARKET or ENTER', (
    tester,
  ) async {
    var state = GameLogic.enterDungeon(GameLogic.createInitialState());
    state = GameLogic.completeCurrentRoom(
      state,
      goldGain: 0,
      skipLootRoll: true,
    );
    state = state.copyWith(
      tutorialProgress: TutorialProgress.newGame.copyWith(
        stepId: TutorialSteps.beatBoss,
        fastForwarded: true,
        started: true,
        watchFightMs: TutorialMachine.watchFightMs,
        settled: const [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
        ],
      ),
    );
    final director = GameDirector.preview(initialState: state);
    final router = MenuRouter();
    await director.boot(deferCombatLoop: true);
    director.spatial!.awaitingExit = true;
    director.spatial!.exitWaitTimer = 10;
    await _pumpPlay(tester, director, router);
    director.tickDungeonClock();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(director.state.inDungeon, isFalse);
    await tester.tap(find.text('OK'));
    await tester.pump();
    expect(TutorialPresenter.card(director.state)?.id, TutorialSteps.trainPower);

    final card = tester.getRect(find.byKey(const ValueKey('tutorial-card-body')));
    final enter = tester.getRect(find.text('ENTER DUNGEON'));
    expect(card.overlaps(enter), isFalse);
    final market = TutorialSpots.instance.of(TutorialAnchor.market);
    if (market != null) {
      expect(card.overlaps(market), isFalse);
    }
    await tester.tap(find.text('OK'));
    await tester.pump();
    expect(TutorialPresenter.card(director.state), isNull);
    director.dispose();
    router.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  });

  testWidgets('first town arrival shows at most two modal cards in a row', (
    tester,
  ) async {
    var state = GameLogic.enterDungeon(GameLogic.createInitialState());
    state = GameLogic.completeCurrentRoom(
      state,
      goldGain: 0,
      skipLootRoll: true,
    );
    state = state.copyWith(
      tutorialProgress: TutorialProgress.newGame.copyWith(
        stepId: TutorialSteps.beatBoss,
        fastForwarded: true,
        started: true,
        watchFightMs: TutorialMachine.watchFightMs,
        settled: const [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
        ],
      ),
    );
    final director = GameDirector.preview(initialState: state);
    final router = MenuRouter();
    await director.boot(deferCombatLoop: true);
    final world = director.spatial!;
    world.awaitingExit = true;
    world.exitWaitTimer = 10;
    await _pumpPlay(tester, director, router);
    director.tickDungeonClock();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    expect(director.state.inDungeon, isFalse);
    expect(TutorialPresenter.card(director.state)?.id, TutorialSteps.townReturn);
    await tester.tap(find.text('OK'));
    await tester.pump();
    expect(TutorialPresenter.card(director.state)?.id, TutorialSteps.trainPower);
    await tester.tap(find.text('OK'));
    await tester.pump();
    expect(TutorialPresenter.card(director.state), isNull);
    expect(director.state.tutorialProgress.lessonBurstCount, lessThanOrEqualTo(2));
    director.dispose();
    router.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  });

  test('legacy skip reopen keeps card dismissed until OK works again', () {
    var state = GameLogic.createInitialState().copyWith(
      bossVictories: 1,
      highestFloorCleared: 1,
      homeLayout: HomeLayout.home,
      tutorialProgress: TutorialProgress.existingGame.copyWith(
        status: TutorialStatus.skipped,
        skippedViaSettings: false,
        stepId: TutorialSteps.trainPower,
        started: true,
        cardDismissed: const [TutorialSteps.trainPower],
      ),
    );
    state = TutorialMachine.sync(state).state;
    expect(state.tutorialProgress.cardDismissedId(TutorialSteps.trainPower), isTrue);
    final shown = TutorialPresenter.card(state);
    expect(
      shown == null || shown.id != TutorialSteps.trainPower,
      isTrue,
    );
    expect(
      TutorialPresenter.dismissedHint(state)?.id,
      TutorialSteps.trainPower,
    );
  });
}

GameState _chainCardState(String step) {
  final settled = <String>[];
  for (final id in TutorialSteps.chain) {
    if (id == step) break;
    settled.add(id);
  }
  return GameLogic.createInitialState().copyWith(
    homeLayout: HomeLayout.home,
    homePanelFull: true,
    inDungeon: step != TutorialSteps.enterCave &&
        step != TutorialSteps.wearGear,
    bossVictories: step == TutorialSteps.trainPower ||
            step == TutorialSteps.wearGear ||
            step == TutorialSteps.godHand
        ? 1
        : 0,
    highestFloorCleared: step == TutorialSteps.reachBoss ||
            step == TutorialSteps.beatBoss
        ? 1
        : 0,
    tutorialProgress: TutorialProgress.newGame.copyWith(
      stepId: step,
      started: true,
      fastForwarded: true,
      watchFightMs: TutorialMachine.watchFightMs,
      settled: settled,
    ),
  );
}

GameState _walkHomeTrainState() {
  return GameLogic.createInitialState().copyWith(
    homeLayout: HomeLayout.home,
    homePanelFull: true,
    bossVictories: 1,
    highestFloorCleared: 1,
    tutorialProgress: TutorialProgress.newGame.copyWith(
      stepId: TutorialSteps.trainPower,
      started: true,
      fastForwarded: true,
      settled: const [
        TutorialSteps.enterCave,
        TutorialSteps.watchFight,
        TutorialSteps.reachBoss,
        TutorialSteps.beatBoss,
      ],
    ),
  );
}

Future<void> _pumpPlay(
  WidgetTester tester,
  GameDirector director,
  MenuRouter router,
) async {
  tester.view.physicalSize = const Size(360, 780);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: PlayShell(director: director, router: router),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  expect(tester.takeException(), isNull);
}