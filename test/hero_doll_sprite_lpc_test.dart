import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/ui/hero_doll_sprite.dart';
import 'package:idle_party/visual/lpc/lpc_frame_catalog.dart';
import 'package:idle_party/visual/lpc/lpc_warrior_flags.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(LpcWarriorPaperdollFlags.resetForTest);

  test('GEAR lpcPaperdoll flag matches fight family gate', () {
    final hero = GameDirector.preview().state.heroes.first.copyWith(
      specId: HeroSpecId.discipline,
    );
    expect(LpcFrameCatalog.supportsHero(hero), isFalse);
    expect(LpcFrameCatalog.drawsHeroInFight(hero), isTrue);
  });

  testWidgets('lpcPaperdoll off keeps cutout load path for healer', (
    tester,
  ) async {
    final director = GameDirector.preview();
    final hero = director.state.heroes.first.copyWith(
      specId: HeroSpecId.discipline,
    );
    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);

    await tester.pumpWidget(
      MaterialApp(
        home: HeroDollSprite(hero: hero, size: 48, lpcPaperdoll: false),
      ),
    );
    await tester.pump();
    expect(find.byType(HeroDollSprite), findsOneWidget);
    // Cutout path warms the rig; LPC tier idle paths are not required.
    expect(LpcFrameCatalog.supportsHero(hero), isFalse);
  });

  testWidgets('lpcPaperdoll defaults on when LPC enabled', (tester) async {
    final director = GameDirector.preview();
    final hero = director.state.heroes.first.copyWith(
      specId: HeroSpecId.discipline,
    );
    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);

    await tester.pumpWidget(
      MaterialApp(home: HeroDollSprite(hero: hero, size: 48)),
    );
    await tester.pump();
    expect(find.byType(CustomPaint), findsWidgets);
  });

  testWidgets('lpcPaperdoll on builds for healer-body hero when LPC enabled', (
    tester,
  ) async {
    final director = GameDirector.preview();
    final hero = director.state.heroes.first.copyWith(
      specId: HeroSpecId.discipline,
    );
    LpcWarriorPaperdollFlags.setDebugSessionForTest(true);

    await tester.pumpWidget(
      MaterialApp(
        home: HeroDollSprite(
          hero: hero,
          size: 48,
          lpcPaperdoll: true,
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(CustomPaint), findsWidgets);
  });
}