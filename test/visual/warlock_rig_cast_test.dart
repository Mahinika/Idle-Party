import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/class_audit_coverage.dart';
import 'package:idle_party/models/class_ability.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/visual/rig/rig_ability_clips.dart';
import 'package:idle_party/visual/rig/rig_clips.dart';

void main() {
  const warlockSpecs = [
    HeroSpecId.affliction,
    HeroSpecId.demonology,
    HeroSpecId.destruction,
  ];

  test('warlock castables use owned rig clips not generic cast', () {
    final wired = <String>[];
    for (final specId in warlockSpecs) {
      for (final def in ClassKits.forSpec(specId)) {
        if (!def.runnerMayCast) continue;
        final clip = RigAbilityClips.forName(def.id.name);
        expect(clip, isNotNull, reason: '${def.id.name} (${def.name})');
        expect(clip!.name, def.id.name);
        expect(clip.name, isNot('cast'));
        expect(identical(clip, RigClips.cast), isFalse);
        wired.add(def.id.name);
      }
    }
    expect(wired.length, 30);
    expect(wired, contains('chaosBolt'));
    expect(wired, contains('callDreadstalkers'));
  });

  test('warlock kit has no class-audit anim or vfx gaps', () {
    for (final specId in warlockSpecs) {
      final gaps = ClassAuditCoverage.gapsForSpec(
        specId,
        assetExists: (_) => true,
      );
      expect(gaps, isEmpty, reason: '${specId.name}: $gaps');
    }
  });
}