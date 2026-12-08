import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/offline_progress.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/ui/meta/welcome_loot_reveal.dart';

EquipmentItem _item(String id, LootRarity rarity, {int level = 5}) =>
    EquipmentItem(
      id: id,
      name: 'Find $id',
      slot: EquipmentSlot.weapon,
      rarity: rarity,
      itemLevel: level,
    );

void main() {
  group('OfflineProgress.newGearRarestFirst', () {
    test('only new pieces, rarest first, then item level, capped', () {
      final old = _item('old', LootRarity.epic);
      final before = GameLogic.createInitialState().copyWith(
        gearStash: [old],
      );
      final after = before.copyWith(
        gearStash: [
          old,
          _item('a', LootRarity.common),
          _item('b', LootRarity.rare, level: 3),
          _item('c', LootRarity.rare, level: 9),
          _item('d', LootRarity.uncommon),
          _item('e', LootRarity.common),
          _item('f', LootRarity.common),
        ],
      );
      final finds = OfflineProgress.newGearRarestFirst(before, after, limit: 5);
      expect(finds, hasLength(5));
      expect(finds.take(3).map((i) => i.id), ['c', 'b', 'd']);
      expect(
        finds.skip(3).every((i) => i.rarity == LootRarity.common),
        isTrue,
      );
      expect(finds.any((i) => i.id == 'old'), isFalse);
    });

    test('nothing new → empty', () {
      final s = GameLogic.createInitialState();
      expect(OfflineProgress.newGearRarestFirst(s, s), isEmpty);
    });
  });

  test('more line counts what did not roll', () {
    expect(WelcomeLootReveal.moreLine(5, 5), isNull);
    expect(WelcomeLootReveal.moreLine(5, 3), isNull);
    expect(WelcomeLootReveal.moreLine(5, 8), '+3 more in the bag');
  });

  testWidgets('finds roll out one at a time', (tester) async {
    final finds = [
      _item('c', LootRarity.rare),
      _item('d', LootRarity.uncommon),
      _item('a', LootRarity.common),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WelcomeLootReveal(finds: finds, totalFinds: 7, sound: false),
        ),
      ),
    );
    double opacityOf(String name) => tester
        .widget<Opacity>(
          find.ancestor(of: find.text(name), matching: find.byType(Opacity)),
        )
        .opacity;

    expect(find.text(WelcomeLootReveal.header), findsOneWidget);
    expect(opacityOf('Find c'), lessThan(0.05));

    // After one step the first find is in, the last is not yet.
    await tester.pump(WelcomeLootReveal.step);
    expect(opacityOf('Find c'), greaterThan(0.9));
    expect(opacityOf('Find a'), lessThan(0.05));

    await tester.pumpAndSettle();
    for (final name in ['Find c', 'Find d', 'Find a']) {
      expect(opacityOf(name), closeTo(1.0, 0.001), reason: name);
    }
    expect(find.text('+4 more in the bag'), findsOneWidget);
  });

  testWidgets('no finds paints nothing', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: WelcomeLootReveal(finds: [], totalFinds: 0, sound: false),
        ),
      ),
    );
    expect(find.text(WelcomeLootReveal.header), findsNothing);
  });
}
