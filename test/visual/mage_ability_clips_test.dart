import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/class_audit_coverage.dart';
import 'package:idle_party/models/class_ability.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/models/spell_bolt_style.dart';
import 'package:idle_party/visual/rig/rig_ability_clips.dart';
import 'package:idle_party/visual/rig/rig_clips.dart';
import 'package:idle_party/visual/rig/rig_mage_ability_clips.dart';

void main() {
  test('every castable Arcane Fire Frost mage spell has a named rig clip', () {
    for (final name in RigMageAbilityClips.castAbilityNames) {
      expect(
        RigAbilityClips.forName(name),
        isNotNull,
        reason: 'missing clip for $name',
      );
    }
    for (final spec in [
      HeroSpecId.arcane,
      HeroSpecId.fire,
      HeroSpecId.frostMage,
    ]) {
      for (final def in ClassAuditCoverage.spellsFor(spec)) {
        if (!ClassAuditCoverage.abilityAnimWired(def)) continue;
        if (def.effect == AbilityEffectKind.passive) continue;
        if (!def.runnerMayCast) continue;
        expect(
          RigAbilityClips.forName(def.id.name),
          isNotNull,
          reason: '${def.id.name} (${def.name})',
        );
      }
    }
  });

  test('Arcane Barrage and Frostbolt use different cast poses', () {
    final barrage = RigAbilityClips.forName('arcaneBarrage')!;
    final frost = RigAbilityClips.forName('frostbolt')!;
    expect(identical(barrage, frost), isFalse);
    expect(identical(barrage, RigClips.cast), isFalse);
    expect(identical(frost, RigClips.cast), isFalse);

    final barragePeak = RigClips.sample(barrage, barrage.length * 0.5);
    final frostPeak = RigClips.sample(frost, frost.length * 0.45);
    expect(barragePeak.angles, isNot(equals(frostPeak.angles)));
    expect(
      barragePeak.angles['upper_l'],
      isNot(equals(frostPeak.angles['upper_l'])),
    );
  });

  test('Icy Veins has explicit frost cast VFX wiring', () {
    final def = ClassKits.defFor(AbilityId.icyVeins)!;
    expect(ClassAuditCoverage.abilityVfxWired(def), isTrue);
    expect(def.vfx?.boltStyle, SpellBoltStyle.frost);
  });

  test('mage clips never drive sword bones', () {
    for (final name in RigMageAbilityClips.castAbilityNames) {
      final clip = RigAbilityClips.forName(name)!;
      for (final key in clip.keys) {
        expect(key.bones.containsKey('sword'), isFalse, reason: name);
      }
    }
  });
}