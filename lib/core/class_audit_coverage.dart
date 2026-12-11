import 'dart:math';

import '../assets/custom_assets.dart';
import 'starter_gear.dart';
import '../models/class_ability.dart';
import '../models/hero.dart';
import '../models/hero_spec.dart';
import '../models/loot.dart';
import '../visual/body_family.dart';
import '../visual/equipment_visual_resolver.dart';
import '../visual/hero_anim_state.dart';
import '../visual/lpc/lpc_frame_catalog.dart';
import '../visual/owned_gear_assets.dart';
import '../visual/owned_gear_grips.dart';
import '../visual/rig/rig_ability_clips.dart';

/// Report-oriented kit audit helpers grouped by [HeroClassId].
///
/// Gaps are owned by the spec's class (Arms → Warrior, Arcane → Mage). The
/// fight/doll [BodyFamily] is a separate reuse column — not class ownership.
abstract final class ClassAuditCoverage {
  static const List<HeroClassId> classOrder = HeroClassId.values;

  static String auditClassLabel(HeroClassId id) => switch (id) {
    HeroClassId.deathKnight => 'Death Knight',
    _ => HeroSpecs.classLabel(id),
  };

  /// Shared art body for fights/GEAR doll ([BodyFamilyCatalog.familyFor]).
  static String sharedBodyLabel(HeroSpecId specId) {
    if (CustomAssets.hasUniqueHeroSprite(specId)) {
      return 'form sprite';
    }
    final family = BodyFamilyCatalog.familyFor(_sampleHero(specId));
    return '${family.name} body';
  }

  static Iterable<HeroSpecDef> specsForClass(HeroClassId classId) =>
      HeroSpecs.all.where((d) => d.classId == classId);
  /// Player-facing WotLK spec name for gap lines (`Arms · Mortal Strike · …`).
  static String specLabel(HeroSpecId id) => switch (id) {
    HeroSpecId.arms => 'Arms',
    HeroSpecId.fury => 'Fury',
    HeroSpecId.protection => 'Protection',
    HeroSpecId.holyPaladin => 'Holy Paladin',
    HeroSpecId.protPaladin => 'Protection Paladin',
    HeroSpecId.retribution => 'Retribution',
    HeroSpecId.beastMastery => 'Beast Mastery',
    HeroSpecId.marksmanship => 'Marksmanship',
    HeroSpecId.survival => 'Survival',
    HeroSpecId.assassination => 'Assassination',
    HeroSpecId.combat => 'Combat',
    HeroSpecId.subtlety => 'Subtlety',
    HeroSpecId.discipline => 'Discipline',
    HeroSpecId.holyPriest => 'Holy Priest',
    HeroSpecId.shadow => 'Shadow',
    HeroSpecId.blood => 'Blood',
    HeroSpecId.frostDk => 'Frost',
    HeroSpecId.unholy => 'Unholy',
    HeroSpecId.elemental => 'Elemental',
    HeroSpecId.enhancement => 'Enhancement',
    HeroSpecId.restorationShaman => 'Restoration',
    HeroSpecId.arcane => 'Arcane',
    HeroSpecId.fire => 'Fire',
    HeroSpecId.frostMage => 'Frost Mage',
    HeroSpecId.affliction => 'Affliction',
    HeroSpecId.demonology => 'Demonology',
    HeroSpecId.destruction => 'Destruction',
    HeroSpecId.balance => 'Balance',
    HeroSpecId.feral => 'Feral',
    HeroSpecId.guardian => 'Guardian',
    HeroSpecId.restorationDruid => 'Restoration Druid',
  };

  static List<ClassAbilityDef> spellsFor(HeroSpecId specId) =>
      ClassKits.forSpec(specId);

  /// One inventory row: class | spec | shared body | spell list.
  static String spellSummaryRow(HeroSpecId specId) {
    final def = HeroSpecs.def(specId);
    final names = spellsFor(specId).map((d) => d.name).join(', ');
    return '${auditClassLabel(def.classId)} | ${specLabel(specId)} | '
        '${sharedBodyLabel(specId)} | spells: $names';
  }

  /// Report lines grouped by the ten classes.
  static List<String> inventoryByClass() {
    final lines = <String>[];
    for (final classId in classOrder) {
      lines.add('-- ${auditClassLabel(classId)} --');
      for (final spec in specsForClass(classId)) {
        lines.add(spellSummaryRow(spec.id));
      }
    }
    return lines;
  }

  static List<String> gapsForClass(
    HeroClassId classId, {
    required bool Function(String assetPath) assetExists,
  }) {
    final out = <String>[];
    for (final spec in specsForClass(classId)) {
      out.addAll(gapsForSpec(spec.id, assetExists: assetExists));
    }
    return out;
  }

