import 'dart:ui' as ui;

import '../../models/hero.dart';
import '../body_family.dart';
import 'lpc_frame_catalog.dart';
import 'lpc_gear_layers.dart';
import 'lpc_gear_tier.dart';
import 'lpc_layer_cache.dart';

/// Merge LPC tier-frame paths into the dungeon / fight image map.
abstract final class LpcFightBodyArt {
  static List<String> partyFramePaths(Iterable<PartyHero> heroes) {
    return LpcFrameCatalog.pathsForParty(heroes);
  }

  /// Fast merge when the debug flag turns on mid-fight (idle composite only).
  static List<String> idlePathsForParty(Iterable<PartyHero> heroes) {
    final out = <String>[];
    for (final hero in heroes) {
      final family = BodyFamilyCatalog.familyFor(hero);
      if (!LpcFrameCatalog.hasTierFrames(family)) continue;
      out.addAll(
        LpcFrameCatalog.pathsForIdleTier(
          LpcGearTierResolver.forHero(hero),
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
      if (LpcFrameCatalog.drawsHeroInFight(h)) return true;
    }
    return false;
  }

  /// Pre-bake layer stacks so rogue/healer/warrior rigs do not flash on first frame.
  static Future<void> warmLayerBakesForParty(Iterable<PartyHero> heroes) async {
    for (final h in heroes) {
      if (LpcGearLayers.supports(BodyFamilyCatalog.familyFor(h))) {
        await LpcLayerCache.ensure(h);
      }
    }
  }
}