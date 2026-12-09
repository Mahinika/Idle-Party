import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/lpc_parts_credits.dart';
import 'package:idle_party/ui/shell/lpc_credits_screen.dart';
import 'package:idle_party/ui/theme.dart';

import 'shell_golden_harness.dart';
import 'widget_golden.dart';

Finder _firstCreditLink() =>
    find.byWidgetPredicate(
      (w) =>
          w is InkWell &&
          w.child is Text &&
          (w.child! as Text).data?.startsWith('https://') == true,
    );

Finder _creditRowFinder() => find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey &&
      (w.key! as ValueKey<dynamic>).value.toString().startsWith(
        'lpc_credit_row_',
      ),
);

int _shippedPartCsvRows() {
  final lines = File('assets/credits/lpc_parts_credits.csv')
      .readAsLinesSync()
      .where((l) => l.trim().isNotEmpty)
      .toList();
  expect(lines.first.startsWith('part,'), isTrue);
  return lines.length - 1;
}

Future<void> _pumpUntilCreditsLoaded(
  WidgetTester tester,
  int expectedRows, {
  int maxFrames = 80,
}) async {
  final loadedKey = LpcCreditsScreen.loadedListKey(expectedRows);
  for (var i = 0; i < maxFrames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    if (find.byKey(loadedKey).evaluate().isNotEmpty) return;
  }
  fail('Expected credits list with $expectedRows rows');
}

late List<LpcCreditPartRow> kLpcCreditRows;
late int kShippedPartRows;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    kShippedPartRows = _shippedPartCsvRows();
    kLpcCreditRows = await LpcPartsCredits.load();
    expect(kLpcCreditRows.length, kShippedPartRows);
  });

  tearDown(() {
    resetLpcCreditUrlOpenerForTest();
    LpcPartsCredits.resetCacheForTest();
  });

  test('lpc_parts_credits.csv lists every shipped part', () {
    final csv = File('assets/credits/lpc_parts_credits.csv');
    expect(csv.existsSync(), isTrue);
    expect(kShippedPartRows, greaterThanOrEqualTo(18));
    for (final row in kLpcCreditRows) {
      // OGA-BY for most parts; the mage staff is CC0. No share-alike.
      expect(
        const {'OGA-BY 3.0', 'CC-BY 3.0', 'CC-BY 4.0', 'CC0 1.0'},
        contains(row.licence),
      );
      expect(row.link, startsWith('https://'));
    }
  });

  testWidgets('system back closes LPC credits screen', (tester) async {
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
                  onPressed: () => LpcCreditsScreen.open(
                    ctx,
                    rowsForTest: kLpcCreditRows,
                  ),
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
    await _pumpUntilCreditsLoaded(tester, kShippedPartRows);
    final popped = await tester.binding.handlePopRoute();
    expect(popped, isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(LpcCreditsScreen), findsNothing);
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
    await _pumpUntilCreditsLoaded(tester, kShippedPartRows);
    expect(
      find.byKey(LpcCreditsScreen.loadedListKey(kShippedPartRows)),
      findsOneWidget,
    );
    expect(_creditRowFinder(), findsAtLeastNWidgets(3));
    expect(find.text('BACK'), findsOneWidget);
    await tester.tap(find.text('BACK'));
    await tester.pumpAndSettle();
    expect(find.byType(LpcCreditsScreen), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('LPC credits async asset load renders every CSV row', (
    tester,
  ) async {
    bindA56View(tester);
    await ensureShellGoldenFonts();
    await tester.pumpWidget(
      MediaQuery(
        data: shellGoldenMedia,
        child: const MaterialApp(home: LpcCreditsScreen()),
      ),
    );
    await tester.pump();
    await tester.runAsync(LpcPartsCredits.load);
    await _pumpUntilCreditsLoaded(tester, kShippedPartRows);
    expect(
      find.byKey(LpcCreditsScreen.loadedListKey(kShippedPartRows)),
      findsOneWidget,
    );
    expect(_creditRowFinder(), findsAtLeastNWidgets(3));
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
    bindA56View(tester);
    await ensureShellGoldenFonts();
    await tester.pumpWidget(
      MediaQuery(
        data: shellGoldenMedia,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            textTheme: TextTheme(bodyMedium: GameTheme.body()),
          ),
          home: const Scaffold(
            backgroundColor: GameTheme.ink,
            body: LpcCreditsScreen(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(LpcPartsCredits.load);
    await _pumpUntilCreditsLoaded(tester, kShippedPartRows);
    await pumpGoldenFrames(tester);
    expect(
      find.byKey(LpcCreditsScreen.loadedListKey(kShippedPartRows)),
      findsOneWidget,
    );
    expect(_creditRowFinder(), findsAtLeastNWidgets(3));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('${widgetGoldenRoot}/lpc_credits_screen.png'),
    );
    final artifactDir = Directory('/opt/cursor/artifacts');
    if (artifactDir.existsSync()) {
      final src = File('test/goldens/widgets/lpc_credits_screen.png');
      if (src.existsSync()) {
        src.copySync('${artifactDir.path}/lpc_credits_screen.png');
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('LPC credits scrolled bottom golden', (tester) async {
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
    final list = find.byType(Scrollable).first;
    await tester.drag(list, const Offset(0, -1200));
    await tester.pump();
    await pumpGoldenFrames(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('${widgetGoldenRoot}/lpc_credits_screen_bottom.png'),
    );
    final artifactDir = Directory('/opt/cursor/artifacts');
    if (artifactDir.existsSync()) {
      File('test/goldens/widgets/lpc_credits_screen_bottom.png').copySync(
        '${artifactDir.path}/lpc_credits_screen_bottom.png',
      );
    }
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