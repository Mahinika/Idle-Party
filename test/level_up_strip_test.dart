import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/ui/shell/level_up_strip.dart';

void main() {
  testWidgets('banner shows on a level gain, then hides', (tester) async {
    final director = GameDirector(
      InMemoryGameStorage(),
      enableSpatialLoop: false,
    );
    await director.boot();
    await director.startNewGame(HeroSpecs.starterUnlocked);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LevelUpStrip(
            director: director,
            visibleFor: const Duration(seconds: 2),
          ),
        ),
      ),
    );
    expect(find.byKey(LevelUpKeys.strip), findsNothing);
    director.debugLevelUpFirstHero();
    await tester.pump();
    expect(find.text('LEVEL UP!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('LEVEL UP!'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    director.dispose();
    await tester.pump(const Duration(seconds: 10));
  });
}
