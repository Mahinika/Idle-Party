import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/class_audit_coverage.dart';
import 'package:idle_party/models/class_ability.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/visual/rig/rig_ability_clips.dart';

void main() {
  test('every castable Holy Prot and Ret paladin spell has a named rig clip', () {
  const specs = [
    HeroSpecId.holyPaladin,
    HeroSpecId.protPaladin,
    HeroSpecId.retribution,
  ];
  final missing = <String>[];
  for (final specId in specs) {
    for (final def in ClassAuditCoverage.spellsFor(specId)) {
      if (!def.runnerMayCast) continue;
      if (def.resolvedFireMode == AbilityFireMode.passive) continue;
      if (!ClassAuditCoverage.abilityAnimWired(def)) {
        missing.add('${ClassAuditCoverage.specLabel(specId)} · ${def.name}');
      }
      expect(
        RigAbilityClips.forName(def.id.name)?.name,
        def.id.name,
        reason: def.id.name,
      );
    }
  }
  expect(missing, isEmpty);
  });
}