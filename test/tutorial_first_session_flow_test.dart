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
import 'package:idle_party/models/hero.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/ui/shell/discord_thanks_overlay.dart';
import 'package:idle_party/ui/shell/gold_dock.dart';
import 'package:idle_party/ui/shell/home/home_shell.dart';

/// Intended first session. One chain step at a time. The line is not a button.
///
/// | Step | Screen | Points at | Completes when | Off-path | Resume |
/// | enter_cave | town | ENTER DUNGEON | the party enters the cave | MARKET/TRAIN sheet: "Tap TRAIN" is not this step; other sheet: close, then ENTER. The line does not take the tap. | close the sheet. The same step is still live. |
/// | watch_fight | cave | the fight | 3.5s of fight time | town: ENTER. A sheet over the cave is not painted over the doll; the line returns when it closes. | go back to the cave |
/// | reach_boss | cave | the fight | floor 2 | same as watch | same |
/// | beat_boss | cave | the fight | the boss dies | same as watch | same |
/// | train_power | town | TRAIN | a TRAIN buy | MARKET: "Tap TRAIN and buy a power." TRAIN tab: "Buy a TRAIN power." Other sheet: close, then TRAIN. | open TRAIN |
/// | wear_gear | town | HEROES | a non-starter drop is worn | other sheet: close, then HEROES | open HEROES |
/// | god_hand | cave | the fist | one smash | town: ENTER. Sheet over the cave: line returns on close. | enter the cave |
///
/// A modal is optional and caps at two in a row. OK hides the modal; the
/// line stays until the step completes. A lesson tip does not sit on an
/// unrelated open sheet. Discord waits until the guide is done.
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
    if (find.text('OK').evaluate().isNotEmpty) {
      await tester.tap(find.text('OK'));
      await tester.pump();
    }
    expect(find.byKey(const ValueKey('tutorial-scrim')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('town-market')));
    await tester.pump();
    expect(router.route, MenuRoute.gold);
    // The guide's MARKET step lands on the TRAIN tab, not gear listings.
    expect(router.goldPanel, GoldPanel.tracks);
    expect(director.state.tutorialProgress.stepId, TutorialSteps.trainPower);
    expect(find.text('Buy a TRAIN power with gold.'), findsOneWidget);
    expect(
      tester.getRect(find.byKey(const ValueKey('tutorial-next-action'))).overlaps(
        tester.getRect(
          find.descendant(
            of: find.byType(GoldDock),
            matching: find.text('TRAIN'),
          ),
        ),
      ),
      isFalse,
    );
    expect(find.byKey(const ValueKey('tutorial-scrim')), findsNothing);
    expect(find.textContaining('VAULT:'), findsNothing);
    expect(find.text('TIP'), findsNothing);
    expect(find.text('THANK YOU'), findsNothing);
    expect(TutorialPresenter.card(director.state, router: router), isNull);
    _expectOneNext(tester, director);
    await tester.tap(
      find.descendant(
        of: find.byType(GoldDock),
        matching: find.text('TRAIN'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(router.goldPanel, GoldPanel.tracks);
    expect(find.text('Buy a TRAIN power with gold.'), findsOneWidget);
    expect(find.byKey(const ValueKey('tutorial-scrim')), findsNothing);
    _expectOneNext(tester, director);
    await tester.tap(find.text('CLOSE').hitTestable().first);
    await tester.pump();
    expect(router.route, MenuRoute.none);
    expect(director.state.tutorialProgress.stepId, TutorialSteps.trainPower);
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
    state = TutorialMachine.acknowledgeCard(
      state,
      TutorialSteps.enterCave,
    ).state;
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
    state = TutorialMachine.acknowledgeCard(
      state,
      TutorialSteps.watchFight,
    ).state;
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

  test('fresh save completes the chain in order, one hint at a time', () {
    var state = TutorialMachine.sync(
      GameLogic.createInitialState().copyWith(homeLayout: HomeLayout.home),
    ).state;
    final director = GameDirector.preview(initialState: state);
    addTearDown(director.dispose);
    expect(state.tutorialProgress.stepId, TutorialSteps.enterCave);
    _expectSoloHint(state);
    expect(DiscordThanksOverlay.shouldOffer(director), isFalse);

    state = TutorialMachine.sync(GameLogic.enterDungeon(state)).state;
    expect(state.tutorialProgress.stepId, TutorialSteps.watchFight);
    _expectSoloHint(state);

    state = TutorialMachine.sync(
      state.copyWith(
        tutorialProgress: state.tutorialProgress.copyWith(
          watchFightMs: TutorialMachine.watchFightMs,
        ),
      ),
    ).state;
    expect(state.tutorialProgress.stepId, TutorialSteps.reachBoss);
    _expectSoloHint(state);

    state = TutorialMachine.sync(
      state.copyWith(highestFloorCleared: GameLogic.firstBossFloor),
    ).state;
    expect(state.tutorialProgress.stepId, TutorialSteps.beatBoss);
    _expectSoloHint(state);

    state = TutorialMachine.sync(state.copyWith(bossVictories: 1)).state;
    expect(state.tutorialProgress.stepId, TutorialSteps.trainPower);
    _expectSoloHint(state);

    final market = MenuRouter()..open(MenuRoute.gold, gold: GoldPanel.market);
    addTearDown(market.dispose);
    expect(TutorialPresenter.card(state, router: market), isNull);
    expect(
      TutorialPresenter.recovery(state, router: market)?.text,
      'TRAIN spends gold on power. Tap TRAIN and buy one.',
    );
    expect(_hintId(state, market), TutorialSteps.trainPower);
    market.open(MenuRoute.gold, gold: GoldPanel.tracks);
    expect(
      TutorialPresenter.recovery(state, router: market)?.text,
      'Buy a TRAIN power with gold.',
    );
    final gear = MenuRouter()..open(MenuRoute.gear, gear: GearPanel.gear);
    addTearDown(gear.dispose);
    expect(TutorialPresenter.card(state, router: gear), isNull);
    expect(
      TutorialPresenter.recovery(state, router: gear)?.text,
      contains('TRAIN'),
    );

    state = TutorialMachine.sync(state.copyWith(attackBonus: 1)).state;
    expect(state.tutorialProgress.stepId, TutorialSteps.wearGear);
    _expectSoloHint(state);

    state = TutorialMachine.sync(_wearDrop(state)).state;
    expect(state.tutorialProgress.stepId, TutorialSteps.godHand);
    _expectSoloHint(state);
    director.debugHoldSave(state);
    expect(DiscordThanksOverlay.shouldOffer(director), isFalse);

    state = TutorialMachine.sync(
      state.copyWith(metaDepth: state.metaDepth.copyWith(godHandSmashCount: 1)),
    ).state;
    expect(state.tutorialProgress.status, TutorialStatus.completed);
    expect(TutorialPresenter.card(state), isNull);
    expect(TutorialPresenter.recovery(state), isNull);
  });
}

void _expectSoloHint(GameState state, {MenuRouter? router}) {
  final hints = <String?>[
    TutorialPresenter.card(state, router: router)?.id,
    TutorialPresenter.ringHint(state, router: router)?.id,
    TutorialPresenter.enterNudge(state, router: router)?.id,
    TutorialPresenter.recovery(state, router: router)?.stepId,
  ].whereType<String>().toList();
  expect(hints, hasLength(1), reason: state.tutorialProgress.stepId);
  expect(state.tutorialProgress.lessonBurstCount, lessThanOrEqualTo(2));
}

GameState _wearDrop(GameState state) {
  final hero = state.heroRoster.first;
  final weapon = hero.equipped[EquipmentSlot.weapon]!;
  final worn = Map<EquipmentSlot, EquipmentItem>.from(hero.equipped);
  worn[EquipmentSlot.weapon] = weapon.copyWith(id: 'drop_worn');
  final roster = <PartyHero>[...state.heroRoster];
  roster[0] = hero.copyWith(equipped: worn);
  return state.copyWith(heroRoster: roster);
}

String? _hintId(GameState state, [MenuRouter? router]) {
  return TutorialPresenter.card(state, router: router)?.id ??
      TutorialPresenter.ringHint(state, router: router)?.id ??
      TutorialPresenter.enterNudge(state, router: router)?.id ??
      TutorialPresenter.recovery(state, router: router)?.stepId;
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
  final cave =
      id == TutorialSteps.watchFight ||
      id == TutorialSteps.reachBoss ||
      id == TutorialSteps.beatBoss ||
      id == TutorialSteps.godHand;
  final base = GameLogic.createInitialState().copyWith(
    homeLayout: HomeLayout.home,
    homePanelFull: true,
    highestFloorCleared: cave ? 0 : 1,
    bossVictories:
        id == TutorialSteps.trainPower || id == TutorialSteps.wearGear
        ? 1
        : 0,
    tutorialProgress: TutorialProgress.newGame.copyWith(
      started: true,
      fastForwarded: true,
      stepId: id,
      settled: settled,
    ),
  );
  if (!cave) return base;
  return GameLogic.enterDungeon(
    base,
  ).copyWith(tutorialProgress: base.tutorialProgress);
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
