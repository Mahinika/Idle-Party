import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/models/class_ability.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/visual/hero_anim_state.dart';
import 'package:idle_party/visual/rig/rig_ability_clips.dart';
import 'package:idle_party/visual/rig/rig_sampler.dart';

void main() {
  test('rogue cast abilities resolve to owned rig clips, not generic cast', () {
  const specs = [
    HeroSpecId.assassination,
    HeroSpecId.combat,
    HeroSpecId.subtlety,
  ];
  final wired = <String>[];
  for (final spec in specs) {
    for (final def in ClassKits.forSpec(spec)) {
      if (!def.runnerMayCast) continue;
      expect(
        def.resolvedFireMode,
        isNot(AbilityFireMode.passive),
        reason: def.id.name,
      );
      final clip = RigAbilityClips.forName(def.id.name);
      expect(clip, isNotNull, reason: '${def.id.name} missing RigAbilityClips');
      expect(
        clip!.name,
        isNot('cast'),
        reason: '${def.id.name} still uses generic cast stem',
      );
      expect(
        clip.name,
        isNot('hitRogue'),
        reason: '${def.id.name} must not share the hit recoil clip',
      );
      wired.add(def.id.name);

      final sample = RigSampler.sample(
        HeroAnimPose(
          kind: HeroAnimKind.cast,
          frame: 0,
          progress: 0.35,
          abilityName: def.id.name,
        ),
        abilityName: def.id.name,
      );
      expect(sample.clip, clip.name);
    }
  }
  expect(wired, containsAll(['mutilate', 'killingSpree', 'shadowDance']));
  expect(wired.length, 28);
  });
}