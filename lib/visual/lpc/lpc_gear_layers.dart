import '../../models/hero.dart';
import '../../models/loot.dart';
import '../body_family.dart';

/// Which LPC layer variants a hero wears, slot by slot.
///
/// Each equipped slot picks a look from its material (cloth, leather, mail,
/// plate) and rarity, so taking a piece on or off changes the fight sprite.
/// Variant ids are the keys of `VARIANTS` in tool/lpc_layers/export.py
/// (warrior) and of `variants` in `tool/lpc_layers/family_<name>.py`.
abstract final class LpcGearLayers {
  static ArmorType _material(EquipmentItem item) =>
      item.armorType ?? ArmorType.plate;

  static bool _epic(EquipmentItem item) =>
      item.rarity.index >= LootRarity.epic.index;

  static bool _rare(EquipmentItem item) =>
      item.rarity.index >= LootRarity.rare.index;

  /// Families with per-slot layer art.
  static const families = <BodyFamily>{
    BodyFamily.warrior,
    BodyFamily.rogue,
    BodyFamily.healer,
  };

  static bool supports(BodyFamily family) => families.contains(family);

  static List<String> variantsFor(PartyHero hero) =>
      variantsForFamily(hero, BodyFamilyCatalog.familyFor(hero));

  static List<String> variantsForFamily(PartyHero hero, BodyFamily family) =>
      switch (family) {
        BodyFamily.rogue => _rogue(hero),
        BodyFamily.healer => _healer(hero),
        _ => _warrior(hero),
      };

  static WeaponType? _weaponType(EquipmentItem? item) => item?.weaponType;

  static bool _isRanged(WeaponType? t) =>
      t == WeaponType.bow || t == WeaponType.crossbow || t == WeaponType.gun;

