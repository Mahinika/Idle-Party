import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/ui/floater_paint.dart';
import 'package:idle_party/ui/spatial_dungeon_view.dart';

import 'shell_golden_harness.dart';

/// Dungeon-only floaters (no home chrome) — proves paint path for gutters.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await ensureShellGoldenFonts();
  });

  setUp(() {
    debugReleaseFloorBake();
    debugResetFloaterCaches();
    SpatialCombat.hideHealFloaters = false;
  });

  testWidgets('dungeon viewport shows gutter floaters A56', (tester) async {
    debugHoldFloorBake();
    bindA56View(tester);
    final director = await fightHitGoldenDirector();
    var directorLive = true;
    addTearDown(() {
      if (directorLive) director.dispose();
    });
    final key = GlobalKey();
    await tester.pumpWidget(
      MediaQuery(
        data: shellGoldenMedia,
        child: MaterialApp(
          home: RepaintBoundary(
            key: key,
            child: SizedBox(
              width: 360,
              height: 420,
              child: SpatialDungeonView(
                director: director,
                cameraTopInset: 8,
                cameraBottomInset: 72,
              ),
            ),
          ),
        ),
      ),
    );
    await waitForFightChrome(tester, director);
    stageFightHitProof(director);
    expect(director.spatial!.floaters.length, greaterThanOrEqualTo(6));
    await pumpGoldenFrames(tester, ms: 200);
    await expectLater(
      find.byKey(key),
      matchesGoldenFile('goldens/after/fight_floater_dungeon_a56.png'),
    );
    director.dispose();
    directorLive = false;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 20));
  });
}