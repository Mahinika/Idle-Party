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
      world.floaters.every((f) => f.placement.isGutter),
      isTrue,
      reason: 'numeric heal/hit use side gutters, not on the actor',
    );
    expect(world.floaters[0].x, CombatFloaterLayout.laneLeftX);
    expect(world.floaters[1].x, CombatFloaterLayout.laneRightX);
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
      final gutters = world.floaters.where((f) => f.placement.isGutter);
      expect(gutters.length, greaterThanOrEqualTo(4));
      expect(
        gutters.any((f) => f.text.contains('+14') || f.text.contains('+9')),
        isTrue,
      );
      expect(gutters.any((f) => f.text.contains('-11')), isTrue);
      final hit18 = world.floaters.where(
        (f) => f.text.contains('18') && !f.text.contains('CRIT'),
      );
      expect(hit18, isNotEmpty);
      expect(hit18.first.placement.isGutter, isTrue);
      expect(hit18.first.placement.isGutter, isTrue);
      final dodge = world.floaters.where((f) => f.text == 'DODGE');
      expect(dodge.single.placement.isGutter, isTrue);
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
      expect(world.floaters.single.placement.isGutter, isTrue);
      expect(world.floaters.single.x, CombatFloaterLayout.laneRightX);
    },
  );
}
