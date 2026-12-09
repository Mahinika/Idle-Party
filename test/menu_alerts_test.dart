import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/menu_alerts.dart';
import 'package:idle_party/core/meta_systems.dart';
import 'package:idle_party/models/loot.dart';

/// Menu badges must be honest: a number only when there is something to do.
void main() {
  final now = DateTime.utc(2026, 8, 8, 12);

  EquipmentItem bigWeapon(String id) => EquipmentItem(
        id: id,
        name: 'Test Blade',
        slot: EquipmentSlot.weapon,
        rarity: LootRarity.epic,
        attackBonus: 40,
        strengthBonus: 30,
        itemLevel: 90,
      );

  test('fresh save keeps GEAR quiet and MORE quiet when changelog seen', () {
    final state = GameLogic.createInitialState(now: now);
    final alerts = MenuAlerts.forState(state);
    expect(alerts.gear.isQuiet, isTrue);
    expect(alerts.gear.badge, isEmpty);
    // New games are marked as having seen the current changelog.
    expect(MetaSystems.hasUnseenChangelog(state), isFalse);
    expect(alerts.more.isQuiet, isTrue);
    expect(
      MenuAlerts.bagFullCombatLine(state),
      'Bag full — nothing safe to scrap',
    );
  });

  test('bag upgrades count on GEAR and name the EQUIP action', () {
    final base = GameLogic.createInitialState(now: now);
    final state = base.copyWith(gearStash: [bigWeapon('up_1')]);
    final alert = MenuAlerts.partyAlert(state);
    expect(alert.count, greaterThan(0));
    expect(alert.badge, alert.count.toString());
    expect(alert.reason.toUpperCase(), contains('EQUIP'));
    expect(alert.reason.toLowerCase(), contains('party'));
    expect(MenuAlerts.bagUpgradeCount(state), alert.count);
    expect(MenuAlerts.bagFullCombatLine(state), contains('EQUIP'));
    expect(MenuAlerts.bagFullCombatLine(state), contains('GEAR'));
  });

  test('GEAR hint admits when upgrades are for other heroes', () {
    final base = GameLogic.createInitialState(now: now);
    // Epic blade is a party-wide upgrade; first hero usually claims it.
    final state = base.copyWith(gearStash: [bigWeapon('up_other')]);
    final total = MenuAlerts.bagUpgradeCount(state);
    expect(total, greaterThan(0));
    final for0 = MenuAlerts.bagUpgradeCountForHero(state, 0);
    final hint0 = MenuAlerts.gearEquipHint(state, 0);
    expect(hint0.toUpperCase(), contains('EQUIP'));
    expect(hint0.toLowerCase(), contains('tap'));
    if (for0 == 0) {
      expect(hint0.toLowerCase(), contains('other'));
    } else if (for0 == total) {
      expect(hint0.toLowerCase(), contains('this hero'));
    } else {
      expect(hint0.toLowerCase(), contains('party'));
    }
  });

  test('overfull bag clamps on load salvage', () {
    final base = GameLogic.createInitialState(now: now);
    final junk = <EquipmentItem>[
      for (var i = 0; i < 60; i++)
        EquipmentItem(
          id: 'junk_$i',
          name: 'Junk $i',
          slot: EquipmentSlot.ring,
          rarity: LootRarity.common,
          itemLevel: 1,
        ),
    ];
    final bloated = base.copyWith(gearStash: junk);
    expect(bloated.gearStash.length, greaterThan(GameLogic.maxGearStashFor(bloated)));
    final loaded = GameLogic.stateFromJson(bloated.toJson());
    expect(loaded.gearStash.length, lessThanOrEqualTo(GameLogic.maxGearStashFor(loaded)));
    expect(loaded.essence, greaterThan(base.essence));
  });

  test('upgrade count follows the bag, not a stale cache', () {
    final base = GameLogic.createInitialState(now: now);
    final withItem = base.copyWith(gearStash: [bigWeapon('up_2')]);
    expect(MenuAlerts.bagUpgradeCount(withItem), greaterThan(0));
    final emptied = withItem.copyWith(gearStash: const []);
    expect(MenuAlerts.bagUpgradeCount(emptied), 0);
  });

  test('new hero to meet outranks gear on PARTY', () {
    final base = GameLogic.createInitialState(now: now);
    final state = base.copyWith(
      gearStash: [bigWeapon('up_3')],
      metaDepth: base.metaDepth.copyWith(
        pendingHeroReveals: const ['combat'],
      ),
    );
    final alert = MenuAlerts.partyAlert(state);
    expect(alert.count, 1);
    expect(alert.reason.toLowerCase(), contains('new hero'));
  });

  test('unseen What’s New stars META, claims count instead', () {
    final base = GameLogic.createInitialState(now: now);
    final unseen = base.copyWith(seenChangelogVersion: '0.0.1');
    expect(MenuAlerts.metaAlert(unseen).star, isTrue);

    var claim = GameLogic.ensureWeeklyContract(base, now: now);
    claim = claim.copyWith(
      metaDepth: claim.metaDepth.copyWith(
        dailyVaultClears: GameLogic.dailyVaultClearTarget,
        dailyVaultClaimed: false,
      ),
    );
    final alert = MenuAlerts.metaAlert(claim);
    expect(alert.star, isFalse);
    expect(alert.count, greaterThan(0));
    expect(alert.reason.toLowerCase(), contains('claim'));
  });

  test('full bag without upgrades points at SELL JUNK', () {
    final base = GameLogic.createInitialState(now: now);
    final cap = GameLogic.maxGearStashFor(base);
    final junk = List<EquipmentItem>.generate(
      cap,
      (i) => EquipmentItem(
        id: 'junk_$i',
        name: 'Pebble',
        slot: EquipmentSlot.trinket,
        rarity: LootRarity.common,
        itemLevel: 1,
      ),
    );
    final state = base.copyWith(gearStash: junk);
    expect(MenuAlerts.partyAlert(state).reason, contains('sells filter matches'));
    expect(MenuAlerts.gearEquipHint(state, 0), contains('sells filter matches'));
    expect(MenuAlerts.bagStatusLine(state), isNot(contains('MERGE')));
    expect(MenuAlerts.bagPanelHint(state), contains('SELL JUNK'));
    expect(MenuAlerts.bagPanelHint(state).toUpperCase(), isNot(contains('ESSENCE')));
  });

  test('first-hour menus hide advanced tabs, Rebirth opens them', () {
    final fresh = GameLogic.createInitialState(now: now);
    expect(MenuTabs.showMerge(fresh), isFalse);
    expect(MenuTabs.showRoster(fresh), isFalse);
    expect(MenuTabs.showCamp(fresh), isFalse);
    expect(MenuTabs.showGold(fresh), isFalse);
    expect(MenuTabs.showShop(fresh), isFalse);
    expect(MenuTabs.showKey(fresh), isFalse);
    expect(MenuTabs.showCodex(fresh), isFalse);

    final mid = fresh.copyWith(
      ascensionLevel: 2,
      highestDungeonCleared: 2,
      highestFloorCleared: 12,
    );
    expect(MenuTabs.showMerge(mid), isTrue);
    expect(MenuTabs.showRoster(mid), isTrue);
    expect(MenuTabs.showCamp(mid), isTrue);
    expect(MenuTabs.showShop(mid), isTrue);
    expect(MenuTabs.showKey(mid), isFalse);
    expect(MenuTabs.showBeast(mid), isTrue);
    expect(MenuTabs.showCodex(mid), isTrue);

    final endgame = mid.copyWith(
      ascensionLevel: GameLogic.maxAscensionLevel,
      heroRoster: [
        for (final h in mid.heroRoster)
          h.copyWith(level: GameLogic.maxHeroLevel, xp: 0),
      ],
    );
    expect(MenuTabs.showKey(endgame), isTrue);
  });

  test('dungeon alerts only flag bag upgrades — not forge/quests noise', () {
    final base = GameLogic.createInitialState(now: now);
    final withUpgrade = base.copyWith(gearStash: [bigWeapon('dung_up')]);
    final dungeon = MenuAlerts.forDungeon(withUpgrade);
    expect(dungeon.gear.count, greaterThan(0));
    expect(dungeon.gold.isQuiet, isTrue);
    expect(dungeon.shop.isQuiet, isTrue);
    expect(dungeon.essence.isQuiet, isTrue);
    expect(dungeon.more.isQuiet, isTrue);

    final quiet = MenuAlerts.forDungeon(base);
    expect(quiet.gear.isQuiet, isTrue);
    expect(quiet.gold.isQuiet, isTrue);
    expect(quiet.shop.isQuiet, isTrue);
    expect(quiet.essence.isQuiet, isTrue);
  });

  test('MORE quest line does not count the daily vault', () {
    final base = GameLogic.createInitialState(now: now);
    final first = base.missions.first;
    final state = base.copyWith(
      missions: [
        first.copyWith(progress: first.target),
        ...base.missions.skip(1),
      ],
      metaDepth: base.metaDepth.copyWith(
        dailyVaultClaimed: false,
        dailyVaultClears: GameLogic.dailyVaultClearTarget,
      ),
    );
    expect(GameLogic.canClaimDailyVault(state), isTrue);
    expect(state.missions.where((m) => m.canClaim).length, 1);
    final alert = MenuAlerts.moreAlert(state);
    expect(alert.count, 1);
    expect(alert.reason, '1 claim ready — QUESTS');
  });
}