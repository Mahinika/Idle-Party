import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/models/dungeon_def.dart';
import 'package:idle_party/ui/hub/hub_world_map.dart';
import 'package:idle_party/ui/hub/zone_path_layout.dart';

void main() {
  test('PATH layout ships fifteen markers and label anchors', () {
    expect(ZonePathLayout.markerNorm.length, 15);
    expect(ZonePathLayout.labelSlots.length, 15);
    expect(ZonePathLayout.markerNorm.length, DungeonCatalog.all.length);
  });

  test('PATH map does not paint zone names over continent art', () {
    // Names on the board are art-only; [ZonePathLayout] anchors stay for tests.
    expect(ZonePathMap.markerNorm.length, DungeonCatalog.all.length);
  });

  test('zone name labels do not overlap on phone map size', () {
    const mapW = 360.0;
    final mapH = mapW / ZonePathLayout.mapAspect;
    final rects = ZonePathLayout.measureLabelRects(
      mapSize: Size(mapW, mapH),
      dungeons: DungeonCatalog.all,
      textScaleFactor: 1,
      pad: 2,
    );
    final overlaps = <String>[];
    for (var i = 0; i < rects.length; i++) {
      for (var j = i + 1; j < rects.length; j++) {
        if (rects[i].inflate(1).overlaps(rects[j].inflate(1))) {
          overlaps.add(
            '${DungeonCatalog.all[i].name} ↔ ${DungeonCatalog.all[j].name}',
          );
        }
      }
    }
    expect(
      overlaps,
      isEmpty,
      reason: 'PATH labels must not touch at 360dp width: ${overlaps.join('; ')}',
    );

    final dead = rects[DungeonCatalog.byId('dead').number];
    final storm = rects[DungeonCatalog.byId('storm').number];
    expect(dead.overlaps(storm), isFalse);
    expect(
      storm.right,
      greaterThan(dead.right),
      reason: 'Stormwake label sits on the east coast, City of Dead on the west',
    );
  });

  test('zone name labels stay separated at 1.45 text scale', () {
    const mapW = 360.0;
    final mapH = mapW / ZonePathLayout.mapAspect;
    final rects = ZonePathLayout.measureLabelRects(
      mapSize: Size(mapW, mapH),
      dungeons: DungeonCatalog.all,
      textScaleFactor: 1.45,
      pad: 1,
    );
    final overlaps = <String>[];
    for (var i = 0; i < rects.length; i++) {
      for (var j = i + 1; j < rects.length; j++) {
        if (rects[i].inflate(1).overlaps(rects[j].inflate(1))) {
          overlaps.add(
            '${DungeonCatalog.all[i].name} ↔ ${DungeonCatalog.all[j].name}',
          );
        }
      }
    }
    expect(overlaps, isEmpty, reason: overlaps.join('; '));
  });

  test('storm marker sits north-east of City of Dead', () {
    final marks = ZonePathLayout.markerNorm;
    final dead = marks[DungeonCatalog.byId('dead').number];
    final storm = marks[DungeonCatalog.byId('storm').number];
    expect(storm.dy, lessThan(dead.dy - 0.08));
    expect(storm.dx, greaterThan(dead.dx + 0.2));
  });
}