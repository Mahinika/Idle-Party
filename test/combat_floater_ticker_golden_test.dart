import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/ui/shell/combat_fight_ticker.dart';
import 'package:idle_party/ui/shell/dungeon_target_hud.dart';
import 'package:idle_party/ui/spatial_dungeon_view.dart';

import 'shell_golden_harness.dart';
import 'widget_golden.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await ensureShellGoldenFonts();
  });

  testWidgets('combat fight ticker in real shell under target strip A56', (
    tester,
  ) async {
    bindA56View(tester);
    debugHoldFloorBake();
    final director = await fightHitGoldenDirector();
    var directorLive = true;
    addTearDown(() {
      if (directorLive) director.dispose();
    });
    final router = MenuRouter();
    addTearDown(router.dispose);
    final goldenKey = GlobalKey();

    await tester.pumpWidget(
      shellGoldenScaffold(
        SizedBox(
          width: 360,
          child: Column(
            key: goldenKey,
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TargetCornerHud(director: director),
              CombatFightTicker(
                director: director,
                routerOpen: router.isOpen,
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    director.setDungeonTilesReady(true);
    stageFightTickerLine(director);
    await pumpGoldenFrames(tester, ms: 160);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byKey(goldenKey),
      matchesGoldenFile('$widgetGoldenRoot/combat_fight_ticker_a56.png'),
    );
    director.dispose();
    directorLive = false;
  });
}