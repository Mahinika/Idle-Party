import 'package:flutter/material.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/models/vfx_quality.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/ui/floater_paint.dart';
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

  testWidgets('fight hit golden full VFX 2x pace A56', (tester) async {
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
}