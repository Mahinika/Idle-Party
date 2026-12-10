import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/drop_moment.dart';
import 'package:idle_party/models/loot.dart';
import 'package:idle_party/ui/shell/drop_moment_plate.dart';

EquipmentItem _item(String id, LootRarity rarity) => EquipmentItem(
  id: id,
  name: 'Item $id',
  slot: EquipmentSlot.values.first,
  rarity: rarity,
);

void main() {
  group('DropMoment rules', () {
    test('only epic and legendary qualify', () {
      expect(DropMoment.qualifies(LootRarity.rare), isFalse);
      expect(DropMoment.qualifies(LootRarity.epic), isTrue);
      expect(DropMoment.qualifies(LootRarity.legendary), isTrue);
    });

    test('epic waits 25 s, legendary only a short gap', () {
      expect(
        DropMoment.shouldShow(
          rarity: LootRarity.epic,
          sinceLastShown: 10,
          lastRarity: LootRarity.epic,
        ),
        isFalse,
      );
      expect(
        DropMoment.shouldShow(
          rarity: LootRarity.epic,
          sinceLastShown: 25,
          lastRarity: LootRarity.epic,
        ),
        isTrue,
      );
      expect(
        DropMoment.shouldShow(
          rarity: LootRarity.legendary,
          sinceLastShown: 1,
          lastRarity: LootRarity.epic,
        ),
        isTrue,
      );
      expect(
        DropMoment.shouldShow(
          rarity: LootRarity.legendary,
          sinceLastShown: 1,
          lastRarity: LootRarity.legendary,
        ),
        isFalse,
      );
      expect(
        DropMoment.shouldShow(
          rarity: LootRarity.rare,
          sinceLastShown: 999,
          lastRarity: null,
        ),
        isFalse,
      );
    });

    test('bestNew picks the best new item and ignores old ones', () {
      final old = _item('a', LootRarity.legendary);
      final moment = DropMoment.bestNew(
        [old],
        [
          old,
          _item('b', LootRarity.epic),
          _item('c', LootRarity.legendary),
          _item('d', LootRarity.rare),
        ],
      );
      expect(moment?.rarity, LootRarity.legendary);
      expect(moment?.name, 'Item c');
      expect(
        DropMoment.bestNew([old], [old, _item('e', LootRarity.rare)]),
        isNull,
      );
      expect(DropMoment.bestNew([old], [old]), isNull);
    });

    test('headline and life follow rarity', () {
      const leg = DropMoment(name: 'x', rarity: LootRarity.legendary);
      const epic = DropMoment(name: 'x', rarity: LootRarity.epic);
      expect(leg.headline, 'LEGENDARY DROP!');
      expect(epic.headline, 'EPIC FIND!');
      expect(leg.life, greaterThan(epic.life));
    });
  });

  group('DropMomentPlate', () {
    Future<void> pump(
      WidgetTester tester, {
      required DropMoment moment,
      bool reduced = false,
      double progress = 0.7,
    }) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                Positioned.fill(
                  child: DropMomentPlate(
                    moment: moment,
                    progress: progress,
                    reducedVfx: reduced,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    testWidgets('shows headline and name, with edge light', (tester) async {
      await pump(
        tester,
        moment: const DropMoment(name: 'Dawn Blade', rarity: LootRarity.legendary),
      );
      expect(find.text('LEGENDARY DROP!'), findsOneWidget);
      expect(find.text('Dawn Blade'), findsOneWidget);
      expect(find.byKey(DropMomentKeys.edge), findsOneWidget);
    });

    testWidgets('reduced effects drop the edge light', (tester) async {
      await pump(
        tester,
        reduced: true,
        moment: const DropMoment(name: 'Gloom Helm', rarity: LootRarity.epic),
      );
      expect(find.text('EPIC FIND!'), findsOneWidget);
      expect(find.byKey(DropMomentKeys.edge), findsNothing);
    });

    test('fades out over the last half second', () {
      const m = DropMoment(name: 'x', rarity: LootRarity.legendary);
      expect(DropMomentPlate.opacity(m, 1), 1);
      expect(DropMomentPlate.opacity(m, 0), 0);
      expect(DropMomentPlate.opacity(m, 0.5 / m.life), closeTo(1, 1e-9));
    });
  });
}
