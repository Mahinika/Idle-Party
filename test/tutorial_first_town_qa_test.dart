import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/home_layout.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/core/tutorial_lessons.dart';
import 'package:idle_party/core/tutorial_machine.dart';
import 'package:idle_party/core/tutorial_progress.dart';
import 'package:idle_party/ui/shell/play_shell.dart';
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

  testWidgets('train step card does not cover STORE or ENTER', (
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
    expect(
      TutorialPresenter.card(director.state, router: router)?.id,
      TutorialSteps.trainPower,
    );

    final card = tester.getRect(find.byKey(const ValueKey('tutorial-card-body')));
    final enter = tester.getRect(find.text('ENTER DUNGEON'));
    expect(card.overlaps(enter), isFalse);
    final market = TutorialSpots.instance.of(TutorialAnchor.market);
    if (market != null) {
      expect(card.overlaps(market), isFalse);
    }
    await tester.tap(find.text('OK'));
    await tester.pump();
    expect(
      TutorialPresenter.card(director.state, router: router),
      isNull,
      reason: 'town tip waits while the action drawer is open',
    );
    director.setHomePanelFull(false);
    await tester.pump();
    expect(
      TutorialPresenter.card(director.state, router: router)?.id,
      TutorialSteps.townReturn,
    );
    await tester.tap(find.text('OK'));
    await tester.pump();
    expect(TutorialPresenter.card(director.state, router: router), isNull);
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
    expect(
      TutorialPresenter.card(director.state, router: router)?.id,
      TutorialSteps.trainPower,
    );
    await tester.tap(find.text('OK'));
    await tester.pump();
    director.setHomePanelFull(false);
    await tester.pump();
    expect(
      TutorialPresenter.card(director.state, router: router)?.id,
      TutorialSteps.townReturn,
    );
    await tester.tap(find.text('OK'));
    await tester.pump();
    expect(TutorialPresenter.card(director.state, router: router), isNull);
    expect(director.state.tutorialProgress.lessonBurstCount, lessThanOrEqualTo(2));
    director.dispose();
    router.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  });

  test('after first TRAIN buy hub tips wait; burst allows two modals', () {
    var state = GameLogic.createInitialState().copyWith(
      highestFloorCleared: 1,
      bossVictories: 1,
      homeLayout: HomeLayout.home,
      homePanelFull: false,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        stepId: TutorialSteps.trainPower,
        fastForwarded: true,
        started: true,
        settled: const [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
          TutorialSteps.beatBoss,
        ],
      ),
    );
    state = TutorialMachine.sync(state).state;
    state = TutorialMachine.dismissTip(state, TutorialSteps.townReturn).state;
    state = TutorialMachine.acknowledgeCard(state, TutorialSteps.trainPower)
        .state;
    state = GameLogic.upgradeAttack(state.copyWith(gold: 50_000));
    state = TutorialMachine.sync(state).state;
    expect(GameLogic.hasForgePurchases(state), isTrue);

    final market = MenuRouter()
      ..open(MenuRoute.gold, gold: GoldPanel.market);
    addTearDown(market.dispose);
    market.close();

    expect(
      TutorialPresenter.card(state, router: market)?.id,
      isNot(TutorialSteps.scrollsDaily),
    );
    expect(
      TutorialPresenter.card(state, router: market)?.id,
      isNot(TutorialSteps.farmStrength),
    );
    expect(
      TutorialPresenter.card(state, router: market)?.id,
      isNot(TutorialSteps.campAbout),
    );

    var shown = 0;
    while (shown < 3) {
      final card = TutorialPresenter.card(state, router: market);
      if (card == null) break;
      shown++;
      expect(shown, lessThanOrEqualTo(2));
      if (TutorialSteps.isLesson(card.id)) {
        state = TutorialMachine.dismissTip(state, card.id).state;
      } else {
        state = TutorialMachine.acknowledgeCard(state, card.id).state;
      }
    }
    expect(TutorialPresenter.card(state, router: market), isNull);

    state = state.copyWith(
      tutorialProgress: state.tutorialProgress.copyWith(
        stepId: TutorialSteps.godHand,
        settled: [
          ...state.tutorialProgress.settled,
          TutorialSteps.wearGear,
          TutorialSteps.godHand,
        ],
      ),
    );
    state = TutorialMachine.notePromptCalm(state).state;
    expect(
      TutorialPresenter.card(state, router: market)?.id,
      TutorialSteps.scrollsDaily,
    );
  });

  testWidgets('closing STORE after TRAIN buy shows at most two modals', (
    tester,
  ) async {
    var state = GameLogic.enterDungeon(GameLogic.createInitialState());
    state = GameLogic.completeCurrentRoom(
      state,
      goldGain: 0,
      skipLootRoll: true,
    );
    state = state.copyWith(
      gold: 50_000,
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

    if (find.text('OK').evaluate().isNotEmpty) {
      await tester.tap(find.text('OK'));
      await tester.pump();
    }
    if (find.text('OK').evaluate().isNotEmpty) {
      await tester.tap(find.text('OK'));
      await tester.pump();
    }

    director.setHomePanelFull(false);
    await tester.pump();
    while (find.text('OK').evaluate().isNotEmpty) {
      await tester.tap(find.text('OK'));
      await tester.pump();
    }

    final upgraded = TutorialMachine.sync(
      GameLogic.upgradeAttack(director.state),
    ).state;
    director.debugHoldSave(upgraded);
    expect(GameLogic.hasForgePurchases(director.state), isTrue);

    router.open(MenuRoute.gold, gold: GoldPanel.market);
    await tester.pump();
    router.close();
    await tester.pump();

    var modals = 0;
    String? previousId;
    while (modals < 6) {
      final card = TutorialPresenter.card(director.state, router: router);
      if (card == null) break;
      expect(card.id, isNot(previousId));
      previousId = card.id;
      expect(
        card.id,
        isNot(anyOf(
          TutorialSteps.scrollsDaily,
          TutorialSteps.farmStrength,
          TutorialSteps.campAbout,
        )),
      );
      modals++;
      expect(modals, lessThanOrEqualTo(2));
      if (TutorialSteps.isLesson(card.id)) {
        director.dismissTutorialTip(card.id);
      } else {
        director.acknowledgeTutorialCard(card.id);
      }
      await tester.pump();
    }
    // Town landing already spent the two-modal burst; hub tips wait for calm.
    expect(modals, 0);

    director.dispose();
    router.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  });

  test('new-game chain cards share one 5-step counter', () {
    var train = GameLogic.createInitialState().copyWith(
      homeLayout: HomeLayout.home,
      bossVictories: 1,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        stepId: TutorialSteps.trainPower,
        fastForwarded: true,
        started: true,
        settled: const [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
          TutorialSteps.beatBoss,
        ],
      ),
    );
    train = TutorialMachine.sync(train).state;
    train = TutorialMachine.dismissTip(train, TutorialSteps.townReturn).state;
    expect(TutorialPresenter.card(train)?.id, TutorialSteps.trainPower);
    expect(
      TutorialPresenter.card(train)?.counter,
      'Step 4 of 4',
    );
    final god = GameLogic.enterDungeon(
      train.copyWith(
        tutorialProgress: train.tutorialProgress.copyWith(
          stepId: TutorialSteps.godHand,
          settled: [
            ...train.tutorialProgress.settled,
            TutorialSteps.trainPower,
            TutorialSteps.wearGear,
          ],
        ),
      ),
    );
    expect(
      TutorialPresenter.card(god)?.counter,
      'TIP',
    );
  });

  test('town craft lesson does not repeat back-to-back or as craft tip', () {
    var state = GameLogic.createInitialState().copyWith(
      highestFloorCleared: 1,
      bossVictories: 1,
      homeLayout: HomeLayout.home,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        stepId: TutorialSteps.godHand,
        fastForwarded: true,
        started: true,
        settled: [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
          TutorialSteps.beatBoss,
          TutorialSteps.trainPower,
          TutorialSteps.wearGear,
        ],
      ),
    );
    state = TutorialMachine.sync(state).state;
    state = TutorialMachine.dismissTip(state, TutorialSteps.townReturn).state;
    final craft = MenuRouter()
      ..open(MenuRoute.more, more: MoreSection.craft);
    addTearDown(craft.dispose);
    expect(TutorialPresenter.card(state, router: craft), isNull);
    expect(
      TutorialLessons.inlineSheetLesson(state, craft)?.id,
      TutorialSteps.townCraft,
    );
    state = TutorialMachine.dismissTip(state, TutorialSteps.townCraft).state;
    expect(
      TutorialPresenter.card(state, router: craft)?.id,
      isNot(TutorialSteps.townCraft),
    );
    expect(
      TutorialPresenter.card(state, router: craft)?.id,
      isNot(TutorialSteps.craftTip),
    );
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