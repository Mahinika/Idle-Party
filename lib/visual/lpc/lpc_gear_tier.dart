import '../../models/hero.dart';
import '../../models/loot.dart';

/// Visual-only gear read for the LPC fight stack (none / low / high).
enum LpcGearTier { none, low, high }

abstract final class LpcGearTierResolver {
  static LpcGearTier forHero(PartyHero hero) {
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

    if (!worn) return LpcGearTier.none;
    if (maxRarity >= LootRarity.rare.index) return LpcGearTier.high;
    return LpcGearTier.low;
  }

  static String folder(LpcGearTier tier) => switch (tier) {
    LpcGearTier.none => 'none',
    LpcGearTier.low => 'low',
    LpcGearTier.high => 'high',
  };
}