import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/class_audit_coverage.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/visual/rig/rig_ability_clips.dart';

const _shamanSpecs = [
  HeroSpecId.elemental,
  HeroSpecId.enhancement,
  HeroSpecId.restorationShaman,
];

/// Shared registry fallbacks from the non-Warrior audit branch — not valid poses.
const _genericFallbacks = {
  RigAbilityClips.hitMage,
  RigAbilityClips.hitRogue,
  RigAbilityClips.hitHealer,
};

void main() {
  test('every castable Shaman spell has a dedicated named rig clip', () {
    final wired = <String>[];
    for (final spec in _shamanSpecs) {
      for (final def in ClassAuditCoverage.spellsFor(spec)) {
        if (!def.runnerMayCast) continue;
        final clip = RigAbilityClips.forName(def.id.name);
        expect(clip, isNotNull, reason: '${def.name} (${def.id.name})');
        expect(
          clip!.name,
          def.id.name,
          reason: '${def.name} must not alias a generic hit/cast clip',
        );
        expect(
          _genericFallbacks,
          isNot(contains(clip)),
          reason: '${def.name} still uses a shared body fallback',
        );
        expect(ClassAuditCoverage.abilityAnimWired(def), isTrue);
        expect(
          ClassAuditCoverage.abilityVfxWired(def),
          isTrue,
          reason: '${def.name} VFX',
        );
        wired.add(def.id.name);
      }
    }
    expect(wired.length, 30);
    expect(wired.toSet().length, 30);
  });

  test('lightning bolt and stormstrike poses differ', () {
    final bolt = RigAbilityClips.forName('lightningBolt');
    final storm = RigAbilityClips.forName('stormstrike');
    expect(bolt, isNot(same(storm)));
    expect(bolt!.keys[1].bones['upper_r'], isNot(storm!.keys[1].bones['upper_r']));
  });
}