  static List<String> _rogue(PartyHero hero) {
    // off_hand is the body's other fist, drawn above sleeves. The dagger
    // stays the right-hand weapon layer.
    final out = <String>['body', 'off_hand', 'head', 'hair', 'shirt'];

    final legs = hero.itemIn(EquipmentSlot.legs);
    out.add(switch (legs == null ? null : _material(legs)) {
      null || ArmorType.cloth => 'legs_cloth',
      ArmorType.leather => 'legs_leather',
      ArmorType.mail || ArmorType.plate => 'legs_mail',
    });

    final boots = hero.itemIn(EquipmentSlot.boots);
    out.add(switch (boots == null ? null : _material(boots)) {
      null => 'shoes',
      ArmorType.cloth || ArmorType.leather => 'boots_fold',
      ArmorType.mail || ArmorType.plate => 'boots_metal',
    });

    final chest = hero.itemIn(EquipmentSlot.chest);
    if (chest != null) {
      out.add(switch (_material(chest)) {
        ArmorType.cloth => 'chest_jerkin',
        ArmorType.leather => 'chest_leather',
        ArmorType.mail || ArmorType.plate => 'chest_mail',
      });
    }
    if (hero.itemIn(EquipmentSlot.waist) != null) out.add('belt');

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
        out.add('pauldrons_metal');
      }
    }

    final head = hero.itemIn(EquipmentSlot.head);
    if (head != null) {
      out.add(switch (_material(head)) {
        ArmorType.cloth => _epic(head) ? 'hood_dark' : 'hood',
        ArmorType.leather => _epic(head) ? 'hood_dark' : 'cap',
        ArmorType.mail || ArmorType.plate => 'helm_nasal',
      });
    }

    final cloak = hero.itemIn(EquipmentSlot.cloak);
    if (cloak != null) {
      out.add(_epic(cloak) ? 'cape_tattered' : 'cape');
      if (cloak.rarity == LootRarity.legendary) out.add('cape_trim');
    }

    final main = hero.itemIn(EquipmentSlot.weapon);
    final ranged = hero.itemIn(EquipmentSlot.ranged);
    final mainType = _weaponType(main);
    if (_isRanged(mainType) ||
        (main == null && _isRanged(_weaponType(ranged)))) {
      out.addAll(['quiver', 'bow', 'arrow']);
    } else if (main != null) {
      if (mainType == WeaponType.sword || mainType == WeaponType.axe) {
        out.add(_rare(main) ? 'sword_steel' : 'sword_iron');
      } else {
        out.add(_epic(main) ? 'dagger_gold' : 'dagger_iron');
      }
    }
    return out;
  }

  static List<String> _healer(PartyHero hero) {
    final out = <String>['body', 'head', 'hair', 'shirt'];

    final chest = hero.itemIn(EquipmentSlot.chest);
    final legs = hero.itemIn(EquipmentSlot.legs);
    out.add(switch (legs == null ? null : _material(legs)) {
      null => 'legs_cloth',
      ArmorType.cloth => 'legs_robe',
      ArmorType.leather => 'legs_leather',
      ArmorType.mail || ArmorType.plate => 'legs_mail',
    });

    final boots = hero.itemIn(EquipmentSlot.boots);
    out.add(switch (boots == null ? null : _material(boots)) {
      null => 'shoes',
      ArmorType.cloth => 'sandals',
      ArmorType.leather || ArmorType.mail || ArmorType.plate => 'boots',
    });

    if (chest != null) {
      switch (_material(chest)) {
        case ArmorType.cloth:
          out.add('chest_robe');
        case ArmorType.leather:
          out.add('chest_leather');
        case ArmorType.mail:
        case ArmorType.plate:
          out.addAll(['chest_mail', 'tabard']);
      }
    }
    final waist = hero.itemIn(EquipmentSlot.waist);
    if (waist != null) out.add(_epic(waist) ? 'belt_gold' : 'belt');

    final arms =
        hero.itemIn(EquipmentSlot.wrist) ?? hero.itemIn(EquipmentSlot.hands);
    if (arms != null) {
      final m = _material(arms);
      out.add(
        m == ArmorType.mail || m == ArmorType.plate ? 'bracers_metal' : 'cuffs',
      );
    }

    final shoulder = hero.itemIn(EquipmentSlot.shoulder);
    if (shoulder != null) out.add(_epic(shoulder) ? 'mantle_gold' : 'mantle');

    if (hero.itemIn(EquipmentSlot.neck) != null) out.add('amulet');

    final head = hero.itemIn(EquipmentSlot.head);
    if (head != null) {
      final m = _material(head);
      out.add(
        m == ArmorType.mail || m == ArmorType.plate
            ? 'helm_nasal'
            : _epic(head)
            ? 'hood_gold'
            : 'hood',
      );
    }

    final cloak = hero.itemIn(EquipmentSlot.cloak);
    if (cloak != null) {
      out.add('cape');
      if (_epic(cloak)) out.add('cape_trim');
    }

    final main = hero.itemIn(EquipmentSlot.weapon);
    if (main != null) {
      final t = main.weaponType;
      final gold = _epic(main);
      if (t == WeaponType.mace ||
          t == WeaponType.axe ||
          t == WeaponType.sword ||
          t == WeaponType.fist) {
        out.add(gold ? 'mace_gold' : 'mace_iron');
      } else {
        out.add(gold ? 'staff_gold' : 'staff_wood');
      }
    }

    final off = hero.itemIn(EquipmentSlot.offHand);
    if (off != null && off.offHandKind == OffHandKind.shield) {
      out.add(_rare(off) ? 'shield_paint' : 'shield_wood');
    }
    return out;
  }

  static List<String> _warrior(PartyHero hero) {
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

  /// Block and parry use the armed clips when a weapon or shield is drawn.
  static bool armed(List<String> variants) => variants.any(
    (v) =>
        v.startsWith('sword_') ||
        v.startsWith('shield_') ||
        v.startsWith('dagger_') ||
        v.startsWith('mace_') ||
        v.startsWith('staff_') ||
        v == 'bow',
  );

  /// Clip stem in the layer manifest for a painter stem.
  static String manifestStem(String stem, {required bool armed}) {
    if (!armed && (stem == 'block' || stem == 'parry')) {
      return '${stem}_unarmed';
    }
    return stem;
  }
}
