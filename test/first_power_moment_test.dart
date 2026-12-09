import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/first_power_moment.dart';
import 'package:idle_party/core/ui_feedback.dart';
import 'package:idle_party/ui/feedback_toast.dart';

void main() {
  group('FirstPowerMoment.line', () {
    test('first level of a fresh party names the hero', () {
      expect(
        FirstPowerMoment.line(
          levelsBefore: const [1, 1, 1],
          levelsAfter: const [2, 1, 1],
          names: const ['Brann', 'Ilse', 'Moro'],
          ascensionLevel: 0,
          bossVictories: 0,
        ),
        'LEVEL UP! Brann Lv 2',
      );
    });

    test('several heroes at once read as the party', () {
      expect(
        FirstPowerMoment.line(
          levelsBefore: const [1, 1, 1],
          levelsAfter: const [2, 2, 1],
          names: const ['Brann', 'Ilse', 'Moro'],
          ascensionLevel: 0,
          bossVictories: 0,
        ),
        'LEVEL UP! Party Lv 2',
      );
    });

    test('no level gained → no moment', () {
      expect(
        FirstPowerMoment.line(
          levelsBefore: const [1, 1, 1],
          levelsAfter: const [1, 1, 1],
          names: const ['Brann', 'Ilse', 'Moro'],
          ascensionLevel: 0,
          bossVictories: 0,
        ),
        isNull,
      );
    });

    test('fires only once: a hero already past Lv1 blocks it', () {
      expect(
        FirstPowerMoment.line(
          levelsBefore: const [2, 1, 1],
          levelsAfter: const [2, 2, 1],
          names: const ['Brann', 'Ilse', 'Moro'],
          ascensionLevel: 0,
          bossVictories: 0,
        ),
        isNull,
      );
    });

    test('after a boss kill or an Rebirth it stays quiet', () {
      for (final (al, bosses) in const [(0, 1), (1, 0)]) {
        expect(
          FirstPowerMoment.line(
            levelsBefore: const [1, 1, 1],
            levelsAfter: const [2, 1, 1],
            names: const ['Brann', 'Ilse', 'Moro'],
            ascensionLevel: al,
            bossVictories: bosses,
          ),
          isNull,
        );
      }
    });

    test('a hero who just joined does not count as a level', () {
      expect(
        FirstPowerMoment.line(
          levelsBefore: const [1, 1],
          levelsAfter: const [1, 1, 3],
          names: const ['Brann', 'Ilse', 'Moro'],
          ascensionLevel: 0,
          bossVictories: 0,
        ),
        isNull,
      );
    });

    test('timings sit between the boss freeze and a hitch', () {
      expect(FirstPowerMoment.holdSeconds, greaterThan(0.075));
      expect(FirstPowerMoment.holdSeconds, lessThanOrEqualTo(0.3));
      expect(FirstPowerMoment.bannerSeconds, greaterThan(2.8));
    });
  });

  group('UiFeedback.presentPower', () {
    test('uses the celebrate slot and marks the power moment', () {
      final ui = UiFeedback();
      expect(ui.presentPower('LEVEL UP! Brann Lv 2', life: 4), isTrue);
      expect(ui.celebrating, isTrue);
      expect(ui.powerMoment, isTrue);
      expect(ui.toast, 'LEVEL UP! Brann Lv 2');

      // The usual LEVEL UP tip waits behind it.
      expect(ui.showToast('LEVEL UP!', life: 2.2), isTrue);
      expect(ui.toast, 'LEVEL UP! Brann Lv 2');
      ui.tick(4.1);
      expect(ui.toast, 'LEVEL UP!');
      expect(ui.powerMoment, isFalse);
    });

    test('a floor clear waits behind the banner, then is no power moment', () {
      final ui = UiFeedback();
      ui.presentPower('LEVEL UP! Brann Lv 2', life: 4);
      expect(ui.presentClear('F1 CLEAR · +10g', life: 2.8), isTrue);
      // The banner keeps the slot for its whole life.
      expect(ui.toast, 'LEVEL UP! Brann Lv 2');
      expect(ui.powerMoment, isTrue);
      ui.tick(2.0);
      expect(ui.toast, 'LEVEL UP! Brann Lv 2');
      ui.tick(2.1);
      expect(ui.toast, 'F1 CLEAR · +10g');
      expect(ui.celebrating, isTrue);
      expect(ui.powerMoment, isFalse);
    });

    test('a tip after the queued clear does not push the clear out', () {
      final ui = UiFeedback();
      ui.presentPower('LEVEL UP! Brann Lv 2', life: 4);
      ui.presentClear('F1 CLEAR · +10g', life: 2.8);
      ui.showToast('LEVEL UP!', life: 2.2);
      ui.tick(4.1);
      expect(ui.toast, 'F1 CLEAR · +10g');
    });

    test('danger still replaces the banner', () {
      final ui = UiFeedback();
      ui.presentPower('LEVEL UP! Brann Lv 2', life: 4);
      ui.showToast('Party down', life: 2, kind: NoticeKind.danger);
      expect(ui.toast, 'Party down');
      expect(ui.powerMoment, isFalse);
    });
  });

  testWidgets('pop toast scales in and settles at full size', (tester) async {
    Widget host({required bool pop}) => MaterialApp(
      home: Scaffold(
        body: FeedbackToast(
          message: 'LEVEL UP! Brann Lv 2',
          kind: NoticeKind.celebrate,
          pop: pop,
        ),
      ),
    );

    await tester.pumpWidget(host(pop: true));
    double scaleOf() => tester
        .widget<Transform>(
          find
              .descendant(
                of: find.byType(TweenAnimationBuilder<double>),
                matching: find.byType(Transform),
              )
              .first,
        )
        .transform
        .storage[0]; // x scale (z stays 1, so not getMaxScaleOnAxis)
    expect(scaleOf(), lessThan(1.0));
    await tester.pumpAndSettle();
    expect(scaleOf(), closeTo(1.0, 0.001));

    await tester.pumpWidget(host(pop: false));
    expect(find.text('LEVEL UP! Brann Lv 2'), findsOneWidget);
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
  });

  test('HOME shows the banner over the cave fight, not other toasts', () {
    bool shows({
      bool toast = true,
      bool cave = true,
      bool open = false,
      bool power = false,
    }) =>
        FirstPowerMoment.homeShellShows(
          hasToast: toast,
          inDungeon: cave,
          routerOpen: open,
          power: power,
        );
    expect(shows(power: true), isTrue);
    expect(shows(), isFalse);
    expect(shows(cave: false), isTrue);
    expect(shows(open: true), isTrue);
    expect(shows(toast: false, power: true), isFalse);
  });

  testWidgets('pop banner text is larger than a plain celebrate', (
    tester,
  ) async {
    Future<double> sizeOf({required bool pop}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FeedbackToast(
              message: 'LEVEL UP! Party Lv 2',
              kind: NoticeKind.celebrate,
              pop: pop,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final text = tester.widget<Text>(find.text('LEVEL UP! Party Lv 2'));
      return text.style!.fontSize!;
    }

    final plain = await sizeOf(pop: false);
    final popped = await sizeOf(pop: true);
    expect(popped, closeTo(plain * FeedbackToast.popTextScale, 0.01));
  });
}
