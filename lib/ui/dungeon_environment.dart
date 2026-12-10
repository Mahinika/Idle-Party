import 'package:flutter/material.dart';

import '../models/zone_art.dart';
import '../spatial/spatial_combat.dart';
import '../spatial/tile_map.dart';

/// Visual theme for dungeon combat maps (all catalog zones).
abstract final class DungeonEnvironment {
  /// Deep void behind carved space — not walkable brick fill.
  static Color ambient(String dungeonId) => ZoneArt.byId(dungeonId).ambient;

  /// Soft full-frame wash so each dungeon reads differently.
  static Color atmosphereWash(String dungeonId) {
    final base = _colorblindSplit(ZoneArt.byId(dungeonId).wash);
    final a = base.a;
    if (a <= 0) return base;
    // Nudge alpha on phone so neighboring caves read apart at a glance.
    final boost = dungeonId == 'sandy'
        ? 1.10
        : dungeonId == 'goblin'
        ? 1.32
        : 1.26;
    final cap = switch (dungeonId) {
      'sandy' => 0.42,
      'goblin' => 0.68,
      _ => 0.62,
    };
    return base.withValues(alpha: (a * boost).clamp(0.0, cap));
  }

  /// Fight HUD stripe — same hue family as the in-cave wash.
  static Color hudZoneAccent(String dungeonId) {
    final wash = atmosphereWash(dungeonId);
    return wash.withValues(alpha: 0.92);
  }

  /// Per-tile mute + zone tint so Kenney floors sit in the painted cave.
  static Color floorBlend(String dungeonId) =>
      _colorblindSplit(ZoneArt.byId(dungeonId).floorBlend);

  /// Opaque tint mixed into combat projectiles so bolts read with the zone.
  static Color projectileTint(String dungeonId) =>
      ZoneArt.byId(dungeonId).projectileTint;

  /// Dim corridors vs room floors.
  static Color corridorShade(String dungeonId) =>
      ZoneArt.byId(dungeonId).corridorShade;

  /// Green-heavy washes shift toward cyan so they stay apart from red caves.
  static Color _colorblindSplit(Color c) {
    if (!SpatialCombat.colorblindMode) return c;
    final argb = c.toARGB32();
    final a = (argb >> 24) & 0xFF;
    final r = (argb >> 16) & 0xFF;
    final g = (argb >> 8) & 0xFF;
    final b = argb & 0xFF;
    if (g <= r + 12 || g < b) return c;
    final nb = (b + 80).clamp(0, 255);
    final ng = (g * 0.72).round().clamp(0, 255);
    return Color.fromARGB(a, r, ng, nb);
  }

  /// Soft oval under floor props — sand-brown in Sandy so clutter lifts.
  static Color propShadow(String dungeonId) =>
      dungeonId == 'sandy' ? const Color(0x66402814) : const Color(0x66000000);

  /// Wall face. A darker shade of that zone's floor, not one shared grey.
  /// Sandy stays warm bone (R > B) and darker than the sand tile.
  /// Sandy, crypt (dead), lava (hell) and cave (crystal) use [IdlePalette]
  /// shades; the other zones are not moved to the palette yet.
  static Color wallShade(String dungeonId) => switch (dungeonId) {
    'sandy' => const Color(0xE074472A),
    'goblin' => const Color(0xE03A2C14),
    'king' => const Color(0xE02A3048),
    'underworld' => const Color(0xE0221430),
    'dead' => const Color(0xE01E3228),
    'hell' => const Color(0xE022090A),
    'crystal' => const Color(0xE01A2A48),
    'tide' => const Color(0xE0102C30),
    'ember' => const Color(0xE0281408),
    'grove' => const Color(0xE0182C14),
    'storm' => const Color(0xE0181630),
    'rime' => const Color(0xE0203840),
    'fen' => const Color(0xE020280C),
    'brass' => const Color(0xE038240C),
    'veil' => const Color(0xE0281830),
    _ => const Color(0xE0201814),
  };

  /// Edge vignette; Sandy stays open so sandstone reads. Other zones tint
  /// the frame with their wash so a black rim does not flatten every cave.
  static List<Color> vignetteColors(String dungeonId) {
    if (dungeonId == 'sandy') {
      return const [Color(0x00000000), Color(0x28080502), Color(0x66080502)];
    }
    final art = ZoneArt.byId(dungeonId);
    final wash = atmosphereWash(dungeonId);
    int ch(Color c, int shift) => (c.toARGB32() >> shift) & 0xFF;
    int mix(int w, int a, double t) =>
        (w * t + a * (1 - t)).round().clamp(0, 255);
    final midR = mix(ch(wash, 16), ch(art.ambient, 16), 0.35);
    final midG = mix(ch(wash, 8), ch(art.ambient, 8), 0.35);
    final midB = mix(ch(wash, 0), ch(art.ambient, 0), 0.35);
    final edgeR = mix(ch(wash, 16), ch(art.ambient, 16), 0.12);
    final edgeG = mix(ch(wash, 8), ch(art.ambient, 8), 0.12);
    final edgeB = mix(ch(wash, 0), ch(art.ambient, 0), 0.12);
    return [
      const Color(0x00000000),
      Color.fromARGB(0x38, midR, midG, midB),
      Color.fromARGB(0x90, edgeR, edgeG, edgeB),
    ];
  }

  static bool isTorchProp(MapPropKind kind) =>
      kind == MapPropKind.torch || kind == MapPropKind.torchAlt;

  /// Rare luminance jitter (not a checkerboard).
  static Color floorNoise(int x, int y, int seed) {
    final h = x * 73856093 ^ y * 19349663 ^ seed;
    final v = ((h % 7) + 7) % 7; // 0..6
    if (v == 0) return const Color(0x10000000);
    if (v == 1) return const Color(0x0CFFFFFF);
    return const Color(0x00000000);
  }

  static bool isCarved(TileKind kind) => kind != TileKind.wall;

  static bool wallTouchesCarved(TileMap map, int x, int y) {
    for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      if (isCarved(map.at(x + d.$1, y + d.$2))) return true;
    }
    return false;
  }

  static bool inChamber(TileMap map, int x, int y) {
    for (final c in map.chambers) {
      if (c.containsTile(x, y)) return true;
    }
    return false;
  }

  /// True when the gate sits in an east–west corridor (door should rotate).
  static bool gateRunsEastWest(TileMap map, int x, int y) {
    var lr = 0;
    var ud = 0;
    if (isCarved(map.at(x - 1, y))) lr++;
    if (isCarved(map.at(x + 1, y))) lr++;
    if (isCarved(map.at(x, y - 1))) ud++;
    if (isCarved(map.at(x, y + 1))) ud++;
    return lr >= ud;
  }
}
