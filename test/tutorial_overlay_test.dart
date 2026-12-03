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
import 'package:idle_party/core/tutorial_progress.dart';
import 'package:idle_party/models/vfx_quality.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/ui/game_theme.dart';
import 'package:idle_party/ui/shell/home/home_shell.dart';
import 'package:idle_party/ui/shell/home/town_viewport.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('SKIP is at least 48 dp and step 1 rings ENTER only', (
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
    expect(find.text('1/8'), findsOneWidget);
    expect(find.text('Tap ENTER.'), findsWidgets);

    final fight = tester.getCenter(find.text('FIGHT'));
    final enter = tester.getRect(find.byKey(TownEnterCoach.pulseKey));
    expect(enter.inflate(8).contains(fight), isFalse);
    expect(find.byKey(const ValueKey('tutorial-ring-pulse')), findsOneWidget);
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

  testWidgets('portrait shots of each step, the shop tip, and a 1.15 save', (
    tester,
  ) async {
    await _shotStep(tester, _town(), 'tutorial-step-1-fresh.png');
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
      _step(TutorialSteps.trainPower, inDungeon: true),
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
      ),
    );
    await _shotStep(tester, shop, 'tutorial-shop-tip.png');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

GameState _town() {
  return GameLogic.createInitialState().copyWith(
    homeLayout: HomeLayout.home,
    homePanelFull: true,
    tutorialProgress: TutorialProgress.newGame,
  );
}

/// A 1.15-shaped save (no tutorial field) with the boss already beaten, so
/// ESSENCE, SHOP, and MAP stay on screen. Pinned to step 1 for the shot.
/// Live play fast-forwards to the first step that is not already done.
GameState _pinnedExisting() {
  final beaten = GameLogic.createInitialState().copyWith(
    homeLayout: HomeLayout.home,
    homePanelFull: true,
    bossVictories: 1,
  );
  final json = beaten.toJson();
  json.remove(TutorialProgress.tutorialProgressKey);
  final tips = (json['seenTips'] as List?)?.map((e) => e.toString()).toList();
  json['seenTips'] = [
    for (final tip in tips ?? const <String>[])
      if (!tip.startsWith(TutorialProgress.ledgerPrefix)) tip,
  ];
  final loaded = GameLogic.stateFromJson(json);
  return loaded.copyWith(
    tutorialProgress: loaded.tutorialProgress.copyWith(
      stepId: TutorialSteps.enterCave,
      fastForwarded: true,
      started: true,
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

GameDirector _director(GameState state) => GameDirector.preview(initialState: state);

Future<void> _shotStep(
  WidgetTester tester,
  GameState state,
  String name, {
  bool attachFight = false,
}) async {
  final director = _director(state);
  if (attachFight) {
    director.debugAttachSpatial(SpatialCombat.build(state));
  }
  final router = MenuRouter();
  addTearDown(director.dispose);
  addTearDown(router.dispose);
  await _pump(tester, director, router);
  expect(find.byKey(const ValueKey('tutorial-skip')), findsOneWidget);
  await _shot(tester, name);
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
