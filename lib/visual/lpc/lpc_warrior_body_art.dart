import 'dart:ui' as ui;

import '../../models/hero.dart';
import '../body_family.dart';
import 'lpc_warrior_catalog.dart';
import 'lpc_warrior_tier.dart';

/// Merge LPC composite frames into the dungeon / fight image map.
abstract final class LpcWarriorBodyArt {
  static List<String> partyFramePaths(Iterable<PartyHero> heroes) {
    return LpcWarriorCatalog.pathsForParty(heroes);
  }

  /// Fast merge when the debug flag turns on mid-fight (idle composite only).
  static List<String> idlePathsForParty(Iterable<PartyHero> heroes) {
    final out = <String>[];
    for (final hero in heroes) {
      final family = BodyFamilyCatalog.familyFor(hero);
      if (!LpcWarriorCatalog.supports(family)) continue;
      out.addAll(
        LpcWarriorCatalog.pathsForIdleTier(
          LpcWarriorGearTierResolver.forHero(hero),
          family: family,
        ),
      );
    }
    return out;
  }

  static List<String> pathsMissingFrom(
    Map<String, ui.Image> loaded,
    Iterable<PartyHero> heroes, {
    bool idleOnly = false,
  }) {
    final want = (idleOnly ? idlePathsForParty(heroes) : partyFramePaths(heroes))
        .toSet();
    return [for (final p in want) if (!loaded.containsKey(p)) p];
  }

  static Future<int> loadMissingInto(
    Map<String, ui.Image> target,
    Iterable<PartyHero> heroes, {
    required Future<ui.Image?> Function(String path, {int targetWidth}) load,
    int targetWidth = 128,
    bool idleOnly = false,
  }) async {
    final missing = pathsMissingFrom(target, heroes, idleOnly: idleOnly);
    var added = 0;
    for (final path in missing) {
      final image = await load(path, targetWidth: targetWidth);
      if (image != null) {
        target[path] = image;
        added++;
      }
    }
    return added;
  }

  static bool partyNeedsLpc(Iterable<PartyHero> heroes) {
    for (final h in heroes) {
      if (LpcWarriorCatalog.supportsHero(h)) return true;
    }
    return false;
  }
}