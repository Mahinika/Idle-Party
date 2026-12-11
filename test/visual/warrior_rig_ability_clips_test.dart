import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/class_audit_coverage.dart';
import 'package:idle_party/models/class_ability.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/visual/hero_anim_state.dart';
import 'package:idle_party/visual/rig/rig_ability_clips.dart';
import 'package:idle_party/visual/rig/rig_sampler.dart';

void main() {
  test('warrior cast abilities use named rig poses not generic attack', () {
    for (final spec in [
      HeroSpecId.arms,
      HeroSpecId.fury,
      HeroSpecId.protection,
    ]) {
      for (final def in ClassAuditCoverage.spellsFor(spec)) {
        expect(
          ClassAuditCoverage.abilityAnimWired(def),
          isTrue,
          reason: '${ClassAuditCoverage.specLabel(spec)} · ${def.name}',
        );
        if (!def.runnerMayCast) continue;
        if (def.resolvedFireMode == AbilityFireMode.passive) continue;
        final clip = RigAbilityClips.forName(def.id.name);
        expect(clip, isNotNull, reason: def.id.name);
        expect(
          RigAbilityClips.holdFor(def.id.name),
          greaterThan(0),
          reason: def.id.name,
        );
      }
    }
  });

  test('new warrior clips differ from the default attack swing', () {
    const swing = HeroAnimPose(kind: HeroAnimKind.attack, frame: 0, progress: 0.45);
    for (final name in [
      'colossusSmash',
      'dieByTheSword',
      'armsCharge',
      'executeFury',
      'piercingHowl',
    ]) {
      final strike = HeroAnimPose(
        kind: HeroAnimKind.attack,
        frame: 0,
        progress: 0.45,
        abilityName: name,
      );
      final plain = RigSampler.sample(swing);
      final named = RigSampler.sample(strike, abilityName: name);
      expect(named.clip, name);
      expect(
        named.pose.angles['sword'] ?? 0,
        isNot(plain.pose.angles['sword'] ?? 0),
        reason: name,
      );
    }
  });
}