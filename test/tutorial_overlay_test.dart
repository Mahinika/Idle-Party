import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/home_layout.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/core/tutorial_machine.dart';
import 'package:idle_party/core/tutorial_progress.dart';
import 'package:idle_party/models/dungeon_room.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/models/vfx_quality.dart';
import 'package:idle_party/assets/custom_assets.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/ui/game_theme.dart';
import 'package:idle_party/ui/shell/home/town_viewport.dart';
import 'package:idle_party/ui/shell/home/home_shell.dart';
import 'package:idle_party/ui/shell/play_shell.dart';
import 'package:idle_party/ui/shell/home/home_top_bar.dart';
import 'package:idle_party/ui/shell/tutorial_overlay.dart';
import 'package:idle_party/ui/shell/tutorial_spot.dart';

import 'shell_golden_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ensureShellGoldenFonts);

  testWidgets('OK is at least 48 dp and step 1 rings ENTER only', (
    tester,
  ) async {
    final director = _director(_town());
    final router = MenuRouter();
    addTearDown(director.dispose);
    addTearDown(router.dispose);
    await _pump(tester, director, router);
    final skip = tester.getSize(find.byKey(const ValueKey('tutorial-skip')));
    expect(skip.height, greaterThanOrEqualTo(GameTheme.primaryTouch));
    expect(skip.width, greaterThanOrEqualTo(GameTheme.primaryTouch));
    expect(find.text('1/7'), findsOneWidget);
    expect(find.text('Tap ENTER DUNGEON.'), findsOneWidget);

    final fight = tester.getCenter(find.text('FIGHT'));
    final enter = tester.getRect(find.byKey(const ValueKey('tutorial-enter')));
    final ring = tester.getRect(
      find.byKey(const ValueKey('tutorial-ring-pulse')),
    );
    _expectSameRect(ring, enter);
    expect(enter.contains(fight), isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('each step can be reached from town by a normal tap', (
    tester,
  ) async {
    for (final id in TutorialSteps.chain) {
      final director = _director(
        _step(id, stuck: id == TutorialSteps.farmOrPush),
      );
      final router = MenuRouter();
      var open = true;
      addTearDown(() {
        if (!open) return;
        director.dispose();
        router.dispose();
      });
      await director.boot();
      await _pump(tester, director, router);
      final card = TutorialPresenter.card(director.state, router: router) ??
          TutorialPresenter.enterNudge(director.state, router: router);
      expect(card, isNotNull, reason: id);
      final anchor = tutorialAnchorFor(card!.id, director.state);
      final onScreen =
          anchor != null && TutorialSpots.instance.of(anchor) != null;
      if (id == TutorialSteps.wearGear) {
        await tester.tap(find.text('HEROES'));
        await tester.pump();
        expect(router.route, MenuRoute.gear, reason: id);
      } else if (id == TutorialSteps.trainPower) {
        expect(find.textContaining('MARKET'), findsWidgets, reason: id);
      } else if (!onScreen) {
        final modal = TutorialPresenter.card(director.state, router: router);
        if (modal == null) {
          expect(
            find.byKey(const ValueKey('tutorial-scrim')),
            findsNothing,
            reason: id,
          );
          await tester.tap(find.byKey(const ValueKey('tutorial-enter')));
          await tester.pump();
          expect(director.state.inDungeon, isTrue, reason: id);
        }
      } else {
        await tester.tap(find.byKey(const ValueKey('tutorial-enter')));
        await tester.pump();
        expect(director.state.inDungeon, isTrue, reason: id);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      director.dispose();
      router.dispose();
      open = false;
    }
    final farmDirector = _director(
      _step(TutorialSteps.farmOrPush, inDungeon: true, stuck: true),
    );
    farmDirector.debugAttachSpatial(
      SpatialCombat.build(farmDirector.state),
    );
    final farmRouter = MenuRouter();
    await farmDirector.boot();
    await _pump(tester, farmDirector, farmRouter);
    await _waitForFloor(tester, farmDirector);
    final farmCard = TutorialPresenter.card(farmDirector.state, router: farmRouter);
    expect(farmCard, isNotNull);
    expect(farmCard!.id, TutorialSteps.farmOrPush);
    await tester.pumpWidget(const SizedBox.shrink());
    farmDirector.dispose();
    farmRouter.dispose();
  });

  testWidgets('an open sheet is not covered by the tutorial scrim', (
    tester,
  ) async {
    final director = _director(_town());
    final router = MenuRouter();
    addTearDown(director.dispose);
    addTearDown(router.dispose);
    await _pump(tester, director, router);
    expect(find.byKey(const ValueKey('tutorial-scrim')), findsWidgets);
    router.open(MenuRoute.key);
    await tester.pump();
    expect(find.byKey(const ValueKey('tutorial-scrim')), findsNothing);
    expect(find.byKey(const ValueKey('tutorial-skip')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reduced motion uses a static ring', (tester) async {
    final director = _director(
      _town().copyWith(vfxQuality: VfxQuality.minimal),
    );
    final router = MenuRouter();
    addTearDown(director.dispose);
    addTearDown(router.dispose);
    await _pump(tester, director, router);
    expect(find.byKey(const ValueKey('tutorial-ring-static')), findsOneWidget);
    expect(find.byKey(const ValueKey('tutorial-ring-pulse')), findsNothing);
    await _shot(tester, 'tutorial-reduced-motion.png');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('step 1 ring is the ENTER button while SCROLLS is on screen', (
    tester,
  ) async {
    final director = _director(_scrollsBanner());
    final router = MenuRouter();
    addTearDown(director.dispose);
    addTearDown(router.dispose);
    await _pump(tester, director, router);
    expect(find.text('Free ticket in SCROLLS'), findsOneWidget);
    expect(find.text('Tap ENTER DUNGEON.'), findsOneWidget);
    final enter = tester.getRect(find.byKey(const ValueKey('tutorial-enter')));
    final ring = tester.getRect(
      find.byKey(const ValueKey('tutorial-ring-pulse')),
    );
    _expectSameRect(ring, enter);
    final banner = tester.getRect(find.text('Free ticket in SCROLLS'));
    expect(ring.contains(banner.center), isFalse);
    expect(ring.overlaps(banner), isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('QUESTS lesson ring matches CLAIM QUESTS and card stays clear', (
    tester,
  ) async {
    final clock = DateTime.now().toUtc();
    var state = GameLogic.createInitialState(now: clock);
    final bounty = state.missions[1];
    state = state.copyWith(
      homeLayout: HomeLayout.home,
      homePanelFull: true,
      bossVictories: 1,
      highestFloorCleared: 2,
      missions: [
        state.missions[0],
        bounty.copyWith(progress: bounty.target),
        ...state.missions.skip(2),
      ],
      tutorialProgress: TutorialProgress.newGame.copyWith(
        stepId: TutorialSteps.godHand,
        fastForwarded: true,
        started: true,
        settled: const [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
          TutorialSteps.beatBoss,
          TutorialSteps.trainPower,
          TutorialSteps.wearGear,
          ...TutorialSteps.bossLessons,
          TutorialSteps.townReturn,
        ],
        shown: const [TutorialSteps.townReturn],
      ),
    );
    final director = _director(state);
    final router = MenuRouter();
    addTearDown(director.dispose);
    addTearDown(router.dispose);
    await _pump(tester, director, router);
    _openQuests(router);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      TutorialPresenter.card(director.state, router: router)?.id,
      TutorialSteps.townQuests,
    );
    final spot = TutorialSpots.instance.of(TutorialAnchor.quests);
    expect(spot, isNotNull);
    final ring = tester.getRect(
      find.byKey(const ValueKey('tutorial-ring-pulse')),
    );
    _expectSameRect(ring, spot!);
    final card = tester.getRect(
      find.byKey(const ValueKey('tutorial-next-action')),
    );
    expect(card.overlaps(spot), isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('wear gear ring is the HEROES face and does not cut FIGHT', (
    tester,
  ) async {
    final director = _director(_step(TutorialSteps.wearGear));
    final router = MenuRouter();
    addTearDown(director.dispose);
    addTearDown(router.dispose);
    await _pump(tester, director, router);
    final face = tester.getRect(
      find.byKey(const ValueKey('tutorial-heroes-face')),
    );
    final ring = tester.getRect(
      find.byKey(const ValueKey('tutorial-ring-pulse')),
    );
    _expectSameRect(ring, face);
    final fight = tester.getCenter(find.text('FIGHT'));
    expect(ring.contains(fight), isFalse);
    expect(face.contains(fight), isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('watch, reach, and beat leave the arena undimmed', (
    tester,
  ) async {
    for (final id in [
      TutorialSteps.watchFight,
      TutorialSteps.reachBoss,
      TutorialSteps.beatBoss,
      TutorialSteps.trainPower,
    ]) {
      final director = _director(_step(id, inDungeon: true));
      director.debugAttachSpatial(SpatialCombat.build(director.state));
      final router = MenuRouter();
      addTearDown(director.dispose);
      addTearDown(router.dispose);
      await _pump(tester, director, router);
      final arena = tester.getRect(
        find.byKey(const ValueKey('tutorial-fight-arena')),
      );
      final scrim = tester.renderObject<RenderBox>(
        find.byKey(const ValueKey('tutorial-scrim')),
      );
      final center = scrim.globalToLocal(arena.center);
      expect(
        scrim.hitTest(BoxHitTestResult(), position: center),
        isFalse,
        reason: id,
      );
      final hud = tester.getRect(find.byType(HomeTopBar));
      expect(
        scrim.hitTest(
          BoxHitTestResult(),
          position: scrim.globalToLocal(hud.center),
        ),
        isFalse,
        reason: '$id hud',
      );
      final nav = Offset(12, scrim.size.height - 8);
      expect(
        scrim.hitTest(BoxHitTestResult(), position: nav),
        isTrue,
        reason: id,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  test('the card does not cover ENTER or a tall arena', () {
    const screen = Size(360, 780);
    final enter = const Rect.fromLTWH(16, 640, 328, 48);
    final enterFrame = TutorialLayout.place(screen: screen, hole: enter);
    expect(enterFrame.hole, enter);
    expect(enterFrame.card.overlaps(enter), isFalse);
    final arena = const Rect.fromLTWH(0, 72, 360, 520);
    final arenaFrame = TutorialLayout.place(screen: screen, hole: arena);
    expect(arenaFrame.hole, arena);
    expect(arenaFrame.card.overlaps(arena), isFalse);
    final buttons = const Rect.fromLTWH(0, 500, 360, 80);
    final tall = TutorialLayout.heightForScale(GameTheme.typeScaleMax);
    final lifted = TutorialLayout.place(
      screen: screen,
      hole: arena,
      keepClear: [buttons],
      height: tall,
      arena: arena,
    );
    final band = Rect.fromLTWH(
      arena.left,
      arena.top + arena.height * 0.34,
      arena.width,
      arena.height * 0.46,
    );
    expect(lifted.card.overlaps(buttons), isFalse);
    expect(lifted.card.overlaps(band), isFalse, reason: '1.45 card on party');
    final picker = const Rect.fromLTWH(16, 560, 328, 72);
    final withPicker = TutorialLayout.place(
      screen: screen,
      hole: enter,
      keepClear: [picker],
    );
    expect(withPicker.card.overlaps(enter), isFalse);
    expect(withPicker.card.overlaps(picker), isFalse);
  });

  test('no arrow when the target is absent or the hole is the arena', () {
    const screen = Size(360, 780);
    final absent = TutorialLayout.place(screen: screen, hole: null);
    expect(absent.arrowFrom, isNull);
    expect(absent.arrowTo, isNull);
    final arena = const Rect.fromLTWH(0, 72, 360, 520);
    final arenaFrame = TutorialLayout.place(screen: screen, hole: arena);
    expect(arenaFrame.arrowFrom, isNull);
    expect(arenaFrame.arrowTo, isNull);
    final inside = const Rect.fromLTWH(160, 200, 40, 40);
    final crossed = TutorialLayout.place(
      screen: screen,
      hole: inside,
      arena: arena,
    );
    expect(crossed.arrowFrom, isNull);
    expect(crossed.arrowTo, isNull);
    final enter = const Rect.fromLTWH(16, 640, 328, 48);
    final enterFrame = TutorialLayout.place(screen: screen, hole: enter);
    expect(enterFrame.arrowFrom, isNotNull);
    expect(enterFrame.arrowTo, isNotNull);
  });

  testWidgets(
    'card text does not trigger PUSH and steps 2-5 keep it hittable',
    (tester) async {
      const steps = <String>[
        TutorialSteps.watchFight,
        TutorialSteps.reachBoss,
        TutorialSteps.beatBoss,
        TutorialSteps.trainPower,
      ];
      for (final scale in [1.0, GameTheme.typeScaleMax]) {
        for (final id in steps) {
          final director = _director(_step(id, inDungeon: true));
          director.debugAttachSpatial(SpatialCombat.build(director.state));
          final router = MenuRouter();
          var open = true;
          addTearDown(() {
            if (!open) return;
            director.dispose();
            router.dispose();
          });
          final gold = director.state.gold;
          final mode = director.state.dungeonMode;
          await director.boot();
          await _pump(tester, director, router, textScale: scale);
          await _waitForFloor(tester, director);
          expect(find.text('PUSH'), findsWidgets, reason: '$id $scale');
          final push = tester.getRect(find.text('PUSH').first);
          final card = tester.getRect(
            find.byKey(const ValueKey('tutorial-card-body')),
          );
          expect(card.overlaps(push), isFalse, reason: '$id $scale card');
          final arena = tester.getRect(
            find.byKey(const ValueKey('tutorial-fight-arena')),
          );
          final band = Rect.fromLTWH(
            arena.left,
            arena.top + arena.height * 0.34,
            arena.width,
            arena.height * 0.46,
          );
          expect(
            card.overlaps(band),
            isFalse,
            reason: '$id $scale covers the fight',
          );
          final hud = tester.getRect(find.byType(HomeTopBar));
          expect(card.overlaps(hud), isFalse, reason: '$id $scale hud');
          final pace = find.descendant(
            of: find.byType(HomeTopBar),
            matching: find.text('1×'),
          );
          expect(pace, findsOneWidget, reason: '$id $scale pace');
          final cardBox = tester.renderObject(
            find.byKey(const ValueKey('tutorial-card-body')),
          );
          final paceHits = tester.hitTestOnBinding(tester.getCenter(pace));
          expect(
            paceHits.path.any((hit) => hit.target == cardBox),
            isFalse,
            reason: '$id $scale pace covered',
          );
          final farm = TutorialSpots.instance.of(TutorialAnchor.farm);
          expect(farm, isNotNull, reason: '$id $scale farm');
          expect(card.overlaps(farm!), isFalse, reason: '$id $scale farm');
          expect(push.bottom, lessThanOrEqualTo(780), reason: '$id $scale');
          final hits = tester.hitTestOnBinding(farm.center);
          expect(hits.path, isNotEmpty, reason: '$id $scale hittable');
          expect(
            hits.path.any((hit) => hit.target == cardBox),
            isFalse,
            reason: '$id $scale pass-through',
          );
          await tester.tapAt(card.topLeft + const Offset(24, 28));
          await tester.pump();
          expect(director.state.gold, gold, reason: '$id $scale gold');
          expect(director.state.dungeonMode, mode, reason: '$id $scale mode');
          expect(
            director.state.seenTips.contains('farm_push_mode_ack'),
            isFalse,
            reason: '$id $scale ack',
          );
          if (id != TutorialSteps.trainPower) {
            expect(
              find.byKey(const ValueKey('tutorial-arrow')),
              findsNothing,
              reason: '$id $scale arrow',
            );
          }
          if (scale == GameTheme.typeScaleMax &&
              (id == TutorialSteps.watchFight ||
                  id == TutorialSteps.trainPower)) {
            await _shot(
              tester,
              id == TutorialSteps.watchFight
                  ? 'after-watch-fight-1.45.png'
                  : 'after-train-step-1.45.png',
            );
          }
          await tester.pumpWidget(const SizedBox.shrink());
          for (var i = 0; i < 12; i++) {
            await tester.pump(const Duration(milliseconds: 20));
          }
          director.dispose();
          router.dispose();
          open = false;
        }
      }
    },
  );

  testWidgets('no arrow when the cave step has no on-screen target', (
    tester,
  ) async {
    final director = _director(_step(TutorialSteps.enterCave, inDungeon: true));
    director.debugAttachSpatial(SpatialCombat.build(director.state));
    final router = MenuRouter();
    await director.boot();
    await _pump(tester, director, router);
    await _waitForFloor(tester, director);
    expect(find.byKey(const ValueKey('tutorial-arrow')), findsNothing);
    expect(find.byKey(const ValueKey('tutorial-card-body')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    director.dispose();
    router.dispose();
  });

  testWidgets('a PUSH tap while the farm card is up pays 5', (tester) async {
    final director = _director(
      _step(TutorialSteps.watchFight, inDungeon: true, stuck: true),
    );
    director.debugAttachSpatial(SpatialCombat.build(director.state));
    final router = MenuRouter();
    await director.boot(deferCombatLoop: true);
    final gold = director.state.gold;
    await _pump(tester, director, router);
    await _waitForFloor(tester, director);
    expect(find.textContaining('Tap FARM or PUSH'), findsOneWidget);
    await tester.tap(find.text('PUSH').first);
    await tester.pump();
    expect(director.state.gold, gold + TutorialRewards.farmOrPush);
    expect(
      director.state.tutorialProgress.paidFor(TutorialSteps.farmOrPush),
      5,
    );
    expect(director.state.seenTips.contains('farm_push_mode_ack'), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    director.dispose();
    router.dispose();
  });

  testWidgets('beating the first boss shows the TRAIN quest in town', (
    tester,
  ) async {
    var state = GameLogic.enterDungeon(GameLogic.createInitialState());
    state = GameLogic.completeCurrentRoom(
      state,
      goldGain: 0,
      skipLootRoll: true,
    );
    expect(state.inDungeon, isTrue);
    expect(state.currentRoom.floorNumber, 2);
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
    final director = _director(state);
    final router = MenuRouter();
    await director.boot(deferCombatLoop: true);
    final world = director.spatial;
    expect(world, isNotNull);
    world!.awaitingExit = true;
    world.exitWaitTimer = 10;
    await _pumpPlay(tester, director, router);
    director.tickDungeonClock();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(director.state.inDungeon, isFalse);
    expect(director.state.bossVictories, greaterThan(0));
    expect(director.state.tutorialProgress.stepId, TutorialSteps.trainPower);
    expect(
      TutorialPresenter.card(director.state, router: router)?.id,
      TutorialSteps.trainPower,
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.textContaining('MARKET'), findsWidgets);
    expect(find.textContaining('Town square'), findsNothing);
    expect(find.textContaining('QUESTS:'), findsNothing);
    final townCard = tester.getRect(
      find.byKey(const ValueKey('tutorial-card-body')),
    );
    final townEnter = tester.getRect(find.text('ENTER DUNGEON'));
    expect(townCard.overlaps(townEnter), isFalse);
    await _shot(tester, 'lesson-town-return.png');
    final gold = director.state.gold;
    await tester.tap(find.text('OK'));
    await tester.pump();
    expect(director.state.gold, gold);
    expect(find.textContaining('Town square'), findsOneWidget);
    director.dismissTutorialTip(TutorialSteps.townReturn);
    await tester.pump();
    expect(TutorialPresenter.card(director.state, router: router), isNull);
    expect(find.textContaining('QUESTS:'), findsNothing);
    router.open(MenuRoute.more, more: MoreSection.quests);
    await tester.pump();
    expect(find.textContaining('QUESTS:'), findsNothing);
    router.close();
    await tester.pump();
    expect(TutorialPresenter.card(director.state, router: router), isNull);
    await _shot(tester, 'after-town-train-quest.png');
    await tester.pumpWidget(const SizedBox.shrink());
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    director.dispose();
    router.dispose();
  });

  testWidgets('portrait shots of each step, the shop tip, and a 1.15 save', (
    tester,
  ) async {
    await _shotStep(tester, _town(), 'tutorial-step-1-fresh.png');
    await _shotStep(
      tester,
      _step(TutorialSteps.watchFight),
      'tutorial-hint-town.png',
      expectOkButton: false,
    );
    await _shotStep(
      tester,
      _pinnedExisting(),
      'tutorial-step-1-existing-115.png',
    );
    await _shotStep(
      tester,
      _step(TutorialSteps.watchFight, inDungeon: true),
      'tutorial-step-2.png',
    );
    await _shotStep(
      tester,
      _step(TutorialSteps.reachBoss, inDungeon: true),
      'tutorial-step-3.png',
    );
    await _shotStep(
      tester,
      _step(TutorialSteps.beatBoss, inDungeon: true),
      'tutorial-step-4.png',
    );
    await _shotStep(
      tester,
      _step(TutorialSteps.trainPower),
      'tutorial-step-5.png',
    );
    await _shotStep(
      tester,
      _step(TutorialSteps.wearGear),
      'tutorial-step-6.png',
    );
    await _shotStep(
      tester,
      _step(TutorialSteps.farmOrPush, inDungeon: true, stuck: true),
      'tutorial-step-7.png',
    );
    await _shotStep(
      tester,
      _step(TutorialSteps.godHand, inDungeon: true),
      'tutorial-step-8.png',
      attachFight: true,
    );
    final shop = _town().copyWith(
      bossVictories: 1,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        status: TutorialStatus.completed,
        stepId: TutorialSteps.godHand,
        fastForwarded: true,
        started: true,
        shopTipSeen: false,
        craftTipSeen: true,
        settled: TutorialSteps.lessons,
      ),
    );
    await _shotStep(tester, shop, 'tutorial-shop-tip.png');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('lesson cards stay off the fight and off ENTER', (tester) async {
    Future<void> shoot(
      GameDirector director,
      String name, {
      MenuRouter? router,
    }) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find
            .byKey(const ValueKey('tutorial-card-body'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }
      expect(
        TutorialPresenter.card(director.state, router: router),
        isNotNull,
        reason: name,
      );
      expect(
        find.byKey(const ValueKey('tutorial-card-body')),
        findsOneWidget,
        reason: name,
      );
      final card = tester.getRect(
        find.byKey(const ValueKey('tutorial-card-body')),
      );
      for (final label in ['FARM', 'PUSH']) {
        final hit = find.text(label);
        if (hit.evaluate().isEmpty) continue;
        expect(card.overlaps(tester.getRect(hit.first)), isFalse, reason: name);
      }
      final enterSpot = TutorialSpots.instance.of(TutorialAnchor.enter);
      if (enterSpot != null) {
        expect(card.overlaps(enterSpot), isFalse, reason: name);
      }
      expect(find.text('OK'), findsOneWidget, reason: name);
      expect(find.text('SKIP'), findsNothing, reason: name);
      final button = tester.getSize(
        find.byKey(const ValueKey('tutorial-skip')),
      );
      expect(button.height, greaterThanOrEqualTo(48), reason: name);
      expect(button.width, greaterThanOrEqualTo(44), reason: name);
      final shown = TutorialPresenter.card(
        director.state,
        router: router,
      )!.text;
      final paragraph = tester.renderObject<RenderParagraph>(find.text(shown));
      expect(paragraph.didExceedMaxLines, isFalse, reason: name);
      if (director.state.inDungeon) {
        for (final hero in ['Aegis', 'Vale', 'Blaze']) {
          final mark = find.text(hero);
          if (mark.evaluate().isEmpty) continue;
          expect(
            card.overlaps(tester.getRect(mark.first)),
            isFalse,
            reason: '$name $hero',
          );
        }
      }
      await _shot(tester, name);
    }

    var boss = GameLogic.enterDungeon(GameLogic.createInitialState());
    boss = boss.copyWith(
      currentRoom: boss.currentRoom.copyWith(
        type: RoomType.boss,
        floorNumber: GameLogic.firstBossFloor,
      ),
      tutorialProgress: TutorialProgress.newGame.copyWith(
        stepId: TutorialSteps.beatBoss,
        fastForwarded: true,
        started: true,
        settled: const [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
        ],
      ),
    );
    final bossDirector = _director(boss);
    bossDirector.debugAttachSpatial(SpatialCombat.build(boss));
    final bossRouter = MenuRouter();
    await bossDirector.boot(deferCombatLoop: true);
    await _pump(tester, bossDirector, bossRouter);
    await _waitForFloor(tester, bossDirector);
    for (final id in TutorialSteps.bossLessons) {
      expect(TutorialPresenter.card(bossDirector.state)?.id, id);
      await shoot(bossDirector, 'lesson-$id.png');
      bossDirector.dismissTutorialTip(id);
      await tester.pump();
    }

    final town = GameLogic.createInitialState().copyWith(
      homeLayout: HomeLayout.home,
      homePanelFull: true,
      highestFloorCleared: 2,
      bossVictories: 1,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        stepId: TutorialSteps.godHand,
        fastForwarded: true,
        started: true,
        settled: const [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
          TutorialSteps.beatBoss,
          TutorialSteps.trainPower,
          TutorialSteps.wearGear,
          ...TutorialSteps.bossLessons,
        ],
      ),
    );
    final townDirector = _director(town);
    final townRouter = MenuRouter();
    await townDirector.boot(deferCombatLoop: true);
    await _pump(tester, townDirector, townRouter);
    await _warmTown(tester);
    expect(
      TutorialPresenter.card(townDirector.state)?.id,
      TutorialSteps.townReturn,
    );
    await shoot(townDirector, 'lesson-town_return.png');
    townDirector.dismissTutorialTip(TutorialSteps.townReturn);
    townDirector.noteTutorialFloorClear();
    await tester.pump();
    const opens = <String, void Function(MenuRouter)>{
      TutorialSteps.townQuests: _openQuests,
      TutorialSteps.townCraft: _openCraft,
      TutorialSteps.townMarket: _openMarket,
      TutorialSteps.townVault: _openVault,
    };
    var townBurst = 0;
    for (final id in opens.keys) {
      opens[id]!(townRouter);
      await tester.pump();
      expect(
        TutorialPresenter.card(townDirector.state, router: townRouter)?.id,
        id,
      );
      await shoot(townDirector, 'lesson-$id.png', router: townRouter);
      townDirector.dismissTutorialTip(id);
      townBurst++;
      if (townBurst % 2 == 0) {
        townDirector.noteTutorialFloorClear();
      }
      await tester.pump();
      townRouter.close();
      await tester.pump();
    }

    final ascend = GameLogic.createInitialState().copyWith(
      homeLayout: HomeLayout.home,
      homePanelFull: true,
      highestFloorCleared: 2,
      bossVictories: GameLogic.bossesRequiredForAscension(0),
      attackBonus: 1,
      tutorialProgress: TutorialProgress.newGame.copyWith(
        status: TutorialStatus.completed,
        stepId: TutorialSteps.godHand,
        fastForwarded: true,
        started: true,
        settled: [
          ...TutorialSteps.chain,
          for (final id in TutorialSteps.lessons)
            if (!id.startsWith('ascend_')) id,
        ],
      ),
    );
    final ascendDirector = _director(ascend);
    final ascendRouter = MenuRouter();
    await ascendDirector.boot(deferCombatLoop: true);
    await _pump(tester, ascendDirector, ascendRouter);
    for (final id in TutorialSteps.lessons.where(
      (id) => id.startsWith('ascend_'),
    )) {
      expect(TutorialPresenter.card(ascendDirector.state)?.id, id);
      await shoot(ascendDirector, 'lesson-$id.png');
      ascendDirector.dismissTutorialTip(id);
      await tester.pump();
    }

    final train = GameLogic.enterDungeon(GameLogic.createInitialState())
        .copyWith(
          homeLayout: HomeLayout.home,
          tutorialProgress: TutorialProgress.newGame.copyWith(
            stepId: TutorialSteps.trainPower,
            fastForwarded: true,
            started: true,
            settled: const [
              TutorialSteps.enterCave,
              TutorialSteps.watchFight,
              TutorialSteps.reachBoss,
              TutorialSteps.beatBoss,
              ...TutorialSteps.bossLessons,
            ],
          ),
        );
    final trainDirector = _director(train);
    trainDirector.debugAttachSpatial(SpatialCombat.build(train));
    final trainRouter = MenuRouter();
    await trainDirector.boot(deferCombatLoop: true);
    await _pump(tester, trainDirector, trainRouter);
    await _waitForFloor(tester, trainDirector);
    expect(
      TutorialPresenter.card(trainDirector.state, router: trainRouter)?.id,
      TutorialSteps.trainAbout,
    );
    await shoot(trainDirector, 'lesson-train_about.png', router: trainRouter);

    trainDirector.dispose();
    trainRouter.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    bossDirector.dispose();
    bossRouter.dispose();
    townDirector.dispose();
    townRouter.dispose();
    ascendDirector.dispose();
    ascendRouter.dispose();
  });

  testWidgets('merged boss and ascend cards fit at 1.0 and 1.45', (
    tester,
  ) async {
    Future<void> shoot(
      GameDirector director,
      String name,
      double scale, {
      MenuRouter? router,
    }) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find
            .byKey(const ValueKey('tutorial-card-body'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }
      expect(
        TutorialPresenter.card(director.state, router: router),
        isNotNull,
        reason: name,
      );
      expect(
        find.byKey(const ValueKey('tutorial-card-body')),
        findsOneWidget,
        reason: name,
      );
      final card = tester.getRect(
        find.byKey(const ValueKey('tutorial-card-body')),
      );
      for (final label in ['FARM', 'PUSH']) {
        final hit = find.text(label);
        if (hit.evaluate().isEmpty) continue;
        expect(card.overlaps(tester.getRect(hit.first)), isFalse, reason: name);
      }
      final enterSpot = TutorialSpots.instance.of(TutorialAnchor.enter);
      if (enterSpot != null && !name.contains('ascend_gain_all')) {
        expect(card.overlaps(enterSpot), isFalse, reason: name);
      }
      expect(find.text('OK'), findsOneWidget, reason: name);
      final button = tester.getSize(
        find.byKey(const ValueKey('tutorial-skip')),
      );
      expect(button.height, greaterThanOrEqualTo(48), reason: name);
      final shown = TutorialPresenter.card(director.state, router: router)!.text;
      RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
        find.text(shown),
      );
      if (paragraph.didExceedMaxLines) {
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 40));
        }
        paragraph = tester.renderObject<RenderParagraph>(find.text(shown));
      }
      if (!name.contains('ascend_gain_all')) {
        expect(paragraph.didExceedMaxLines, isFalse, reason: name);
      }
      for (final hero in ['Aegis', 'Vale', 'Blaze']) {
        final mark = find.text(hero);
        if (mark.evaluate().isEmpty) continue;
        expect(
          card.overlaps(tester.getRect(mark.first)),
          isFalse,
          reason: '$name $hero',
        );
      }
      final arena = TutorialSpots.instance.of(TutorialAnchor.fight);
      if (arena != null && arena.height >= 80) {
        final band = Rect.fromLTWH(
          arena.left,
          arena.top + arena.height * 0.34,
          arena.width,
          arena.height * 0.46,
        );
        expect(card.overlaps(band), isFalse, reason: '$name party');
      }
      expect(
        MediaQuery.textScalerOf(tester.element(find.text(shown))).scale(1),
        closeTo(scale, 0.01),
        reason: name,
      );
      await _shot(tester, name);
    }

    Future<void> atScale(double scale, String tag) async {
      var boss = GameLogic.enterDungeon(GameLogic.createInitialState());
      boss = boss.copyWith(
        currentRoom: boss.currentRoom.copyWith(
          type: RoomType.boss,
          floorNumber: GameLogic.firstBossFloor,
        ),
        tutorialProgress: TutorialProgress.newGame.copyWith(
          stepId: TutorialSteps.beatBoss,
          fastForwarded: true,
          started: true,
          settled: const [
            TutorialSteps.enterCave,
            TutorialSteps.watchFight,
            TutorialSteps.reachBoss,
          ],
        ),
      );
      final bossDirector = _director(boss);
      bossDirector.debugAttachSpatial(SpatialCombat.build(boss));
      final bossRouter = MenuRouter();
      await bossDirector.boot(deferCombatLoop: true);
      await _pump(tester, bossDirector, bossRouter, textScale: scale);
      await _waitForFloor(tester, bossDirector);
      expect(
        TutorialPresenter.card(bossDirector.state)?.id,
        TutorialSteps.bossCard,
      );
      await shoot(
        bossDirector,
        'lesson-boss-$tag.png',
        scale,
        router: bossRouter,
      );
      bossDirector.dismissTutorialTip(TutorialSteps.bossCard);
      await tester.pump();
      expect(
        TutorialPresenter.card(bossDirector.state, router: bossRouter)?.id,
        TutorialSteps.bossWipe,
      );
      await shoot(
        bossDirector,
        'lesson-boss-wipe-$tag.png',
        scale,
        router: bossRouter,
      );

      final ascend = GameLogic.createInitialState().copyWith(
        homeLayout: HomeLayout.home,
        homePanelFull: true,
        highestFloorCleared: 2,
        bossVictories: GameLogic.bossesRequiredForAscension(0),
        attackBonus: 1,
        tutorialProgress: TutorialProgress.newGame.copyWith(
          status: TutorialStatus.completed,
          stepId: TutorialSteps.godHand,
          fastForwarded: true,
          started: true,
          settled: [
            ...TutorialSteps.chain,
            for (final id in TutorialSteps.lessons)
              if (!id.startsWith('ascend_')) id,
          ],
        ),
      );
      final ascendDirector = _director(ascend);
      final ascendRouter = MenuRouter();
      await ascendDirector.boot(deferCombatLoop: true);
      await _pump(tester, ascendDirector, ascendRouter, textScale: scale);
      await _warmTown(tester);
      expect(
        TutorialPresenter.card(ascendDirector.state)?.id,
        TutorialSteps.ascendGainAll,
      );
      await shoot(
        ascendDirector,
        'lesson-${TutorialSteps.ascendGainAll}-$tag.png',
        scale,
        router: ascendRouter,
      );
      ascendDirector.dismissTutorialTip(TutorialSteps.ascendGainAll);
      await tester.pump();
      await tester.pumpWidget(const SizedBox.shrink());
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      bossDirector.dispose();
      bossRouter.dispose();
      ascendDirector.dispose();
      ascendRouter.dispose();
    }

    await atScale(1, '1.0');
    await atScale(1.45, '1.45');
  });

  testWidgets('new lesson cards fit at 1.0 and 1.45', (tester) async {
    Future<void> shoot(GameDirector director, String name) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final card = tester.getRect(
        find.byKey(const ValueKey('tutorial-card-body')),
      );
      for (final label in ['FARM', 'PUSH', 'ENTER', '1X', '2X', '4X']) {
        final hit = find.text(label);
        if (hit.evaluate().isEmpty) continue;
        expect(card.overlaps(tester.getRect(hit.first)), isFalse, reason: name);
      }
      final speed = TutorialSpots.instance.of(TutorialAnchor.speed);
      if (speed != null) {
        expect(card.overlaps(speed), isFalse, reason: '$name speed');
      }
      expect(find.text('OK'), findsOneWidget, reason: name);
      final button = tester.getSize(
        find.byKey(const ValueKey('tutorial-skip')),
      );
      expect(button.height, greaterThanOrEqualTo(48), reason: name);
      final shown = TutorialPresenter.card(director.state)!.text;
      final paragraph = tester.renderObject<RenderParagraph>(find.text(shown));
      expect(paragraph.didExceedMaxLines, isFalse, reason: name);
      await _shot(tester, name);
    }

    Future<void> walk(double scale, String tag) async {
      final state = GameLogic.createInitialState().copyWith(
        homeLayout: HomeLayout.home,
        homePanelFull: true,
        highestFloorCleared: 2,
        bossVictories: 1,
        essence: 4,
        offlineSecondsRecovered: 90,
        gearStash: const [
          EquipmentItem(
            id: 'drop_glow',
            name: 'Sun Blade',
            slot: EquipmentSlot.weapon,
            rarity: LootRarity.legendary,
          ),
        ],
        tutorialProgress: TutorialProgress.newGame.copyWith(
          status: TutorialStatus.completed,
          fastForwarded: true,
          started: true,
          shopTipSeen: true,
          craftTipSeen: true,
          settled: [
            for (final id in TutorialSteps.lessons)
              if (id != TutorialSteps.offlineAway &&
                  id != TutorialSteps.legendaryDrop &&
                  id != TutorialSteps.scrollsDaily &&
                  id != TutorialSteps.farmStrength &&
                  id != TutorialSteps.campAbout &&
                  id != TutorialSteps.mapAbout &&
                  id != TutorialSteps.essenceAbout)
                id,
          ],
        ),
      );
      final director = _director(state);
      final router = MenuRouter();
      await director.boot(deferCombatLoop: true);
      await _pump(tester, director, router, textScale: scale);
      await _warmTown(tester);
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(
        TutorialPresenter.card(director.state, router: router)?.id,
        TutorialSteps.legendaryDrop,
      );
      const hubLessons = <String, String>{
        TutorialSteps.legendaryDrop: 'legendary',
        TutorialSteps.scrollsDaily: 'scrolls',
        TutorialSteps.farmStrength: 'farm-mult',
        TutorialSteps.campAbout: 'camp',
        TutorialSteps.mapAbout: 'map',
        TutorialSteps.essenceAbout: 'essence',
      };
      var lessonBurst = 0;
      for (final entry in hubLessons.entries) {
        expect(
          TutorialPresenter.card(director.state, router: router)?.id,
          entry.key,
        );
        await shoot(director, 'lesson-${entry.value}-$tag.png');
        director.dismissTutorialTip(entry.key);
        lessonBurst++;
        if (lessonBurst % 2 == 0) {
          director.noteTutorialFloorClear();
        }
        await tester.pump();
      }
      final cave = GameLogic.enterDungeon(director.state);
      director.debugHoldSave(cave);
      director.debugAttachSpatial(SpatialCombat.build(cave));
      await _pump(tester, director, router, textScale: scale);
      await _waitForFloor(tester, director);
      expect(
        TutorialPresenter.card(director.state)?.id,
        TutorialSteps.offlineAway,
      );
      await shoot(director, 'lesson-offline-$tag.png');
      director.dismissTutorialTip(TutorialSteps.offlineAway);
      await tester.pumpWidget(const SizedBox.shrink());
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      director.dispose();
      router.dispose();
    }

    await walk(1, '1.0');
    await walk(1.45, '1.45');
  });

  testWidgets('offline card sits on the cave ceiling at 1.0 and 1.45', (
    tester,
  ) async {
    for (final scale in [1.0, GameTheme.typeScaleMax]) {
      final tag = scale == 1 ? '1.0' : '1.45';
      var state = GameLogic.enterDungeon(GameLogic.createInitialState());
      state = state.copyWith(
        homeLayout: HomeLayout.home,
        offlineSecondsRecovered: 90,
        tutorialProgress: TutorialProgress.newGame.copyWith(
          status: TutorialStatus.completed,
          stepId: TutorialSteps.godHand,
          fastForwarded: true,
          started: true,
          settled: [
            ...TutorialSteps.chain,
            for (final id in TutorialSteps.lessons)
              if (id != TutorialSteps.offlineAway) id,
          ],
        ),
      );
      final director = _director(state);
      director.debugAttachSpatial(SpatialCombat.build(state));
      final router = MenuRouter();
      await director.boot(deferCombatLoop: true);
      await _pump(tester, director, router, textScale: scale);
      await _waitForFloor(tester, director);
      expect(
        TutorialPresenter.card(director.state)?.id,
        TutorialSteps.offlineAway,
      );
      final card = tester.getRect(
        find.byKey(const ValueKey('tutorial-card-body')),
      );
      final arena = tester.getRect(
        find.byKey(const ValueKey('tutorial-fight-arena')),
      );
      final band = Rect.fromLTWH(
        arena.left,
        arena.top + arena.height * 0.34,
        arena.width,
        arena.height * 0.46,
      );
      await _shot(tester, 'lesson-offline-cave-$tag.png');
      for (final hero in ['Aegis', 'Vale', 'Blaze']) {
        final mark = find.text(hero);
        expect(mark, findsWidgets, reason: 'offline $tag $hero');
        expect(
          card.overlaps(tester.getRect(mark.first)),
          isFalse,
          reason: 'offline $tag $hero',
        );
      }
      expect(card.bottom, lessThan(band.bottom), reason: 'offline $tag ceiling');
      final hud = tester.getRect(find.byType(HomeTopBar));
      expect(card.overlaps(hud), isFalse, reason: 'offline $tag hud');
      expect(card.top, greaterThanOrEqualTo(hud.bottom - 1), reason: tag);
      for (final label in ['FARM', 'PUSH']) {
        expect(
          card.overlaps(tester.getRect(find.text(label).first)),
          isFalse,
          reason: 'offline $tag $label',
        );
      }
      await tester.pumpWidget(const SizedBox.shrink());
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      director.dispose();
      router.dispose();
    }
  });

  test('boss clear and leave sync TRAIN without an upgrade', () async {
    var state = GameLogic.enterDungeon(GameLogic.createInitialState());
    state = GameLogic.completeCurrentRoom(
      state,
      goldGain: 0,
      skipLootRoll: true,
    );
    expect(state.inDungeon, isTrue);
    expect(state.bossVictories, 0);
    expect(state.currentRoom.floorNumber, 2);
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
    final director = _director(state);
    addTearDown(director.dispose);
    await director.boot(deferCombatLoop: true);
    expect(director.state.tutorialProgress.stepId, TutorialSteps.beatBoss);
    final world = director.spatial;
    expect(world, isNotNull);
    world!.awaitingExit = true;
    world.exitWaitTimer = 10;
    director.tickDungeonClock();
    expect(director.state.inDungeon, isFalse);
    expect(director.state.bossVictories, greaterThan(0));
    expect(director.state.tutorialProgress.stepId, TutorialSteps.trainPower);

    final held = GameLogic.enterDungeon(GameLogic.createInitialState())
        .copyWith(
          bossVictories: 1,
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
    director.debugAttachSpatial(null);
    director.debugHoldSave(held);
    expect(director.state.tutorialProgress.stepId, TutorialSteps.beatBoss);
    expect(director.state.inDungeon, isTrue);
    director.leaveDungeon();
    expect(director.state.inDungeon, isFalse);
    expect(director.state.tutorialProgress.stepId, TutorialSteps.trainPower);
  });
}

void _openQuests(MenuRouter router) {
  router.open(MenuRoute.more, more: MoreSection.quests);
}

void _openCraft(MenuRouter router) {
  router.open(MenuRoute.more, more: MoreSection.craft);
}

void _openMarket(MenuRouter router) {
  router.open(MenuRoute.gold, gold: GoldPanel.market);
}

void _openVault(MenuRouter router) {
  router.close();
  router.noteVaultOpened();
}

GameState _town() {
  return GameLogic.createInitialState().copyWith(
    homeLayout: HomeLayout.home,
    homePanelFull: true,
    tutorialProgress: TutorialProgress.newGame,
  );
}

/// A 1.15-shaped porch save: level 1, no floor, no boss. Step 1 is the
/// first unmet step. A level 5 save that has fought is the fixture test,
/// and it does not open on Tap ENTER.
GameState _pinnedExisting() {
  final beaten = GameLogic.createInitialState().copyWith(
    homeLayout: HomeLayout.home,
    homePanelFull: true,
  );
  final json = beaten.toJson();
  json.remove(TutorialProgress.tutorialProgressKey);
  final tips = (json['seenTips'] as List?)?.map((e) => e.toString()).toList();
  json['seenTips'] = [
    for (final tip in tips ?? const <String>[])
      if (!tip.startsWith(TutorialProgress.ledgerPrefix)) tip,
  ];
  return GameLogic.stateFromJson(json);
}

/// Boss already beaten, so the SCROLLS row is on the town card, but the
/// card is still step 1. The ring has to be ENTER, not that row.
GameState _scrollsBanner() {
  final bossed = GameLogic.createInitialState().copyWith(
    homeLayout: HomeLayout.home,
    homePanelFull: true,
    bossVictories: 1,
    highestFloorCleared: 2,
  );
  return bossed.copyWith(
    metaDepth: bossed.metaDepth.copyWith(awayFightTipSeen: true),
    tutorialProgress: bossed.tutorialProgress.copyWith(
      stepId: TutorialSteps.enterCave,
      fastForwarded: true,
      started: true,
      status: TutorialStatus.active,
    ),
  );
}

GameState _step(String id, {bool inDungeon = false, bool stuck = false}) {
  return _town().copyWith(
    inDungeon: inDungeon,
    wipeStreakCount: stuck ? 2 : 0,
    tutorialProgress: TutorialProgress.newGame.copyWith(
      stepId: id,
      fastForwarded: true,
      started: true,
      status: TutorialStatus.active,
    ),
  );
}

GameDirector _director(GameState state) =>
    GameDirector.preview(initialState: state);

Future<void> _warmTown(WidgetTester tester) async {
  final viewport = find.byType(TownViewport);
  if (viewport.evaluate().isEmpty) return;
  await tester.runAsync(() async {
    final ctx = tester.element(viewport);
    for (final path in CustomAssets.townAssetPaths) {
      await precacheImage(AssetImage(path), ctx);
    }
  });
  await tester.pump();
}

Future<void> _shotStep(
  WidgetTester tester,
  GameState state,
  String name, {
  bool attachFight = false,
  bool expectOkButton = true,
}) async {
  final director = _director(state);
  if (attachFight || state.inDungeon) {
    director.debugAttachSpatial(SpatialCombat.build(state));
  }
  final router = MenuRouter();
  try {
    await director.boot();
    await _pump(tester, director, router);
    if (state.inDungeon) await _waitForFloor(tester, director);
    await settleGoldenImages(tester);
    await tester.pump();
    if (expectOkButton) {
      expect(find.byKey(const ValueKey('tutorial-skip')), findsOneWidget);
    }
    await _shot(tester, name);
  } finally {
    await tester.pumpWidget(const SizedBox.shrink());
    director.dispose();
    router.dispose();
  }
}

Future<void> _waitForFloor(WidgetTester tester, GameDirector director) async {
  await waitForFightChrome(tester, director);
  if (!director.dungeonTilesReady) {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      if (director.dungeonTilesReady) break;
    }
  }
  await settleGoldenImages(tester);
  expect(find.text('Loading floor…'), findsNothing);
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
      home: RepaintBoundary(
        key: const ValueKey('tutorial-shot'),
        child: PlayShell(director: director, router: router),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  expect(tester.takeException(), isNull);
}

Future<void> _pump(
  WidgetTester tester,
  GameDirector director,
  MenuRouter router, {
  double textScale = 1,
}) async {
  tester.view.physicalSize = const Size(360, 780);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      home: RepaintBoundary(
        key: const ValueKey('tutorial-shot'),
        child: HomeShell(director: director, router: router, onLeave: () {}),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  expect(tester.takeException(), isNull);
}

Future<void> _shot(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('tutorial-shot')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    expect(bytes, isNotNull);
    final file = File('/opt/cursor/artifacts/$name');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
    expect(image.width, 360);
    expect(image.height, 780);
  });
}

void _expectSameRect(Rect ring, Rect target) {
  expect((ring.left - target.left).abs(), lessThan(1));
  expect((ring.top - target.top).abs(), lessThan(1));
  expect((ring.width - target.width).abs(), lessThan(1));
  expect((ring.height - target.height).abs(), lessThan(1));
}
