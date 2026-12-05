import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/home_layout.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/core/meta_systems.dart';
import 'package:idle_party/core/tutorial_machine.dart';
import 'package:idle_party/core/tutorial_progress.dart';
import 'package:idle_party/ui/game_theme.dart';
import 'package:idle_party/ui/shell/play_shell.dart';
import 'package:idle_party/ui/shell/tutorial_spot.dart';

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
  });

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
