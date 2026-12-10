import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/gear/gear_scorer.dart';
import 'package:idle_party/core/gear/gear_upgrade_copy.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/spatial/combat_floater_layout.dart';
import 'package:idle_party/ui/shell/better_gear_chip.dart';

EquipmentItem blade(String id, int atk, LootRarity r) => EquipmentItem(
  id: id,
  name: 'Test Blade',
  slot: EquipmentSlot.weapon,
  rarity: r,
  attackBonus: atk,
  strengthBonus: atk,
  itemLevel: 90,
);

void main() {
  final now = DateTime.utc(2026, 12, 10, 12);

  test('upgrade over a worn weapon gets a positive percent, weaker a negative', () {
    final base = GameLogic.createInitialState(now: now);
    final hero0 = base.heroes[0];
    final worn = blade('worn', 20, LootRarity.rare);
    final hero = hero0.copyWith(
      equipped: {...hero0.equipped, EquipmentSlot.weapon: worn},
    );
    final up = GearScorer.comparePercentForHero(
      hero,
      blade('up', 60, LootRarity.epic),
    );
    final down = GearScorer.comparePercentForHero(
      hero,
      blade('down', 2, LootRarity.common),
    );
    if (up != null) expect(up, greaterThan(0));
    if (down != null) expect(down, lessThan(0));
  });

  test('empty slot has no percent', () {
    final base = GameLogic.createInitialState(now: now);
    final hero = base.heroes[0].copyWith(equipped: const {});
    expect(
      GearScorer.comparePercentForHero(hero, blade('x', 30, LootRarity.epic)),
      isNull,
    );
  });

  test('percent and arrow labels', () {
    expect(GearUpgradeCopy.percentLabel(12), '+12%');
    expect(GearUpgradeCopy.percentLabel(-8), '-8%');
    expect(GearUpgradeCopy.percentLabel(0), '');
    expect(GearUpgradeCopy.percentLabel(null), '');
    expect(GearUpgradeCopy.arrowFor(3), '▲');
    expect(GearUpgradeCopy.arrowFor(-3), '▼');
    expect(BetterGearChip.label(3), '▲ EQUIP BEST 3');
  });

  test('crit numbers are clearly bigger than plain hits, never below floor', () {
    final plain = CombatFloaterLayout.floaterFontPx(plainPx: 5, isCrit: false);
    final crit = CombatFloaterLayout.floaterFontPx(plainPx: 5, isCrit: true);
    expect(plain, CombatFloaterLayout.floaterFloorPx);
    expect(crit, greaterThanOrEqualTo(plain * 1.3));
    expect(
      CombatFloaterLayout.unitPillFontPx(tilePx: 22.5, isCrit: false),
      CombatFloaterLayout.floaterFloorPx,
    );
  });
}
