import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/spatial/combat_floater_layout.dart';
import 'package:idle_party/ui/new_game_party_picker.dart';
import 'package:idle_party/ui/theme.dart';

import 'shell_golden_harness.dart';

void main() {
  setUpAll(() async => ensureShellGoldenFonts());

  for (final scale in [1.0, GameTheme.typeScaleMax]) {
    testWidgets('NEW PARTY picker fits 360x640 without overflow @$scale', (
      t,
    ) async {
      t.view.physicalSize = const Size(360, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpWidget(
        MaterialApp(
          home: NewGamePartyPicker(
            onConfirm: (specs, name, races, {sexes}) async {},
            onBack: () {},
          ),
        ),
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(t.takeException(), isNull);
      expect(find.textContaining('Pick your'), findsOneWidget);
    });
  }

  test('gutter label text keeps its pre-zoom size', () {
    // 360 px wide view: 20 columns -> 18 px tile.
    expect(
      CombatFloaterLayout.gutterTextTile(tile: 22.5, viewWidthPx: 360),
      18,
    );
    expect(CombatFloaterLayout.gutterTextTile(tile: 15, viewWidthPx: 360), 15);
  });
}
