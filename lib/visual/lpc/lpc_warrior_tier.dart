import '../../models/hero.dart';
import '../../models/loot.dart';

/// Visual-only warrior gear read for the LPC stack (none / low / high).
enum LpcWarriorGearTier { none, low, high }

abstract final class LpcWarriorGearTierResolver {
  static LpcWarriorGearTier forHero(PartyHero hero) {
    var maxRarity = 0;
    var worn = false;
    for (final slot in EquipmentSlotX.armorSlots) {
      final item = hero.itemIn(slot);
      if (item == null) continue;
      worn = true;
      if (item.rarity.index > maxRarity) {
        maxRarity = item.rarity.index;
      }
    }
    final weapon =
        hero.itemIn(EquipmentSlot.weapon) ?? hero.itemIn(EquipmentSlot.ranged);
    final off = hero.itemIn(EquipmentSlot.offHand);
    if (weapon != null || off != null) worn = true;

    if (!worn) return LpcWarriorGearTier.none;
    if (maxRarity >= LootRarity.rare.index) return LpcWarriorGearTier.high;
    return LpcWarriorGearTier.low;
  }

  static String folder(LpcWarriorGearTier tier) => switch (tier) {
    LpcWarriorGearTier.none => 'none',
    LpcWarriorGearTier.low => 'low',
    LpcWarriorGearTier.high => 'high',
  };
}