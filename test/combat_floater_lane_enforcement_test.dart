import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/spatial/combat_floater_layout.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/spatial/tile_map.dart';

import 'shell_golden_harness.dart';

void main() {
  test('spawnFloater routes heals and hits onto the actor', () {
    final world = SpatialWorld(
      map: TileMap(
        cols: 16,
        rows: 16,
        tiles: List.filled(16 * 16, TileKind.floor),
        spawnPoints: const [(2, 2)],
        exitPoint: (14, 14),
        enemySpawns: const [(8, 8)],
      ),
      heroes: const [],
      enemies: const [],
      projectiles: const [],
      groundLoot: const [],
      isTreasure: false,
    );
    SpatialCombat.spawnFloater(
      world,
      x: 8,
      y: 8,
      text: '+12',
      argb: SpatialCombat.floaterHeal,
      priority: 2,
    );
    SpatialCombat.spawnFloater(
      world,
      x: 9,
      y: 8,
      text: '31',
      argb: SpatialCombat.floaterDamage,
    );
    expect(
      world.floaters.every(
        (f) => f.placement == CombatFloaterPlacement.unitPill,
      ),
      isTrue,
      reason: 'numeric heal/hit sit on the actor, not in a gutter',
    );
    expect(world.floaters[0].x, closeTo(8, 0.01));
    expect(world.floaters[1].x, closeTo(9, 0.01));
    expect(
      world.floaters.every((f) => f.life >= 0.8),
      isTrue,
      reason: 'actor numbers must linger at least 0.8s',
    );
  });

  test(
    'stageFightHitProof places hits on actors; loot stays in the gutter',
    () async {
      final director = await fightHitGoldenDirector();
      addTearDown(director.dispose);
      stageFightHitProof(director);
      final world = director.spatial!;
      final pills = world.floaters.where(
        (f) => f.placement == CombatFloaterPlacement.unitPill,
      );
      expect(pills.length, greaterThanOrEqualTo(4));
      expect(
        pills.any((f) => f.text.contains('+14') || f.text.contains('+9')),
        isTrue,
      );
      expect(pills.any((f) => f.text.contains('-11')), isTrue);
      final hit18 = world.floaters.where(
        (f) => f.text.contains('18') && !f.text.contains('CRIT'),
      );
      expect(hit18, isNotEmpty);
      expect(hit18.first.placement, CombatFloaterPlacement.unitPill);
      expect(hit18.first.text, isNot(contains('A ')));
      final dodge = world.floaters.where((f) => f.text == 'DODGE');
      expect(dodge.single.placement, CombatFloaterPlacement.unitPill);
      final gold = world.floaters.where((f) => f.text.contains('3g'));
      expect(gold, isNotEmpty);
      expect(gold.first.placement, CombatFloaterPlacement.gutterParty);
      expect(gold.first.x, CombatFloaterLayout.laneLeftX);
      expect(
        world.floaters
            .where((f) => f.text.contains('3g'))
            .every((f) => f.placement.isGutter),
        isTrue,
        reason: 'loot stays in the party gutter',
      );
    },
  );

  test(
    'reconcileWorldFloaters parks legacy world-space damage on the actor',
    () {
      final world = SpatialWorld(
        map: TileMap(
          cols: 16,
          rows: 16,
          tiles: List.filled(16 * 16, TileKind.floor),
          spawnPoints: const [(2, 2)],
          exitPoint: (14, 14),
          enemySpawns: const [(8, 8)],
        ),
        heroes: const [],
        enemies: const [],
        projectiles: const [],
        groundLoot: const [],
        isTreasure: false,
      );
      world.floaters.add(
        SpatialFloater(
          x: 8.2,
          y: 7.5,
          text: '42',
          argb: SpatialCombat.floaterDamage,
        ),
      );
      SpatialCombat.reconcileWorldFloaters(world);
      expect(world.floaters.single.placement, CombatFloaterPlacement.unitPill);
      expect(world.floaters.single.x, closeTo(8.2, 0.01));
      expect(world.floaters.single.y, closeTo(7.5 - 0.45, 0.01));
    },
  );
}
