import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/class_audit_coverage.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/visual/rig/rig_ability_clips.dart';
import 'package:idle_party/visual/rig/rig_clips.dart';

void main() {
  test('hunter specs use named rig clips, not generic cast or attack', () {
    const hunterSpecs = <HeroSpecId>[
      HeroSpecId.beastMastery,
      HeroSpecId.marksmanship,
      HeroSpecId.survival,
    ];
    final wired = <String>[];
    for (final spec in hunterSpecs) {
      for (final def in ClassAuditCoverage.spellsFor(spec)) {
        if (!def.runnerMayCast) continue;
        final clip = RigAbilityClips.forName(def.id.name);
        expect(clip, isNotNull, reason: '${def.id.name} missing clip');
        expect(
          clip!.name,
          def.id.name,
          reason: '${def.id.name} should own its clip name',
        );
        expect(
          clip,
          isNot(same(RigClips.cast)),
          reason: '${def.id.name} must not fall back to generic cast',
        );
        expect(
          clip,
          isNot(same(RigClips.attack)),
          reason: '${def.id.name} must not fall back to generic attack',
        );
        expect(
          clip,
          isNot(same(RigAbilityClips.hitMage)),
          reason: '${def.id.name} must not use hitMage recoil',
        );
        expect(
          clip,
          isNot(same(RigAbilityClips.hitRogue)),
          reason: '${def.id.name} must not use hitRogue recoil',
        );
        expect(ClassAuditCoverage.abilityAnimWired(def), isTrue);
        wired.add(def.id.name);
      }
    }
    expect(wired.length, 30);
    expect(wired.toSet().length, 30);
  });
}