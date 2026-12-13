@Tags(['artifact'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../tool/port/golden_combat.dart';
import '../tool/port/port_json.dart';

/// Godot port: writes golden combat traces to `build/port/golden/combat/`.
///
/// ```
/// flutter test test/port_golden_combat_artifacts_test.dart
/// ```
///
/// Each scenario runs twice in this process and must match byte for byte
/// before it is written. A failure here means the Dart side itself is not
/// repeatable, and the Godot comparison would be meaningless for it.
/// Tagged `artifact`, so default CI and the fast tier skip it.
/// See docs/PORT_GODOT.md.
void main() {
  for (final s in goldenCombatScenarios) {
    test('golden combat ${s.name} repeats exactly', () {
      final a = encodePortJson(runGoldenCombat(s));
      final b = encodePortJson(runGoldenCombat(s));
      expect(a == b, isTrue, reason: '${s.name}: two runs differ');
      final file = writePortJson(
        'golden/combat/${s.name}.json',
        runGoldenCombat(s),
      );
      expect(file.existsSync(), isTrue);
    }, timeout: const Timeout(Duration(minutes: 10)));
  }
}
