import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/ui/game_theme.dart';
import 'package:idle_party/ui/idle_palette.dart';

void main() {
  test('Dart palette matches tool/idle_palette.py, in order', () {
    final src = File('tool/idle_palette.py').readAsStringSync();
    final hexes = RegExp(
      r'\("[a-z]+", "#([0-9a-f]{6})"\)',
    ).allMatches(src).map((m) => m.group(1)!.toUpperCase()).toList();
    final dart = [
      for (final c in IdlePalette.all)
        (c.toARGB32() & 0xFFFFFF)
            .toRadixString(16)
            .padLeft(6, '0')
            .toUpperCase(),
    ];
    expect(hexes.length, inInclusiveRange(20, 30));
    expect(dart, hexes);
  });

  test('palette has no duplicate colours', () {
    expect(IdlePalette.all.toSet().length, IdlePalette.all.length);
  });

  test('zone ramps get lighter step by step', () {
    for (final ramp in [
      IdlePalette.lavaRed,
      IdlePalette.cryptGreen,
      IdlePalette.caveBlue,
    ]) {
      for (var i = 1; i < ramp.length; i++) {
        expect(
          ramp[i].computeLuminance(),
          greaterThan(ramp[i - 1].computeLuminance()),
        );
      }
    }
  });

  test('button faces use palette colours', () {
    for (final c in [
      GameTheme.buttonBrownTop,
      GameTheme.buttonGreyTop,
      GameTheme.buttonRedTop,
      GameTheme.buyGoldTop,
      GameTheme.chunkyStoneTop,
    ]) {
      expect(IdlePalette.all, contains(c));
    }
  });
}
