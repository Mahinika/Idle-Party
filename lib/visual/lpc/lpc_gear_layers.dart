import '../../models/hero.dart';
import '../../models/loot.dart';

/// Which LPC layer variants a warrior wears, slot by slot.
///
/// Each equipped slot picks a look from its material (cloth, leather, mail,
/// plate) and rarity, so taking a piece on or off changes the fight sprite.
/// Variant ids are the keys of `VARIANTS` in tool/lpc_layers/export.py.
abstract final class LpcGearLayers {
  static ArmorType _material(EquipmentItem item) =>
      item.armorType ?? ArmorType.plate;

  static bool _epic(EquipmentItem item) =>
      item.rarity.index >= LootRarity.epic.index;

  static bool _rare(EquipmentItem item) =>
      item.rarity.index >= LootRarity.rare.index;

  static List<String> variantsFor(PartyHero hero) {
    final out = <String>['body', 'head', 'beard', 'shirt'];

    final legs = hero.itemIn(EquipmentSlot.legs);
    out.add(switch (legs == null ? null : _material(legs)) {
      null || ArmorType.cloth => 'legs_cloth',
      ArmorType.leather => 'legs_leather',
      ArmorType.mail => 'legs_metal_dull',
      ArmorType.plate => 'legs_metal',
    });

    final boots = hero.itemIn(EquipmentSlot.boots);
    out.add(switch (boots == null ? null : _material(boots)) {
      null => 'shoes',
      ArmorType.cloth || ArmorType.leather || ArmorType.mail => 'boots_low',
      ArmorType.plate => 'boots_plate',
    });

    final chest = hero.itemIn(EquipmentSlot.chest);
    if (chest != null) {
      out.add(switch (_material(chest)) {
        ArmorType.cloth => 'chest_tabard',
        ArmorType.leather => 'chest_leather',
        ArmorType.mail => 'chest_mail',
        ArmorType.plate => 'chest_metal',
      });
    }

    final arms =
        hero.itemIn(EquipmentSlot.wrist) ?? hero.itemIn(EquipmentSlot.hands);
    if (arms != null) {
      out.add(switch (_material(arms)) {
        ArmorType.cloth || ArmorType.leather => 'bracers_leather',
        ArmorType.mail || ArmorType.plate => 'bracers_metal',
      });
    }

    final shoulder = hero.itemIn(EquipmentSlot.shoulder);
    if (shoulder != null) {
      final m = _material(shoulder);
      if (m == ArmorType.mail || m == ArmorType.plate) {
        out.add(_epic(shoulder) ? 'pauldrons_gold' : 'pauldrons_metal');
      }
    }

    final head = hero.itemIn(EquipmentSlot.head);
    if (head == null) {
      out.add('hair');
    } else {
      switch (_material(head)) {
        case ArmorType.cloth:
          out.add('helm_hood');
        case ArmorType.leather:
          out.addAll(['hair', 'helm_norman']);
        case ArmorType.mail:
          out.addAll(['hair', 'helm_nasal']);
        case ArmorType.plate:
          out.add(_epic(head) ? 'helm_spangen' : 'helm_maximus');
          if (_epic(head)) out.add('hair');
      }
    }

    final cloak = hero.itemIn(EquipmentSlot.cloak);
    if (cloak != null) {
      out.add('cape');
      if (_epic(cloak)) out.add('cape_trim');
    }

    final weapon =
        hero.itemIn(EquipmentSlot.weapon) ?? hero.itemIn(EquipmentSlot.ranged);
    if (weapon != null) {
      // Only the arming sword has every clip under a free licence today.
      out.add(
        weapon.rarity == LootRarity.legendary
            ? 'sword_gold'
            : _rare(weapon)
            ? 'sword_steel'
            : 'sword_iron',
      );
    }

    final off = hero.itemIn(EquipmentSlot.offHand);
    if (off != null && off.offHandKind == OffHandKind.shield) {
      out.add(_rare(off) ? 'shield_paint' : 'shield_wood');
    }
    return out;
  }

  /// Block and parry use the armed clips when a sword or shield is drawn.
  static bool armed(List<String> variants) => variants.any(
    (v) => v.startsWith('sword_') || v.startsWith('shield_'),
  );

  /// Clip stem in the layer manifest for a painter stem.
  static String manifestStem(String stem, {required bool armed}) {
    if (!armed && (stem == 'block' || stem == 'parry')) return '${stem}_unarmed';
    return stem;
  }
}
