import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/gear/gear_bis_planner.dart';
import 'package:idle_party/models/enemy.dart';
import 'package:idle_party/spatial/spatial_combat.dart';
import 'package:idle_party/spatial/tile_map.dart';

/// Walk steps from (x, y) over walkable tiles; -1 when unreachable.
List<int> _stepsFrom(TileMap map, Set<int> open, int x, int y) {
  final dist = List<int>.filled(map.cols * map.rows, -1);
  final queue = <int>[y * map.cols + x];
  dist[queue.first] = 0;
  for (var i = 0; i < queue.length; i++) {
    final cur = queue[i];
    final cx = cur % map.cols;
    final cy = cur ~/ map.cols;
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      final nx = cx + dx;
      final ny = cy + dy;
      if (!map.inBounds(nx, ny) || !map.isWalkable(nx, ny, openGateIds: open)) {
        continue;
      }
      final n = ny * map.cols + nx;
      if (dist[n] >= 0) continue;
      dist[n] = dist[cur] + 1;
      queue.add(n);
    }
  }
  return dist;
}

void main() {
  test('first awake pack starts a short walk from the party', () {
    for (final day in [4, 5, 6, 7, 8]) {
      final state = GameLogic.createInitialState(now: DateTime(2026, 7, day));
      final world = SpatialCombat.build(state, pullFirstPack: true);
      final map = world.map;
      final firstCombat = map.chambers.length <= 1 ? 0 : 1;
      final pack = [
        for (final e in world.enemies)
          if (e.chamberIndex == firstCombat &&
              e.role != EnemyRole.boss &&
              !e.dormant)
            e,
      ];
      expect(pack, isNotEmpty, reason: 'day $day');
      final hero = world.heroes.first;
      final dist = _stepsFrom(
        map,
        world.openGateIds,
        hero.x.floor(),
        hero.y.floor(),
      );
      var nearest = 1 << 30;
      for (final e in pack) {
        final d = dist[e.y.floor() * map.cols + e.x.floor()];
        expect(d, greaterThan(0), reason: 'day $day: enemy must be reachable');
        expect(map.isSpawnable(e.x.floor(), e.y.floor()), isTrue);
        if (d < nearest) nearest = d;
      }
      expect(
        nearest,
        lessThanOrEqualTo(SpatialCombat.firstPackMaxSteps + 3),
        reason: 'day $day: first enemy should be a short walk away',
      );
      for (final e in pack) {
        for (final (sx, sy) in map.spawnPoints) {
          final dx = (e.x.floor() - sx).abs();
          final dy = (e.y.floor() - sy).abs();
          expect(
            dx > 2 || dy > 2,
            isTrue,
            reason: 'day $day: enemy must not sit on the party spawn',
          );
        }
      }
    }
  });

  test('offline builds keep the old pack layout', () {
    final state = GameLogic.createInitialState(now: DateTime(2026, 7, 4));
    final plain = SpatialCombat.build(state);
    final again = SpatialCombat.build(state);
    for (var i = 0; i < plain.enemies.length; i++) {
      expect(plain.enemies[i].x, again.enemies[i].x);
      expect(plain.enemies[i].y, again.enemies[i].y);
    }
    final pulled = SpatialCombat.build(state, pullFirstPack: true);
    var moved = false;
    for (var i = 0; i < plain.enemies.length; i++) {
      if (plain.enemies[i].y != pulled.enemies[i].y ||
          plain.enemies[i].x != pulled.enemies[i].x) {
        moved = true;
      }
    }
    expect(moved, isTrue, reason: 'live build pulls the first pack');
  });

  test('batched auto-equip toast line', () {
    expect(GearBiSPlanner.batchedWornLine(0, 10), '');
    expect(GearBiSPlanner.batchedWornLine(1, 0), 'Equipped 1 item');
    expect(
      GearBiSPlanner.batchedWornLine(3, 42),
      'Equipped 3 items · Score +42 better',
    );
  });
}
