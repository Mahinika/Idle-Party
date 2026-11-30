import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// VT323 draws "~" as a tiny raised mark, so "~1" reads as "ⁿ1" on a phone
/// (1.16 polish C1). Player copy says "about" instead.
void main() {
  test('no "~" inside string literals in lib/', () {
    final quoted = RegExp(r"'[^'\n]*~[^'\n]*'");
    final hits = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      // Historical patch notes stay as written; the AdMob id is not copy.
      if (f.path.endsWith('changelog.dart') ||
          f.path.endsWith('ad_config.dart')) {
        continue;
      }
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (line.trimLeft().startsWith('//')) continue;
        for (final m in quoted.allMatches(line)) {
          if (m.group(0)!.contains('~/')) continue;
          hits.add('${f.path}:${i + 1}: ${m.group(0)}');
        }
      }
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });
}
