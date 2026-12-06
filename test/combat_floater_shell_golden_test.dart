import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/models/combat_numbers_density.dart';
import 'package:idle_party/models/vfx_quality.dart';
import 'package:idle_party/spatial/combat_floater_layout.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/ui/floater_paint.dart';
import 'package:idle_party/ui/game_theme.dart';
import 'package:idle_party/ui/shell/home/fight_seam.dart';
import 'package:idle_party/ui/shell/home/home_shell.dart';
import 'package:idle_party/ui/spatial_dungeon_view.dart';

import 'shell_golden_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await ensureShellGoldenFonts();
  });

  setUp(() {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    debugReleaseFloorBake();
    debugResetFloaterCaches();
    SpatialCombat.hideHealFloaters = false;
    SpatialCombat.compactNumbers = false;
    SpatialCombat.combatNumbersDensity = CombatNumbersDensity.all;
  });

  testWidgets('fight hit golden minimal VFX A56', (tester) async {
    debugHoldFloorBake();
    bindA56View(tester);
    final director = await fightHitGoldenDirector(vfx: VfxQuality.minimal);
    var directorLive = true;
    addTearDown(() {
      if (directorLive) director.dispose();
    });
    final router = MenuRouter();
    addTearDown(router.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: shellGoldenScaffold(
          HomeShell(director: director, router: router, onLeave: () {}),
        ),
      ),
    );
    await waitForFightChrome(tester, director);
    stageFightHitProof(director);
    await pumpGoldenFrames(tester, ms: 120);
    await settleGoldenImages(tester);
    expect(tester.takeException(), isNull);
    await expectShellGolden(tester, find.byKey(key), 'fight_hit_min_a56.png');
    director.dispose();
    directorLive = false;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });

  testWidgets('fight hit golden full VFX A56', (tester) async {
    debugHoldFloorBake();
    bindA56View(tester);
    final director = await fightHitGoldenDirector();
    var directorLive = true;
    addTearDown(() {
      if (directorLive) director.dispose();
    });
    final router = MenuRouter();
    addTearDown(router.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: shellGoldenScaffold(
          HomeShell(director: director, router: router, onLeave: () {}),
        ),
      ),
    );
    await waitForFightChrome(tester, director);
    stageFightHitProof(director);
    expect(director.spatial!.floaters.length, greaterThanOrEqualTo(6));
    await pumpGoldenFrames(tester, ms: 120);
    await settleGoldenImages(tester);
    expect(find.text('WELCOME BACK'), findsNothing);
    expect(tester.takeException(), isNull);
    await expectShellGolden(tester, find.byKey(key), 'fight_hit_a56.png');
    director.dispose();
    directorLive = false;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });

  testWidgets('fight hit golden full VFX A56 text 1.45', (tester) async {
    debugHoldFloorBake();
    bindA56View(tester);
    final director = await fightHitGoldenDirector();
    var directorLive = true;
    addTearDown(() {
      if (directorLive) director.dispose();
    });
    final router = MenuRouter();
    addTearDown(router.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: shellGoldenScaffoldAtTextScale(
          GameTheme.typeScaleMax,
          HomeShell(director: director, router: router, onLeave: () {}),
        ),
      ),
    );
    await waitForFightChrome(tester, director);
    stageFightHitProof(director);
    await pumpGoldenFrames(tester, ms: 120);
    await settleGoldenImages(tester);
    expect(tester.takeException(), isNull);
    await expectShellGolden(
      tester,
      find.byKey(key),
      'fight_hit_text145_a56.png',
    );
    director.dispose();
    directorLive = false;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });

  testWidgets('fight hit golden full VFX 2x pace A56', (tester) async {
    debugHoldFloorBake();
    bindA56View(tester);
    final director = await fightHitGoldenDirector(combatPace: 2);
    var directorLive = true;
    addTearDown(() {
      if (directorLive) director.dispose();
    });
    final router = MenuRouter();
    addTearDown(router.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: shellGoldenScaffold(
          HomeShell(director: director, router: router, onLeave: () {}),
        ),
      ),
    );
    await waitForFightChrome(tester, director);
    stageFightHitProof(director, combatPace: 2);
    await pumpGoldenFrames(tester, ms: 120);
    await settleGoldenImages(tester);
    expect(tester.takeException(), isNull);
    await expectShellGolden(tester, find.byKey(key), 'fight_hit_2x_a56.png');
    director.dispose();
    directorLive = false;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });

  testWidgets('fight 2x combat numbers All A56', (tester) async {
    debugHoldFloorBake();
    bindA56View(tester);
    final director = await fightHitGoldenDirector(
      combatPace: 2,
      combatNumbersDensity: CombatNumbersDensity.all,
    );
    var directorLive = true;
    addTearDown(() {
      if (directorLive) director.dispose();
    });
    final router = MenuRouter();
    addTearDown(router.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: shellGoldenScaffold(
          HomeShell(director: director, router: router, onLeave: () {}),
        ),
      ),
    );
    await waitForFightChrome(tester, director);
    stageFightHitProof(director, combatPace: 2);
    await pumpGoldenFrames(tester, ms: 120);
    await settleGoldenImages(tester);
    SpatialCombat.combatNumbersDensity = director.state.combatNumbersDensity;
    await expectShellGolden(
      tester,
      find.byKey(key),
      'fight_hit_2x_numbers_all_a56.png',
    );
    director.dispose();
    directorLive = false;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });

  testWidgets('fight high HP small hits numbers All A56', (tester) async {
    debugHoldFloorBake();
    bindA56View(tester);
    final director = await fightHitGoldenDirector(
      combatNumbersDensity: CombatNumbersDensity.all,
    );
    var directorLive = true;
    addTearDown(() {
      if (directorLive) director.dispose();
    });
    final router = MenuRouter();
    addTearDown(router.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: shellGoldenScaffold(
          HomeShell(director: director, router: router, onLeave: () {}),
        ),
      ),
    );
    await waitForFightChrome(tester, director);
    stageFewerHpCapProof(director);
    await pumpGoldenFrames(tester, ms: 120);
    await settleGoldenImages(tester);
    SpatialCombat.combatNumbersDensity = director.state.combatNumbersDensity;
    await expectShellGolden(
      tester,
      find.byKey(key),
      'fight_high_hp_small_numbers_all_a56.png',
    );
    director.dispose();
    directorLive = false;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });

  testWidgets('fight high HP small hits numbers Fewer A56', (tester) async {
    debugHoldFloorBake();
    bindA56View(tester);
    final director = await fightHitGoldenDirector(
      combatNumbersDensity: CombatNumbersDensity.fewer,
    );
    var directorLive = true;
    addTearDown(() {
      if (directorLive) director.dispose();
    });
    final router = MenuRouter();
    addTearDown(router.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: shellGoldenScaffold(
          HomeShell(director: director, router: router, onLeave: () {}),
        ),
      ),
    );
    await waitForFightChrome(tester, director);
    stageFewerHpCapProof(director);
    await pumpGoldenFrames(tester, ms: 120);
    await settleGoldenImages(tester);
    SpatialCombat.combatNumbersDensity = director.state.combatNumbersDensity;
    await expectShellGolden(
      tester,
      find.byKey(key),
      'fight_high_hp_small_numbers_fewer_a56.png',
    );
    director.dispose();
    directorLive = false;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });

  testWidgets('fight 2x combat numbers Fewer A56', (tester) async {
    debugHoldFloorBake();
    bindA56View(tester);
    final director = await fightHitGoldenDirector(
      combatPace: 2,
      combatNumbersDensity: CombatNumbersDensity.fewer,
    );
    var directorLive = true;
    addTearDown(() {
      if (directorLive) director.dispose();
    });
    final router = MenuRouter();
    addTearDown(router.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: shellGoldenScaffold(
          HomeShell(director: director, router: router, onLeave: () {}),
        ),
      ),
    );
    await waitForFightChrome(tester, director);
    stageFightHitProof(director, combatPace: 2);
    await pumpGoldenFrames(tester, ms: 120);
    await settleGoldenImages(tester);
    SpatialCombat.combatNumbersDensity = director.state.combatNumbersDensity;
    await expectShellGolden(
      tester,
      find.byKey(key),
      'fight_hit_2x_numbers_fewer_a56.png',
    );
    director.dispose();
    directorLive = false;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });

  testWidgets('gutter loot stays clear of FARM/PUSH/LEAVE/UPGRADES', (
    tester,
  ) async {
    debugHoldFloorBake();
    bindA56View(tester);
    final director = await fightHitGoldenDirector();
    var directorLive = true;
    addTearDown(() {
      if (directorLive) director.dispose();
    });
    final router = MenuRouter();
    addTearDown(router.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: shellGoldenScaffold(
          HomeShell(director: director, router: router, onLeave: () {}),
        ),
      ),
    );
    await waitForFightChrome(tester, director);
    stageFightHitProof(director);
    await pumpGoldenFrames(tester, ms: 120);
    await settleGoldenImages(tester);
    expect(tester.takeException(), isNull);

    final farm = find.text('FARM');
    final push = find.text('PUSH');
    final leave = find.byKey(FightSeam.leaveFaceKey);
    final list = find.byKey(FightFieldControls.panelToggleFaceKey);
    expect(farm, findsWidgets);
    expect(push, findsWidgets);
    expect(leave, findsOneWidget);
    expect(list, findsOneWidget);

    final blocked = <Rect>[
      tester.getRect(farm.last),
      tester.getRect(push.last),
      tester.getRect(leave),
      tester.getRect(list),
    ];
    final hint = find.byKey(FightFieldControls.modeHintKey);
    if (hint.evaluate().isNotEmpty) {
      blocked.add(tester.getRect(hint));
    }

    final viewFinder = find.byType(SpatialDungeonView);
    expect(viewFinder, findsOneWidget);
    final dungeon = tester.widget<SpatialDungeonView>(viewFinder);
    expect(
      dungeon.cameraBottomInset,
      greaterThan(0),
      reason: 'fight shell must reserve the FARM/PUSH/LEAVE/UPGRADES row',
    );
    final viewRect = tester.getRect(viewFinder);
    final tile = viewRect.width / dungeon.director.state.viewCols;
    final inset = CombatFloaterLayout.gutterLaneBottomInsetPx(
      tile: tile,
      cameraBottomInset: dungeon.cameraBottomInset,
    );
    final laneBottom = viewRect.bottom - inset;
    for (final rect in blocked) {
      expect(
        rect.top,
        greaterThanOrEqualTo(laneBottom - 0.5),
        reason:
            'gutter lane floor ($laneBottom) must sit on or above ${rect.top} of the action row',
      );
    }

    final world = director.spatial!;
    expect(
      world.floaters.any((f) => f.placement.isGutter),
      isTrue,
      reason: 'combat numbers and DODGE/BLOCK/PARRY use side gutters',
    );
    expect(
      world.floaters.any(
        (f) => f.placement == CombatFloaterPlacement.gutterParty,
      ),
      isTrue,
      reason: 'loot stays in the party gutter',
    );

    final viewCols = dungeon.director.state.viewCols.toDouble();
    final placed = layoutGutterLabelRects(
      floaters: world.floaters,
      tile: tile,
      viewWidthTiles: viewCols,
      viewHeightPx: viewRect.height,
      cameraBottomInset: dungeon.cameraBottomInset,
    );
    expect(placed, isNotEmpty);
    final viewLocal = Rect.fromLTWH(0, 0, viewRect.width, viewRect.height);
    final localLaneBottom = viewRect.height - inset;
    final center = Rect.fromLTRB(
      viewRect.width * 0.34,
      viewRect.height * 0.18,
      viewRect.width * 0.66,
      localLaneBottom,
    );
    for (final item in placed) {
      expect(item.rect.left, greaterThanOrEqualTo(viewLocal.left - 0.5));
      expect(item.rect.top, greaterThanOrEqualTo(viewLocal.top - 0.5));
      expect(item.rect.right, lessThanOrEqualTo(viewLocal.right + 0.5));
      expect(item.rect.bottom, lessThanOrEqualTo(viewLocal.bottom + 0.5));
      final placement = item.floater.placement;
      if (placement == CombatFloaterPlacement.gutterParty) {
        expect(
          item.rect.center.dx,
          lessThan(center.center.dx),
          reason: '${item.floater.text} is not in the party gutter lane',
        );
      } else if (placement == CombatFloaterPlacement.gutterEnemy) {
        expect(
          item.rect.center.dx,
          greaterThan(center.center.dx),
          reason: '${item.floater.text} is not in the enemy gutter lane',
        );
      } else {
        expect(
          item.rect.overlaps(center),
          isFalse,
          reason: '${item.floater.text} entered the centre scrum band',
        );
      }
      final labelBottom = viewRect.top + item.rect.bottom;
      for (final rect in blocked) {
        expect(
          labelBottom,
          lessThanOrEqualTo(rect.top + 0.5),
          reason:
              '${item.floater.text} overlaps the FARM/PUSH/LEAVE/UPGRADES row',
        );
      }
    }
    for (var i = 0; i < placed.length; i++) {
      for (var j = i + 1; j < placed.length; j++) {
        if (placed[i].floater.placement != placed[j].floater.placement) {
          continue;
        }
        expect(
          placed[i].rect.overlaps(placed[j].rect),
          isFalse,
          reason:
              '${placed[i].floater.text} overlaps ${placed[j].floater.text}',
        );
      }
    }

    director.dispose();
    directorLive = false;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });
}
