import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/gear/gear_cleanup.dart';
import 'package:idle_party/core/gear/loot_resolver.dart';
import 'package:idle_party/models/loot.dart';

void main() {
  EquipmentItem piece({
    required String id,
    int ilvl = 12,
    LootRarity rarity = LootRarity.common,
    EquipmentSlot slot = EquipmentSlot.chest,
    String name = 'Junk',
  }) {
    return EquipmentItem(
      id: id,
      name: name,
      slot: slot,
      rarity: rarity,
      staminaBonus: 4,
      itemLevel: ilvl,
    );
  }

  test('bag filter fields round-trip in save JSON', () {
    final state = GameLogic.createInitialState().copyWith(
      autoSellMaxPower: 22,
      autoSellMaxRarity: 2,
      autoDisassembleMaxIlvl: 18,
      autoDisassembleMaxRarity: 1,
    );
    final roundTrip = GameLogic.stateFromJson(state.toJson());
    expect(roundTrip.autoSellMaxPower, 22);
    expect(roundTrip.autoSellMaxRarity, 2);
    expect(roundTrip.autoDisassembleMaxIlvl, 18);
    expect(roundTrip.autoDisassembleMaxRarity, 1);
  });

  test('grant auto-scraps on pickup when sell did not apply', () {
    final state = GameLogic.createInitialState().copyWith(
      autoSellMaxPower: 0,
      autoDisassembleMaxIlvl: 30,
      autoDisassembleMaxRarity: LootRarity.rare.index,
    );
    final item = piece(id: 'scrap_me', ilvl: 14);
    final beforeEss = state.essence;
    final result = LootResolver.grant(state, [
      LootDrop(
        name: item.name,
        amount: 1,
        rarity: item.rarity,
        equipment: item,
      ),
    ]);
    expect(result.state.gearStash.any((g) => g.id == 'scrap_me'), isFalse);
    expect(result.state.essence, greaterThan(beforeEss));
    expect(result.receipt.gearAutoDisassembled, 1);
    expect(result.resolved.single.outcome, LootOutcome.essence);
  });

  test('soulbound gear is never auto-sold on pickup', () {
    final state = GameLogic.createInitialState().copyWith(
      autoSellMaxPower: 99,
      autoSellMaxRarity: LootRarity.legendary.index,
      autoDisassembleMaxIlvl: 99,
      autoDisassembleMaxRarity: LootRarity.legendary.index,
    );
    final bound = piece(
      id: 'soulbound_chest_1',
      name: 'Soulbound Vest',
      ilvl: 10,
    );
    final result = LootResolver.grant(state, [
      LootDrop(
        name: bound.name,
        amount: 1,
        rarity: bound.rarity,
        equipment: bound,
      ),
    ]);
    expect(result.receipt.gearAutoSold, 0);
    expect(result.receipt.gearAutoDisassembled, 0);
    expect(result.state.gearStash.any((g) => g.id == bound.id), isTrue);
    expect(GearCleanup.shouldAutoSellOnPickup(result.state, bound), isFalse);
    expect(
      GearCleanup.shouldAutoDisassembleOnPickup(result.state, bound),
      isFalse,
    );
  });

  test('SELL JUNK preview is harsher than pickup for near-iLvl backups', () {
    final worn = EquipmentItem(
      id: 'worn_chest',
      name: 'Worn',
      slot: EquipmentSlot.chest,
      rarity: LootRarity.rare,
      staminaBonus: 40,
      itemLevel: 42,
    );
    final backup = EquipmentItem(
      id: 'backup_chest',
      name: 'Backup',
      slot: EquipmentSlot.chest,
      rarity: LootRarity.rare,
      staminaBonus: 38,
      itemLevel: 40,
    );
    final junk = EquipmentItem(
      id: 'junk_chest',
      name: 'Junk',
      slot: EquipmentSlot.chest,
      rarity: LootRarity.common,
      staminaBonus: 6,
      itemLevel: 38,
    );
    var state = GameLogic.createInitialState().copyWith(
      autoSellMaxPower: 50,
      autoSellMaxRarity: LootRarity.epic.index,
      gearStash: [backup, junk],
    );
    final heroes = [...state.heroes];
    heroes[0] = heroes[0].copyWith(
      equipped: {EquipmentSlot.chest: worn},
    );
    state = state.copyWith(heroes: heroes);
    expect(GearCleanup.shouldKeepInBag(state, backup), isTrue);
    expect(GearCleanup.shouldAutoSellOnPickup(state, backup), isFalse);
    expect(GearCleanup.shouldAutoSellOnPickup(state, junk), isTrue);
    expect(GearCleanup.autoSellPreviewCount(state), 1);
    expect(GearCleanup.cleanSellPreviewCount(state), 2);

    final cleaned = GameLogic.cleanBagJunk(state, manualClean: true);
    expect(cleaned.gearStash.map((g) => g.id), ['backup_chest']);
    expect(cleaned.gold, greaterThan(state.gold));
  });
}