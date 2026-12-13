@Tags(['artifact'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/port/export_balance.dart';
import '../tool/port/port_json.dart';

/// Godot port: writes the balance export to `build/port/balance/`.
///
/// ```
/// flutter test test/port_export_balance_artifacts_test.dart
/// flutter test test/port_export_balance_artifacts_test.dart --dart-define=PORT_OUT=/tmp/port
/// ```
///
/// Tagged `artifact`, so default CI and the fast tier skip it.
/// See docs/PORT_GODOT.md.
void main() {
  test('balance export is stable and complete', () {
    // Two builds in one process must encode byte for byte the same.
    final a = encodePortJson(buildBalanceExport());
    final b = encodePortJson(buildBalanceExport());
    expect(a, b, reason: 'balance export is not deterministic');

    final paths = writeBalanceExport();
    expect(paths, hasLength(10));
    for (final p in paths) {
      final json = jsonDecode(File(p).readAsStringSync()) as Map;
      expect(json['formatVersion'], portFormatVersion, reason: p);
      expect(json['data'], isNotNull, reason: p);
    }

    final specs = _data('specs.json') as List;
    expect(specs, hasLength(31), reason: '10 classes, 31 specs');
    final abilities = _data('abilities.json') as List;
    expect(abilities, isNotEmpty);
    final dungeons = _data('dungeons.json') as List;
    final hash = (_data('dart_hash.json') as Map)['dungeonIds'] as Map;
    expect(hash.keys.toSet(), {for (final d in dungeons) (d as Map)['id']});
  }, timeout: const Timeout(Duration(minutes: 10)));
}

Object? _data(String name) {
  final file = File('$portOutRoot/balance/$name');
  return (jsonDecode(file.readAsStringSync()) as Map)['data'];
}
