import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Snapped art must stay on the palette. Runs the Python checker, so it is
/// skipped where python3 or Pillow is missing.
void main() {
  test('palette-snapped zones stay on the palette', () async {
    final r = await Process.run('python3', [
      'tool/palette_snap.py',
      '--check',
      '--zones',
      'sandy',
      'dead',
      'hell',
      'crystal',
    ]);
    if (r.exitCode == 127 || '${r.stderr}'.contains('No module named')) {
      markTestSkipped('python3 / Pillow not available');
      return;
    }
    expect(r.exitCode, 0, reason: '${r.stdout}${r.stderr}');
  });
}