  /// Castable kit rows that should show a named rig pose or an LPC cast stem.
  static bool abilityAnimWired(HeroSpecId specId, ClassAbilityDef def) {
    if (!def.runnerMayCast) return true;
    if (def.resolvedFireMode == AbilityFireMode.passive) return true;

    if (CustomAssets.hasUniqueHeroSprite(specId)) {
      // Persistent forms paint a dedicated sprite; cast uses the form clip stack.
      return true;
    }

    final hero = _sampleHero(specId);
    final family = BodyFamilyCatalog.familyFor(hero);
    if (LpcFrameCatalog.hasCastClip(family)) {
      return true;
    }

    return RigAbilityClips.forName(def.id.name) != null;
  }

  /// True when the def carries explicit combat/VFX wiring (not coeff-only generic).
  static bool abilityVfxWired(ClassAbilityDef def) {
    if (def.effect == AbilityEffectKind.passive) return true;
    if (def.customId != AbilityCustomId.none) return true;
    if (def.summonCount > 0) return true;
    if (def.vfx != null) return true;
    if (def.boltStyle != null) return true;
    return false;
  }

  /// Starter weapon/OH paths + form silhouette for the spec's combat body.
  static List<String> bodyAssetGaps(
    HeroSpecId specId, {
    required bool Function(String assetPath) assetExists,
  }) {
    final label = specLabel(specId);
    final gaps = <String>[];

    if (CustomAssets.hasUniqueHeroSprite(specId)) {
      final path = CustomAssets.heroForSpec(specId);
      if (!assetExists(path)) {
        gaps.add('$label · body · silhouette missing');
      }
      return gaps;
    }

    final hero = _sampleHero(specId);
    final family = BodyFamilyCatalog.familyFor(hero);
    final bodyPath = BodyFamilyCatalog.assetFor(hero, HeroAnimKind.idle);
    if (!assetExists(bodyPath)) {
      gaps.add('$label · body · silhouette missing');
    }

    final kit = StarterGear.forSpec(specId);
    for (final item in kit.values) {
      if (item.slot != EquipmentSlot.weapon &&
          item.slot != EquipmentSlot.offHand &&
          item.slot != EquipmentSlot.ranged) {
        continue;
      }
      final visualSetId = item.visualSetId;
      if (visualSetId == null || visualSetId.isEmpty) {
        gaps.add('$label · ${item.name} · weapon missing');
        continue;
      }
      final gripKey = OwnedGearAssets.silhouetteId(visualSetId);
      if (!OwnedGearGrips.byVisualSetId.containsKey(gripKey)) {
        gaps.add('$label · ${item.name} · grip missing');
      }
      final overlay = OwnedGearAssets.pathFor(
        visualSetId: visualSetId,
        family: family,
        anim: HeroAnimKind.idle,
        armorType: item.armorType,
        heroClass: HeroSpecs.def(specId).classId,
      );
      if (overlay == null || !assetExists(overlay)) {
        gaps.add('$label · ${item.name} · weapon missing');
      }
    }

    return gaps;
  }

  static List<String> gapsForSpec(
    HeroSpecId specId, {
    required bool Function(String assetPath) assetExists,
  }) {
    final label = specLabel(specId);
    final gaps = <String>[];

    for (final def in spellsFor(specId)) {
      if (!abilityAnimWired(specId, def)) {
        gaps.add('$label · ${def.name} · Anim missing');
      }
      if (!abilityVfxWired(def)) {
        gaps.add('$label · ${def.name} · VFX missing');
      }
    }

    gaps.addAll(bodyAssetGaps(specId, assetExists: assetExists));
    return gaps;
  }

  static List<String> allGaps({
    required bool Function(String assetPath) assetExists,
  }) {
    final out = <String>[];
    for (final def in HeroSpecs.all) {
      out.addAll(gapsForSpec(def.id, assetExists: assetExists));
    }
    return out;
  }

  static PartyHero _sampleHero(HeroSpecId specId) {
    final starter = StarterGear.forSpec(specId);
    final stamped = <EquipmentSlot, EquipmentItem>{};
    for (final entry in starter.entries) {
      stamped[entry.key] = EquipmentVisualResolver.stampLook(
        entry.value,
        Random(EquipmentVisualResolver.stableSeed(entry.value.id)),
      );
    }
    return PartyHero.starting(
      name: HeroSpecs.def(specId).defaultName,
      specId: specId,
      level: 15,
      equipped: stamped,
    );
  }
}