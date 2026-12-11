import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/class_audit_coverage.dart';
import 'package:idle_party/models/class_ability.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/visual/rig/rig_ability_clips.dart';
import 'package:idle_party/visual/rig/rig_clips.dart';

const _dkSpecs = [
  HeroSpecId.blood,
  HeroSpecId.frostDk,
  HeroSpecId.unholy,
];

void main() {
  test('every castable Death Knight spell uses a dk-owned rig clip', () {
    final wired = <String>[];
    for (final specId in _dkSpecs) {
      for (final def in ClassKits.forSpec(specId)) {
        if (!def.runnerMayCast) continue;
        if (def.resolvedFireMode == AbilityFireMode.passive) continue;
        expect(
          ClassAuditCoverage.abilityAnimWired(def),
          isTrue,
          reason: def.id.name,
        );
        final clip = RigAbilityClips.forName(def.id.name);
        expect(clip, isNotNull, reason: def.id.name);
        expect(
          clip!.name.startsWith('dk'),
          isTrue,
          reason: '${def.id.name} must not fall back to warrior/generic clips',
        );
        expect(clip, isNot(same(RigClips.attack)));
        expect(clip, isNot(same(RigClips.cast)));
        wired.add(def.id.name);
      }
    }
    expect(wired.length, 30);
  });

  test('death knight pose families are distinct from warrior devastate', () {
    expect(
      RigAbilityClips.forName('deathStrike'),
      isNot(same(RigAbilityClips.devastate)),
    );
    expect(RigAbilityClips.forName('deathStrike')!.name, 'dkMeleeSwing');
  });
}