import '../models/loot.dart';

/// A short "you found something big" moment for epic and legendary gear.
///
/// The glow, the chime and the buzz already exist. This adds the part a
/// player can read at a glance: the rarity word and the item name, big, for
/// a couple of seconds. Pure data and rules, so it is easy to test.
class DropMoment {
  const DropMoment({required this.name, required this.rarity});

  final String name;
  final LootRarity rarity;

  /// How long the plate stays up, in seconds.
  static const double legendaryLife = 3.0;
  static const double epicLife = 2.2;

  /// Quiet time after a moment before the next one may show.
  static const double legendaryGap = 3.0;
  static const double epicGap = 25.0;

  double get life => rarity == LootRarity.legendary ? legendaryLife : epicLife;

  /// `LEGENDARY DROP!` or `EPIC FIND!`.
  String get headline =>
      rarity == LootRarity.legendary ? 'LEGENDARY DROP!' : 'EPIC FIND!';

  /// Only epic and legendary get a moment.
  static bool qualifies(LootRarity rarity) =>
      rarity.index >= LootRarity.epic.index;

  /// Legendary always shows (after a short gap so a double drop does not
  /// flicker). Epic shows at most once every [epicGap] seconds, so a
  /// good run does not turn the screen into a slot machine. A legendary
  /// always replaces an epic that is still up.
  static bool shouldShow({
    required LootRarity rarity,
    required double sinceLastShown,
    required LootRarity? lastRarity,
  }) {
    if (!qualifies(rarity)) return false;
    if (rarity == LootRarity.legendary) {
      if (lastRarity == LootRarity.legendary) {
        return sinceLastShown >= legendaryGap;
      }
      return true;
    }
    return sinceLastShown >= epicGap;
  }

  /// Best new epic-or-better item in the bag, or null.
  static DropMoment? bestNew(
    List<EquipmentItem> before,
    List<EquipmentItem> after,
  ) {
    final oldIds = <String>{for (final item in before) item.id};
    EquipmentItem? best;
    for (final item in after) {
      if (oldIds.contains(item.id)) continue;
      if (!qualifies(item.rarity)) continue;
      if (best == null || item.rarity.index > best.rarity.index) best = item;
    }
    if (best == null) return null;
    return DropMoment(name: best.name, rarity: best.rarity);
  }
}
