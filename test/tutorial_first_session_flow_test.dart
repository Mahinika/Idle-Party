import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/home_layout.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/core/tutorial_machine.dart';
import 'package:idle_party/core/tutorial_progress.dart';
import 'package:idle_party/core/tutorial_prompt_queue.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/ui/shell/discord_thanks_overlay.dart';
import 'package:idle_party/ui/shell/home/home_shell.dart';

/// Intended first session. One chain step at a time.
///
/// | Step | Shows on | Points at | Completes | Off-path | Resume |
/// | enter_cave | town | ENTER DUNGEON | enter the cave | sheet: Close, then ENTER | close the sheet |
/// | watch_fight | cave | the fight | 3.5s of fight | town or sheet: ENTER / Close | go back to the cave |
/// | reach_boss | cave | the fight | reach floor 2 | same as watch | same |
/// | beat_boss | cave | the fight | boss kill | same as watch | same |
/// | train_power | town | TRAIN | buy a TRAIN power | MARKET tab: Tap TRAIN; other sheet: Close | open TRAIN |
/// | wear_gear | town | HEROES | wear a drop | other sheet: Close, then HEROES | open HEROES |
/// | god_hand | cave | the fist | a smash | town: ENTER; sheet: Close | enter the cave |
///
/// A modal is optional and caps at two in a row. The line stays after OK.
/// Lessons and Discord wait until the guide is done or their own screen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('first session keeps one next action through a MARKET detour', (
    tester,
  ) async {
    final director = GameDirector.preview(
      initialState: GameLogic.createInitialState().copyWith(
        homeLayout: HomeLayout.home,
        homePanelFull: true,
        tutorialProgress: TutorialProgress.newGame,
      ),
    );
    final router = MenuRouter();
    await director.boot(deferCombatLoop: true);
    await _pump(tester, director, router);

    expect(director.state.tutorialProgress.stepId, TutorialSteps.enterCave);
    _expectOneNext(tester, director);
    expect(find.text('THANK YOU'), findsNothing);
    expect(find.byKey(const ValueKey('tutorial-scrim')), findsOneWidget);

    await tester.tap(find.text('OK'));
    await tester.pump();
    expect(director.state.tutorialProgress.stepId, TutorialSteps.enterCave);
    expect(find.byKey(const ValueKey('tutorial-card-body')), findsNothing);
    expect(find.byKey(const ValueKey('tutorial-scrim')), findsNothing);
    _expectOneNext(tester, director);

    for (final id in TutorialSteps.chain) {
      final pinned = _pinned(id);
      director.debugHoldSave(pinned);
      if (pinned.inDungeon) {
        director.debugAttachSpatial(SpatialCombat.build(pinned));
      }
      router.close();
      await _pump(tester, director, router);
      expect(director.state.tutorialProgress.stepId, id);
      _expectOneNext(tester, director);
      expect(find.text('THANK YOU'), findsNothing);
      expect(DiscordThanksOverlay.shouldOffer(director), isFalse);
    }

    director.debugHoldSave(_pinned(TutorialSteps.trainPower));
    router.close();
    await _pump(tester, director, router);
    router.open(MenuRoute.gold, gold: GoldPanel.market);
    await tester.pump();
    tester.takeException();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Tap TRAIN and buy a power.'), findsOneWidget);
    expect(find.text('TRAIN'), findsWidgets);
    expect(find.byKey(const ValueKey('tutorial-scrim')), findsNothing);
    expect(find.textContaining('VAULT:'), findsNothing);
    expect(find.text('THANK YOU'), findsNothing);
    _expectOneNext(tester, director);

    router.open(MenuRoute.gold, gold: GoldPanel.tracks);
    await tester.pump();
    expect(find.text('Buy a TRAIN power.'), findsOneWidget);
    expect(find.byKey(const ValueKey('tutorial-scrim')), findsNothing);
    _expectOneNext(tester, director);

    router.close();
    await tester.pump();
    _expectOneNext(tester, director);
    expect(DiscordThanksOverlay.shouldOffer(director), isFalse);

    final done = director.state.copyWith(
      tutorialProgress: TutorialProgress.newGame.copyWith(
        status: TutorialStatus.completed,
        started: true,
        stepId: TutorialSteps.godHand,
        settled: TutorialSteps.chain,
      ),
    );
    final finished = GameDirector.preview(initialState: done);
    expect(DiscordThanksOverlay.shouldOffer(finished), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    director.dispose();
    router.dispose();
    finished.dispose();
  });

  test('two modals in a row, then a line and not a third modal', () {
    var state = GameLogic.createInitialState().copyWith(
      homeLayout: HomeLayout.home,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        started: true,
        fastForwarded: true,
        stepId: TutorialSteps.enterCave,
      ),
    );
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.enterCave);
    state = TutorialMachine.acknowledgeCard(state, TutorialSteps.enterCave).state;
    expect(state.tutorialProgress.lessonBurstCount, 1);
    expect(TutorialPresenter.card(state)?.id, isNot(TutorialSteps.enterCave));
    expect(_hintId(state), TutorialSteps.enterCave);

    state = state.copyWith(
      inDungeon: true,
      tutorialProgress: state.tutorialProgress.copyWith(
        stepId: TutorialSteps.watchFight,
      ),
    );
    expect(TutorialPresenter.card(state)?.id, TutorialSteps.watchFight);
    state = TutorialMachine.acknowledgeCard(state, TutorialSteps.watchFight).state;
    expect(state.tutorialProgress.lessonBurstCount, 2);
    expect(
      TutorialPromptQueue.modalGapOpen(state.tutorialProgress, state),
      isFalse,
    );

    state = state.copyWith(
      tutorialProgress: state.tutorialProgress.copyWith(
        stepId: TutorialSteps.reachBoss,
        cardHiddenOnScene: const {},
        cardDismissedScene: const {},
        cardDismissed: const [],
      ),
    );
    expect(TutorialPresenter.card(state), isNull);
    expect(_hintId(state), TutorialSteps.reachBoss);
  });
}

String? _hintId(GameState state) {
  return TutorialPresenter.card(state)?.id ??
      TutorialPresenter.ringHint(state)?.id ??
      TutorialPresenter.enterNudge(state)?.id ??
      TutorialPresenter.recovery(state)?.stepId;
}

void _expectOneNext(WidgetTester tester, GameDirector director) {
  expect(find.byKey(const ValueKey('tutorial-next-action')), findsOneWidget);
  expect(DiscordThanksOverlay.shouldOffer(director), isFalse);
}

GameState _pinned(String id) {
  final settled = <String>[
    for (final step in TutorialSteps.chain)
      if (step != id) ...[
        if (TutorialSteps.chain.indexOf(step) < TutorialSteps.chain.indexOf(id))
          step,
      ],
  ];
  final cave = id == TutorialSteps.watchFight ||
      id == TutorialSteps.reachBoss ||
      id == TutorialSteps.beatBoss ||
      id == TutorialSteps.godHand;
  final base = GameLogic.createInitialState().copyWith(
    homeLayout: HomeLayout.home,
    homePanelFull: true,
    highestFloorCleared: cave ? 0 : 1,
    tutorialProgress: TutorialProgress.newGame.copyWith(
      started: true,
      fastForwarded: true,
      stepId: id,
      settled: settled,
    ),
  );
  if (!cave) return base;
  return GameLogic.enterDungeon(base).copyWith(
    tutorialProgress: base.tutorialProgress,
  );
}

Future<void> _pump(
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
      home: HomeShell(director: director, router: router, onLeave: () {}),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  expect(tester.takeException(), isNull);
}
