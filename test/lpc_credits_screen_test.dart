import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/lpc_parts_credits.dart';
import 'package:idle_party/ui/shell/lpc_credits_screen.dart';

import 'shell_golden_harness.dart';
import 'widget_golden.dart';

Finder _firstCreditLink() =>
    find.byWidgetPredicate(
      (w) =>
          w is InkWell &&
          w.child is Text &&
          (w.child! as Text).data?.startsWith('https://') == true,
    );

late List<LpcCreditPartRow> kLpcCreditRows;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    kLpcCreditRows = await LpcPartsCredits.load();
  });

  tearDown(resetLpcCreditUrlOpenerForTest);

  test('lpc_parts_credits.csv lists every shipped part', () {
    final csv = File('assets/credits/lpc_parts_credits.csv');
    expect(csv.existsSync(), isTrue);
    final lines = csv.readAsLinesSync().where((l) => l.trim().isNotEmpty).toList();
    expect(lines.first.startsWith('part,'), isTrue);
    expect(lines.length, greaterThan(1));
    for (var i = 1; i < lines.length; i++) {
      expect(lines[i].contains('OGA-BY'), isTrue);
      expect(lines[i].contains('https://'), isTrue);
    }
  });

  testWidgets('LPC credits screen loads rows and BACK pops', (tester) async {
    bindA56View(tester);
    await ensureShellGoldenFonts();
    await tester.pumpWidget(
      MediaQuery(
        data: shellGoldenMedia,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: TextButton(
                  onPressed: () =>
                      LpcCreditsScreen.open(ctx, rowsForTest: kLpcCreditRows),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(LpcCreditsScreen.listKey), findsOneWidget);
    expect(find.text('BACK'), findsOneWidget);
    await tester.tap(find.text('BACK'));
    await tester.pumpAndSettle();
    expect(find.byType(LpcCreditsScreen), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('failed link shows URL text without dialog', (tester) async {
    lpcCreditUrlOpener = (_) async => false;
    bindA56View(tester);
    await ensureShellGoldenFonts();
    await tester.pumpWidget(
      MediaQuery(
        data: shellGoldenMedia,
        child: MaterialApp(
          home: LpcCreditsScreen(rowsForTest: kLpcCreditRows),
        ),
      ),
    );
    await tester.pump();
    final link = _firstCreditLink();
    expect(link, findsWidgets);
    await tester.tap(link.first);
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SelectableText), findsWidgets);
  });

  testWidgets('LPC credits screen golden', (tester) async {
    await pumpWidgetGolden(
      tester,
      const LpcCreditsScreen(),
      name: 'lpc_credits_screen.png',
    );
    final artifactDir = Directory('/opt/cursor/artifacts');
    if (artifactDir.existsSync()) {
      final src = File(
        'test/goldens/widgets/lpc_credits_screen.png',
      );
      if (src.existsSync()) {
        src.copySync('${artifactDir.path}/lpc_credits_screen.png');
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('LPC credits failed-link golden', (tester) async {
    lpcCreditUrlOpener = (_) async => false;
    bindA56View(tester);
    await ensureShellGoldenFonts();
    await tester.pumpWidget(
      MediaQuery(
        data: shellGoldenMedia,
        child: MaterialApp(
          home: LpcCreditsScreen(rowsForTest: kLpcCreditRows),
        ),
      ),
    );
    await tester.pump();
    final link = _firstCreditLink();
    expect(link, findsWidgets);
    await tester.tap(link.first);
    await tester.pump();
    await pumpGoldenFrames(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('${widgetGoldenRoot}/lpc_credits_failed_link.png'),
    );
    final artifactDir = Directory('/opt/cursor/artifacts');
    if (artifactDir.existsSync()) {
      final src = File('test/goldens/widgets/lpc_credits_failed_link.png');
      if (src.existsSync()) {
        src.copySync('${artifactDir.path}/lpc_credits_failed_link.png');
      }
    }
  });
}