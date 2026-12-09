import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/power_pulse.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/ui/shell/power_pulse_strip.dart';

void main() {
  test('only a real gain is worth a line', () {
    expect(PowerPulse.worthShowing(100, 101), isFalse);
    expect(PowerPulse.worthShowing(100, 100), isFalse);
    expect(PowerPulse.worthShowing(100, 90), isFalse);
    expect(PowerPulse.worthShowing(100, 102), isTrue);
  });

  testWidgets('strip shows a gain, adds gains, hides, ignores drops', (
    tester,
  ) async {
    final director = GameDirector(
      InMemoryGameStorage(),
      enableSpatialLoop: false,
    );
    await director.boot();
    await director.startNewGame(HeroSpecs.starterUnlocked);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PowerPulseStrip(
            director: director,
            visibleFor: const Duration(seconds: 2),
          ),
        ),
      ),
    );
    expect(find.byKey(PowerPulseKeys.strip), findsNothing);

    director.debugSetAttackBonus(3);
    await tester.pump();
    final base = PowerPulse.strength(director.state);
    expect(find.byKey(PowerPulseKeys.strip), findsOneWidget);
    expect(find.text('STRONGER +36'), findsOneWidget);
    expect(find.text('POWER $base'), findsOneWidget);

    director.debugSetAttackBonus(4);
    await tester.pump();
    expect(find.text('STRONGER +48'), findsOneWidget);

    director.debugSetAttackBonus(1);
    await tester.pump();
    expect(find.text('STRONGER +48'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    expect(find.byKey(PowerPulseKeys.strip), findsNothing);
    await tester.pumpWidget(const SizedBox());
    director.dispose();
    await tester.pump(const Duration(seconds: 10));
  });
}
