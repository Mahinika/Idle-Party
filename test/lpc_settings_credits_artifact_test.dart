import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/ui/kenney_button.dart';
import 'package:idle_party/ui/shell/settings_overlay.dart';
import 'package:idle_party/ui/theme.dart';

import 'shell_golden_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('settings ACCOUNT Credits button meets 48dp touch', (tester) async {
    final director = GameDirector.preview();
    addTearDown(director.dispose);
    bindA56View(tester);
    await ensureShellGoldenFonts();
    await tester.pumpWidget(
      MediaQuery(
        data: shellGoldenMedia,
        child: MaterialApp(
          theme: ThemeData(
            textTheme: TextTheme(bodyMedium: GameTheme.body()),
          ),
          home: Scaffold(
            body: SettingsOverlay(director: director, onClose: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('ACCOUNT'));
    await tester.pumpAndSettle();
    final credits = find.widgetWithText(GameButton, 'Credits');
    expect(credits, findsOneWidget);
    final size = tester.getSize(credits);
    expect(size.height, greaterThanOrEqualTo(GameTheme.primaryTouch));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/widgets/settings_account_credits_entry.png'),
    );
    final artifactDir = Directory('/opt/cursor/artifacts');
    if (artifactDir.existsSync()) {
      File('test/goldens/widgets/settings_account_credits_entry.png').copySync(
        '${artifactDir.path}/settings_account_credits_entry.png',
      );
    }
  });
}