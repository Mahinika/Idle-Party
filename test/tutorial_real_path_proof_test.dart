import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/home_layout.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/core/meta_systems.dart';
import 'package:idle_party/core/tutorial_machine.dart';
import 'package:idle_party/core/tutorial_progress.dart';
import 'package:idle_party/core/tutorial_prompt_queue.dart';
import 'package:idle_party/ui/first_session_tips.dart';
import 'package:idle_party/ui/game_theme.dart';
import 'package:idle_party/ui/game_button.dart';
import 'package:idle_party/ui/shell/play_shell.dart';
import 'package:idle_party/ui/shell/tutorial_spot.dart';
import 'package:idle_party/ui/shell/wipe_overlay.dart';

import 'shell_golden_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ensureShellGoldenFonts);

  testWidgets('proof 1: town GOLD dock TRAIN tab keeps touch width under ring',
      (tester) async {
    var state = GameLogic.createInitialState().copyWith(
      homeLayout: HomeLayout.home,
      bossVictories: 1,
      highestFloorCleared: 2,
      gold: 500,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        stepId: TutorialSteps.trainPower,
        started: true,
        fastForwarded: true,
        watchFightMs: TutorialMachine.watchFightMs,
        settled: const [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
          TutorialSteps.beatBoss,
        ],
      ),
    );
  state = TutorialMachine.acknowledgeCard(state, TutorialSteps.trainPower).state;

    final director = GameDirector.preview(initialState: state);
    final router = MenuRouter()..open(MenuRoute.gold, gold: GoldPanel.market);

    await _pumpPlaytestShell(tester, director, router);
    await _pumpSpotLayout(tester);

    final train = TutorialSpots.instance.of(TutorialAnchor.train);
    expect(train, isNotNull);
    expect(train!.width, greaterThanOrEqualTo(GameTheme.minTouch - 0.5));

    director.dispose();
    router.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('proof 2: first town arrival shows one chain card, not stacked tips',
      (tester) async {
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

    await _pumpPlaytestShell(tester, director, router);
    director.tickDungeonClock();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    expect(director.state.inDungeon, isFalse);
    expect(
      TutorialPresenter.card(director.state, router: router)?.id,
      TutorialSteps.trainPower,
    );
    expect(find.textContaining('Town square'), findsNothing);
    expect(find.textContaining('Achievement unlocked'), findsNothing);

    final withAchievement = MetaSystems.evaluateAchievements(
      director.state.copyWith(metaDepth: director.state.metaDepth),
    );
    expect(
      TutorialMachine.shouldDeferAchievementToast(
        withAchievement,
        router: router,
      ),
      isTrue,
    );

    director.dispose();
    router.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  });

  testWidgets('proof 3: godHand hint hides on wipe screen', (tester) async {
    var state = GameLogic.enterDungeon(
      GameLogic.createInitialState().copyWith(
        tutorialProgress: TutorialProgress.newGame.copyWith(
          stepId: TutorialSteps.godHand,
          started: true,
          fastForwarded: true,
          watchFightMs: TutorialMachine.watchFightMs,
          settled: const [
            TutorialSteps.enterCave,
            TutorialSteps.watchFight,
            TutorialSteps.reachBoss,
            TutorialSteps.beatBoss,
            TutorialSteps.trainPower,
            TutorialSteps.wearGear,
          ],
        ),
      ),
    );
    state = TutorialMachine.acknowledgeCard(state, TutorialSteps.godHand).state;
    state = state.copyWith(
      heroRoster: [
        for (final h in state.heroRoster) h.copyWith(currentHp: 0),
      ],
    );
    expect(state.isPartyDefeated, isTrue);

    final director = GameDirector.preview(initialState: state);
    final router = MenuRouter();
    director.debugHoldSave(state);
    director.debugRebuildFight();
    director.debugSetAwaitingWipe(true);

    await _pumpPlaytestShell(tester, director, router);
    expect(find.textContaining('Long-press the fight'), findsNothing);

    director.dispose();
    router.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    for (var i = 0; i < 150; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  });

  testWidgets(
    'proof 5a: first-session wipe keeps panel bright and RETRY tappable',
    (tester) async {
      var state = GameLogic.enterDungeon(
        GameLogic.createInitialState().copyWith(
          tutorialProgress: TutorialProgress.newGame.copyWith(
            stepId: TutorialSteps.watchFight,
            started: true,
            fastForwarded: true,
            settled: const [TutorialSteps.enterCave],
          ),
        ),
      );
      state = state.copyWith(
        heroRoster: [
          for (final h in state.heroRoster) h.copyWith(currentHp: 0),
        ],
      );
      expect(state.isPartyDefeated, isTrue);

      final director = GameDirector.preview(initialState: state);
      final router = MenuRouter();
      director.debugHoldSave(state);
      director.debugRebuildFight();
      director.debugSetAwaitingWipe(true);

      await _pumpPlaytestShell(tester, director, router);
      expect(find.byType(DungeonWipePanel), findsOneWidget);
      expect(find.byKey(const ValueKey('tutorial-scrim')), findsNothing);

      final retry = find.widgetWithText(GameButton, 'RETRY FLOOR');
      expect(retry, findsOneWidget);
      await tester.tap(retry);
      await tester.pump();
      expect(director.awaitingWipeChoice, isFalse);

      director.dispose();
      router.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
      for (var i = 0; i < 150; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    },
  );

  testWidgets(
    'proof 5b: cave fight hides Close this sheet when no sheet is open',
    (tester) async {
      var state = GameLogic.enterDungeon(
        GameLogic.createInitialState().copyWith(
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
        ),
      );
      final director = GameDirector.preview(initialState: state);
      final router = MenuRouter()..noteVaultOpened();
      director.debugHoldSave(state);
      director.debugRebuildFight();

      await _pumpPlaytestShell(tester, director, router);
      expect(find.textContaining('Close this sheet'), findsNothing);
      expect(router.vaultLesson, isTrue);
      expect(router.isOpen, isFalse);
      expect(router.homeGoldSheetOpen, isFalse);

      director.dispose();
      router.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
      for (var i = 0; i < 150; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    },
  );

  testWidgets('proof 4: VAULT lesson waits until GOLD sheet closes', (
    tester,
  ) async {
    var state = GameLogic.createInitialState().copyWith(
      homeLayout: HomeLayout.home,
      bossVictories: 1,
      gold: 50_000,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        stepId: TutorialSteps.godHand,
        started: true,
        fastForwarded: true,
        watchFightMs: TutorialMachine.watchFightMs,
        settled: const [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
          TutorialSteps.beatBoss,
          TutorialSteps.trainPower,
          TutorialSteps.wearGear,
        ],
      ),
    );
    state = TutorialMachine.sync(
      GameLogic.upgradeAttack(state),
    ).state;
    state = TutorialMachine.dismissTip(state, TutorialSteps.townReturn).state;
    state = TutorialMachine.acknowledgeCard(state, TutorialSteps.trainPower)
        .state;

    final director = GameDirector.preview(initialState: state);
    final router = MenuRouter()
      ..noteVaultOpened()
      ..open(MenuRoute.gold, gold: GoldPanel.market);

    expect(
      TutorialPresenter.card(director.state, router: router)?.id,
      isNot(TutorialSteps.townVault),
    );

    await _pumpPlaytestShell(tester, director, router);
    expect(find.textContaining('Daily Vault'), findsNothing);

    router.close();
    director.noteTutorialPromptCalm();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final vaultCard = TutorialPresenter.card(director.state, router: router);
    expect(vaultCard?.id, TutorialSteps.townVault);

    director.dispose();
    router.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('proof 5: boss walk-home never queues three modals in one burst', () {
    final router = MenuRouter();
    addTearDown(router.dispose);
    var state = GameLogic.enterDungeon(GameLogic.createInitialState());
    state = state.copyWith(
      currentRoom: state.currentRoom.copyWith(
        floorNumber: GameLogic.firstBossFloor,
      ),
      tutorialProgress: TutorialProgress.newGame.copyWith(
        started: true,
        stepId: TutorialSteps.beatBoss,
        fastForwarded: true,
        watchFightMs: TutorialMachine.watchFightMs,
        settled: const [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
        ],
      ),
    );
    expect(
      TutorialPresenter.card(state, router: router)?.id,
      isNot(TutorialSteps.bossCard),
    );

    var consecutive = 0;
    for (var pass = 0; pass < 6; pass++) {
      final card = TutorialPresenter.card(state, router: router);
      if (card == null) break;
      consecutive++;
      expect(consecutive, lessThanOrEqualTo(2));
      if (TutorialSteps.isLesson(card.id) ||
          card.id == TutorialSteps.shopTip ||
          card.id == TutorialSteps.craftTip) {
        state = TutorialMachine.dismissTip(state, card.id, router: router).state;
      } else {
        state = TutorialMachine.acknowledgeCard(
          state,
          card.id,
          router: router,
        ).state;
      }
      if (consecutive >= 2) {
        expect(
          TutorialPromptQueue.modalGapOpen(state.tutorialProgress, state),
          isFalse,
        );
        state = TutorialMachine.notePromptCalm(state).state;
        consecutive = 0;
      }
    }

    state = GameLogic.leaveDungeon(state);
    state = TutorialMachine.notePromptCalm(state).state;
    consecutive = 0;
    for (var pass = 0; pass < 4; pass++) {
      final card = TutorialPresenter.card(state, router: router);
      if (card == null) break;
      consecutive++;
      expect(consecutive, lessThanOrEqualTo(2));
      if (TutorialSteps.isLesson(card.id)) {
        state = TutorialMachine.dismissTip(state, card.id, router: router).state;
      } else {
        state = TutorialMachine.acknowledgeCard(
          state,
          card.id,
          router: router,
        ).state;
      }
    }
    expect(
      TutorialPresenter.card(state, router: router)?.id,
      isNot(TutorialSteps.bossCard),
    );
  });

  testWidgets('proof 6: godHand hint clears on fist tap', (tester) async {
    var state = GameLogic.enterDungeon(
      GameLogic.createInitialState().copyWith(
        tutorialProgress: TutorialProgress.newGame.copyWith(
          stepId: TutorialSteps.godHand,
          started: true,
          fastForwarded: true,
          watchFightMs: TutorialMachine.watchFightMs,
          settled: const [
            TutorialSteps.enterCave,
            TutorialSteps.watchFight,
            TutorialSteps.reachBoss,
            TutorialSteps.beatBoss,
            TutorialSteps.trainPower,
            TutorialSteps.wearGear,
          ],
        ),
      ),
    );
    state = TutorialMachine.acknowledgeCard(state, TutorialSteps.godHand).state;

    final director = GameDirector.preview(initialState: state);
    final router = MenuRouter();
    director.debugHoldSave(state);
    director.debugRebuildFight();

    await _pumpPlaytestShell(tester, director, router);
    expect(find.textContaining('Long-press the fight'), findsOneWidget);

    director.godHandAtFocus();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    expect(director.state.tutorialProgress.settledStep(TutorialSteps.godHand), isTrue);
    expect(find.textContaining('Long-press the fight'), findsNothing);

    director.dispose();
    router.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('proof 7: godHand coach clears when fight timer auto-settles',
      (tester) async {
    var state = GameLogic.enterDungeon(
      GameLogic.createInitialState().copyWith(
        tutorialProgress: TutorialProgress.newGame.copyWith(
          stepId: TutorialSteps.godHand,
          started: true,
          fastForwarded: true,
          watchFightMs: TutorialMachine.watchFightMs,
          settled: const [
            TutorialSteps.enterCave,
            TutorialSteps.watchFight,
            TutorialSteps.reachBoss,
            TutorialSteps.beatBoss,
            TutorialSteps.trainPower,
            TutorialSteps.wearGear,
          ],
        ),
      ),
    );
    state = TutorialMachine.acknowledgeCard(state, TutorialSteps.godHand).state;

    final director = GameDirector.preview(initialState: state);
    final router = MenuRouter();
    director.debugHoldSave(state);
    director.debugRebuildFight();

    await _pumpPlaytestShell(tester, director, router);
    expect(find.textContaining('Long-press the fight'), findsOneWidget);
    expect(director.state.seenTips, isNot(contains('godhand')));

    director.debugNoteTutorialFightMs(TutorialMachine.godHandFightMs);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    expect(director.state.tutorialProgress.settledStep(TutorialSteps.godHand), isTrue);
    expect(director.state.seenTips, contains('godhand'));
    expect(
      FirstSessionTips.active(director.state, inDungeon: true),
      isNull,
    );
    expect(find.textContaining('Long-press the fight'), findsNothing);

    director.dispose();
    router.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Future<void> _pumpPlaytestShell(
  WidgetTester tester,
  GameDirector director,
  MenuRouter router,
) async {
  bindA56PlaytestView(tester);
  await tester.pumpWidget(
    MediaQuery(
      data: a56PlaytestMedia,
      child: MaterialApp(
        home: RepaintBoundary(
          key: const ValueKey('tutorial-proof-capture'),
          child: PlayShell(director: director, router: router),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 80));
  expect(tester.takeException(), isNull);
}

Future<void> _pumpSpotLayout(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}
