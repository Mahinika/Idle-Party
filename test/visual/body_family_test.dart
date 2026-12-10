import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/models/hero.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/visual/body_family.dart';
import 'package:idle_party/visual/hero_anim_state.dart';
import 'package:idle_party/visual/rig/rig_ability_clips.dart';
import 'package:idle_party/visual/rig/rig_clips.dart';

void main() {
  test('gear affinity maps to body family', () {
    final warrior = PartyHero.starting(
      name: 'A',
      specId: HeroSpecId.protection,
      stats: PartyHero.startingStatsForSpec(HeroSpecId.protection),
    );
    expect(BodyFamilyCatalog.familyFor(warrior), BodyFamily.warrior);
    expect(
      BodyFamilyCatalog.assetFor(warrior, HeroAnimKind.idle),
      'assets/custom/char/warrior/human_m_body_idle.png',
    );
    expect(
      BodyFamilyCatalog.assetFor(warrior, HeroAnimKind.attack),
      'assets/custom/char/warrior/human_m_body_attack.png',
    );
  });

  test('every spec maps to the four LPC body families', () {
    const expected = <HeroSpecId, BodyFamily>{
      HeroSpecId.arms: BodyFamily.warrior,
      HeroSpecId.fury: BodyFamily.warrior,
      HeroSpecId.protection: BodyFamily.warrior,
      HeroSpecId.holyPaladin: BodyFamily.healer,
      HeroSpecId.protPaladin: BodyFamily.warrior,
      HeroSpecId.retribution: BodyFamily.warrior,
      HeroSpecId.beastMastery: BodyFamily.rogue,
      HeroSpecId.marksmanship: BodyFamily.rogue,
      HeroSpecId.survival: BodyFamily.rogue,
      HeroSpecId.assassination: BodyFamily.rogue,
      HeroSpecId.combat: BodyFamily.rogue,
      HeroSpecId.subtlety: BodyFamily.rogue,
      HeroSpecId.discipline: BodyFamily.healer,
      HeroSpecId.holyPriest: BodyFamily.healer,
      HeroSpecId.shadow: BodyFamily.healer,
      HeroSpecId.blood: BodyFamily.warrior,
      HeroSpecId.frostDk: BodyFamily.warrior,
      HeroSpecId.unholy: BodyFamily.warrior,
      HeroSpecId.elemental: BodyFamily.mage,
      HeroSpecId.enhancement: BodyFamily.warrior,
      HeroSpecId.restorationShaman: BodyFamily.healer,
      HeroSpecId.arcane: BodyFamily.mage,
      HeroSpecId.fire: BodyFamily.mage,
      HeroSpecId.frostMage: BodyFamily.mage,
      HeroSpecId.affliction: BodyFamily.mage,
      HeroSpecId.demonology: BodyFamily.mage,
      HeroSpecId.destruction: BodyFamily.mage,
      HeroSpecId.balance: BodyFamily.mage,
      HeroSpecId.feral: BodyFamily.rogue,
      HeroSpecId.guardian: BodyFamily.warrior,
      HeroSpecId.restorationDruid: BodyFamily.healer,
    };
    expect(expected.length, HeroSpecId.values.length);
    for (final specId in HeroSpecId.values) {
      final hero = PartyHero.starting(
        name: 'T',
        specId: specId,
        stats: PartyHero.startingStatsForSpec(specId),
      );
      expect(
        BodyFamilyCatalog.familyFor(hero),
        expected[specId],
        reason: specId.name,
      );
    }
  });

  test('shadow uses the priest body, not the mage body', () {
    final shadow = PartyHero.starting(
      name: 'S',
      specId: HeroSpecId.shadow,
      stats: PartyHero.startingStatsForSpec(HeroSpecId.shadow),
    );
    final disc = PartyHero.starting(
      name: 'D',
      specId: HeroSpecId.discipline,
      stats: PartyHero.startingStatsForSpec(HeroSpecId.discipline),
    );
    expect(BodyFamilyCatalog.familyFor(shadow), BodyFamily.healer);
    expect(
      BodyFamilyCatalog.familyFor(shadow),
      BodyFamilyCatalog.familyFor(disc),
    );
  });

  test('all families expose walk and attack clips', () {
    final mage = PartyHero.starting(
      name: 'M',
      specId: HeroSpecId.arcane,
      stats: PartyHero.startingStatsForSpec(HeroSpecId.arcane),
    );
    expect(BodyFamilyCatalog.familyFor(mage), BodyFamily.mage);
    expect(
      BodyFamilyCatalog.assetFor(mage, HeroAnimKind.walk),
      'assets/custom/char/mage/human_m_body_walk.png',
    );
    expect(
      BodyFamilyCatalog.assetFor(mage, HeroAnimKind.attack),
      'assets/custom/char/mage/human_m_body_attack.png',
    );
    expect(
      BodyFamilyCatalog.assetFor(mage, HeroAnimKind.cast),
      'assets/custom/char/mage/human_m_body_attack.png',
    );
    // No hit clip: idle + painter recoil. The walk stride read as a phantom
    // step every time a hero took damage.
    expect(
      BodyFamilyCatalog.assetFor(mage, HeroAnimKind.hit),
      'assets/custom/char/mage/human_m_body_idle.png',
    );
  });

  test('catalog lists unique asset paths that exist on disk', () {
    final paths = BodyFamilyCatalog.allAssetPaths;
    expect(paths, contains('assets/custom/char/warrior/body_idle.png'));
    expect(paths, contains('assets/custom/char/rogue/body_idle.png'));
    expect(paths, contains('assets/custom/char/healer/body_walk.png'));
    expect(paths, contains('assets/custom/char/mage/body_attack.png'));
    expect(paths, contains('assets/custom/char/warrior/body_tint_idle.png'));
    expect(paths, contains('assets/custom/char/rogue/body_tint_attack.png'));
    expect(
      paths,
      contains('assets/custom/char/warrior/nightelf_m_body_idle.png'),
    );
    expect(
      paths,
      contains('assets/custom/char/healer/nightelf_f_body_walk.png'),
    );
    expect(
      paths,
      contains('assets/custom/char/healer/nightelf_f_body_tint_attack.png'),
    );
    expect(paths.toSet().length, paths.length);
    expect(paths, isNot(contains('assets/custom/char/warrior/draenei_m_body_idle.png')));
    expect(paths, isNot(contains('assets/custom/char/warrior/bloodelf_f_body_idle.png')));
    expect(paths, isNot(contains('assets/custom/char/healer/forsaken_m_body_walk.png')));
    // 4 families × 3 anims × (body+tint) = 24
    // 9 painted races × 4 families × 2 sexes × 3 anims × 2 = 432
    // Starhorn, Ashborn, and Dawnsong keep their save ids and use the class body.
    expect(paths.length, 24 + 432);
    for (final path in paths) {
      expect(File(path).existsSync(), isTrue, reason: path);
    }
  });

  test(
    'Night Elf uses a family body clip for every kit',
    () {
      final warrior = PartyHero.starting(
        name: 'Aegis',
        specId: HeroSpecId.protection,
        race: HeroRace.nightElf,
      );
      expect(warrior.sex, HeroSex.male);
      expect(BodyFamilyCatalog.hasAuthoredRaceBody(warrior), isTrue);
      expect(
        BodyFamilyCatalog.assetFor(warrior, HeroAnimKind.idle),
        'assets/custom/char/warrior/nightelf_m_body_idle.png',
      );
      expect(
        BodyFamilyCatalog.tintMaskAssetFor(warrior, HeroAnimKind.walk),
        'assets/custom/char/warrior/nightelf_m_body_tint_walk.png',
      );

      final healer = PartyHero.starting(
        name: 'Vale',
        specId: HeroSpecId.discipline,
        race: HeroRace.nightElf,
      );
      expect(healer.sex, HeroSex.female);
      expect(
        BodyFamilyCatalog.assetFor(healer, HeroAnimKind.attack),
        'assets/custom/char/healer/nightelf_f_body_attack.png',
      );

      final mage = PartyHero.starting(
        name: 'Ember',
        specId: HeroSpecId.fire,
        race: HeroRace.nightElf,
      );
      expect(mage.sex, HeroSex.male);
      expect(BodyFamilyCatalog.hasAuthoredRaceBody(mage), isTrue);
      expect(
        BodyFamilyCatalog.assetFor(mage, HeroAnimKind.idle),
        'assets/custom/char/mage/nightelf_m_body_idle.png',
      );

      final rogue = PartyHero.starting(
        name: 'Shade',
        specId: HeroSpecId.combat,
        race: HeroRace.nightElf,
      );
      expect(
        BodyFamilyCatalog.assetFor(rogue, HeroAnimKind.walk),
        'assets/custom/char/rogue/nightelf_m_body_walk.png',
      );
    },
  );

  test('each family flinches, and the mage does not swing a sword', () {
    expect(RigAbilityClips.forName('hit'), same(RigClips.hit));
    expect(RigAbilityClips.hit.name, 'hit');
    for (final clip in [
      RigAbilityClips.hit,
      RigAbilityClips.hitRogue,
      RigAbilityClips.hitMage,
      RigAbilityClips.hitHealer,
    ]) {
      expect(clip.keys.first.bones, isEmpty);
      expect(clip.keys.last.bones, isEmpty);
      expect(clip.length, lessThan(0.4));
    }
    for (final key in RigAbilityClips.hitMage.keys) {
      expect(key.bones.containsKey('sword'), isFalse);
    }
    final duck = RigAbilityClips.hitRogue.keys[1];
    expect(duck.rootY, greaterThan(0));
    expect(duck.bones['thigh_l']!.abs(), lessThan(8));
    final hands = RigAbilityClips.hitHealer.keys[1];
    expect(hands.bones['upper_l']!.abs(), greaterThan(30));
    expect(hands.bones['torso']!.abs(), lessThan(12));
  });
}
