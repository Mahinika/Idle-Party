import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/gear/find_upgrade.dart';
import 'package:idle_party/models/hero.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/spatial/spatial_combat.dart';

EquipmentItem _cloak(String id, int power) =>
    GameLogic.createEquipment(
      slot: EquipmentSlot.cloak,
      rarity: LootRarity.rare,
      battleNumber: 6,
      bias: HeroRole.warrior,
    ).copyWith(
      id: id,
      strengthBonus: power,
      staminaBonus: power,
      armorBonus: power,
      itemLevel: power * 2,
      effectId: GearEffectId.none,
      effectValue: 0,
      clearAffinity: true,
    );

GameState _wearing(EquipmentItem worn) {
  final s = GameLogic.createInitialState(now: DateTime(2026, 7, 4));
  return s.copyWith(
    heroes: [
      for (var i = 0; i < s.heroes.length; i++)
        s.heroes[i].copyWith(
          equipped: {
            for (final e in s.heroes[i].equipped.entries)
              if (e.key != EquipmentSlot.cloak) e.key: e.value,
            EquipmentSlot.cloak: worn.copyWith(id: '${worn.id}_$i'),
          },
        ),
    ],
  );
}

void main() {
  test('a much stronger cloak is an upgrade, a weaker one is not', () {
    final state = _wearing(_cloak('worn', 6));
    expect(FindUpgrade.forAnyHero(state, _cloak('big', 30)), isTrue);
    expect(FindUpgrade.forAnyHero(state, _cloak('small', 1)), isFalse);
  });

  test('upgrade line names the find', () {
    expect(FindUpgrade.line('Guard Cloak'), 'UPGRADE · Guard Cloak');
  });

  test('level-up lift is sparks and a ring, not loot', () {
    final state = GameLogic.createInitialState(now: DateTime(2026, 7, 4));
    final world = SpatialCombat.build(state);
    final loot = world.groundLoot.length;
    final before = world.bursts.length;
    SpatialCombat.spawnLevelUpLift(world, 3, 3);
    expect(world.bursts.length, greaterThan(before));
    expect(world.groundLoot.length, loot);
    expect(world.pendingUpgradeFinds, 0);
  });
}
