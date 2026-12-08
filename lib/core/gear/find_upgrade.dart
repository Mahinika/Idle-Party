import '../../models/loot.dart';
import '../game_state.dart';
import 'gear_equip.dart';
import 'gear_scorer.dart';

/// C2: a drop that is better than what someone in the party wears.
/// Read only; the drop still goes to the bag and is equipped as before.
abstract final class FindUpgrade {
  /// Floater prefix for a better find.
  static const String label = 'UPGRADE';

  /// How long the UPGRADE label stays over the party.
  static const double labelSeconds = 1.6;

  static bool forAnyHero(GameState state, EquipmentItem item) {
    if (item.slot == EquipmentSlot.consumable) return false;
    for (final hero in state.heroes) {
      if (!GearEquip.canHeroReceive(hero, item, slot: item.slot)) continue;
      final cmp = GearScorer.compareForHeroSlot(
        hero,
        item,
        item.slot,
        pairingStash: state.gearStash,
      );
      if (cmp.isUpgrade) return true;
    }
    return false;
  }

  /// Floater text for [name] when it is an upgrade.
  static String line(String name) => '$label · $name';
}
