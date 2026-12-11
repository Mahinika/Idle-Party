import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/class_audit_coverage.dart';
import 'package:idle_party/models/class_ability.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/visual/rig/rig_ability_clips.dart';

const _priestSpecs = <HeroSpecId>[
  HeroSpecId.discipline,
  HeroSpecId.holyPriest,
  HeroSpecId.shadow,
];

void main() {
  test('discipline holy priest and shadow specs are priest-owned', () {
    for (final spec in _priestSpecs) {
      expect(HeroSpecs.def(spec).classId, HeroClassId.priest);
    }
    expect(ClassAuditCoverage.sharedBodyLabel(HeroSpecId.shadow), 'healer body');
  });

  test('castable priest kit spells have named rig clips', () {
    for (final spec in _priestSpecs) {
      for (final def in ClassKits.forSpec(spec)) {
        if (!def.runnerMayCast) continue;
        expect(
          ClassAuditCoverage.abilityAnimWired(def),
          isTrue,
          reason: '${ClassAuditCoverage.specLabel(spec)} · ${def.name}',
        );
        expect(
          RigAbilityClips.forName(def.id.name),
          isNotNull,
          reason: def.id.name,
        );
      }
    }
  });

  test('shadow priest uses priest cast stems not the mage flinch clip', () {
    final castable = ClassKits.forSpec(HeroSpecId.shadow).where((d) => d.runnerMayCast);
    for (final def in castable) {
      final clip = RigAbilityClips.forName(def.id.name)!;
      expect(clip.name, isNot('hitMage'), reason: def.name);
      expect(clip.name, startsWith('priest'), reason: def.name);
    }
  });
}