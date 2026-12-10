import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/home_layout.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/core/new_tab_mark.dart';
import 'package:idle_party/ui/shell/home/home_shell.dart';

void main() {
  testWidgets('NEW! shows on a fresh tab and goes away once it is opened', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final seeded = GameLogic.createInitialState(
      now: DateTime(2026, 11, 16),
    ).copyWith(
      homeLayout: HomeLayout.home,
      bossVictories: 2,
      highestFloorCleared: 3,
      essence: 10,
    );
    final director = GameDirector.preview(
      initialState: GameLogic.enterDungeon(seeded),
    );
    addTearDown(director.dispose);
    final router = MenuRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: HomeShell(director: director, router: router, onLeave: () {}),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(NewTabMark.isNew(director.state, MenuRoute.shop), isTrue);
    expect(find.text('NEW!'), findsWidgets);

    router.open(MenuRoute.shop);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(NewTabMark.isNew(director.state, MenuRoute.shop), isFalse);
    expect(NewTabMark.isNew(director.state, MenuRoute.map), isTrue);

    router.close();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('NEW!'), findsWidgets); // MAP / ESSENCE still new
  });

  test('a player who has reborn never sees NEW!', () {
    final s = GameLogic.createInitialState(
      now: DateTime(2026, 11, 16),
    ).copyWith(ascensionLevel: 1);
    expect(NewTabMark.isNew(s, MenuRoute.shop), isFalse);
  });
}
