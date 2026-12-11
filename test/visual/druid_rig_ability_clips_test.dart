import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/class_audit_coverage.dart';
import 'package:idle_party/models/class_ability.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/visual/rig/rig_ability_clips.dart';

void main() {
  const druidSpecs = <HeroSpecId>[
    HeroSpecId.balance,
    HeroSpecId.feral,
    HeroSpecId.guardian,
    HeroSpecId.restorationDruid,
  ];

  test('castable druid spells use named rig clips (not generic fallback)', () {
    final wired = <String>[];
    for (final spec in druidSpecs) {
      for (final def in ClassAuditCoverage.spellsFor(spec)) {
        if (!def.runnerMayCast) continue;
        if (def.resolvedFireMode == AbilityFireMode.passive) continue;
        expect(
          ClassAuditCoverage.abilityAnimWired(def),
          isTrue,
          reason: '${def.name} (${def.id.name})',
        );
        final clip = RigAbilityClips.forName(def.id.name);
        expect(clip, isNotNull, reason: def.id.name);
        expect(clip!.name, def.id.name);
        expect(clip.length, greaterThan(0));
        wired.add(def.id.name);
      }
    }
    expect(wired.length, 40);
    expect(wired, contains('wrath'));
    expect(wired, contains('shred'));
    expect(wired, contains('mangleBear'));
    expect(wired, contains('rejuvenation'));
  });

  test('druid specs have no anim or vfx audit gaps', () {
    bool assetExists(String path) => true;
    final gaps = <String>[];
    for (final spec in druidSpecs) {
      gaps.addAll(ClassAuditCoverage.gapsForSpec(spec, assetExists: assetExists));
    }
    expect(gaps, isEmpty, reason: gaps.join('\n'));
  });
}