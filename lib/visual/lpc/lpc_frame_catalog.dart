import '../../models/hero.dart';
import '../body_family.dart';
import 'lpc_gear_layers.dart';
import 'lpc_gear_tier.dart';

/// Restyled LPC composite frames (tier atlases per [BodyFamily]).
///
/// Warrior and mage ship tier frames. Rogue and healer use per-slot layer
/// bakes when available; without a frame the fight painter falls back to
/// the cutout rig.
abstract final class LpcFrameCatalog {
  static const frameWidth = 128;
  static const frameHeight = 128;

  /// Families with shipped LPC tier frame atlases.
  static const tierFrameFamilies = <BodyFamily>{
    BodyFamily.warrior,
    BodyFamily.mage,
  };

  static bool hasTierFrames(BodyFamily family) =>
      tierFrameFamilies.contains(family);

  /// @deprecated Use [hasTierFrames].
  static bool supports(BodyFamily family) => hasTierFrames(family);

  static bool supportsHero(PartyHero hero) =>
      hasTierFrames(BodyFamilyCatalog.familyFor(hero));

  /// Families the LPC fight painter may draw when art exists.
  static bool drawsFamily(BodyFamily family) =>
      hasTierFrames(family) || LpcGearLayers.supports(family);

  static bool drawsHeroInFight(PartyHero hero) =>
      drawsFamily(BodyFamilyCatalog.familyFor(hero));

  static String framesDirFor(BodyFamily family) =>
      'assets/custom/char/${family.name}/lpc/frames';

  /// Prototype animation stems (file names use `attack`, not `slash`).
  static const frameCounts = <String, int>{
    'idle': 2,
    'walk': 8,
    'attack': 6,
    'block': 5,
    'dodge': 6,
    'parry': 5,
    'hurt': 4,
    'death': 7,
  };

  /// The mage attack is the 7-frame LPC spellcast.
  static const _mageFrameCounts = <String, int>{
    'idle': 2,
    'walk': 8,
    'attack': 7,
    'block': 5,
    'dodge': 6,
    'parry': 5,
    'hurt': 4,
    'death': 7,
  };

  static Map<String, int> frameCountsFor(BodyFamily family) =>
      family == BodyFamily.mage ? _mageFrameCounts : frameCounts;

  static int frameCount(
    String stem, {
    BodyFamily family = BodyFamily.warrior,
  }) {
    if (stem == 'cast' && family == BodyFamily.mage) {
      return frameCountsFor(family)['attack']!;
    }
    return frameCountsFor(family)[stem] ?? 1;
  }

  /// Bodies with a shipped LPC spellcast clip (tier composites or layer bake).
  static bool hasCastClip(BodyFamily family) => switch (family) {
    BodyFamily.mage || BodyFamily.healer => true,
    BodyFamily.warrior || BodyFamily.rogue => false,
  };

  /// On-disk tier file stem (`mage` spellcast lives under `attack_*`).
  static String _tierStem(String stem, {BodyFamily family = BodyFamily.warrior}) {
    if (stem == 'cast' && family == BodyFamily.mage) return 'attack';
    return stem;
  }

  static String framePath({
    required LpcGearTier tier,
    required String stem,
    required int frameIndex,
    BodyFamily family = BodyFamily.warrior,
  }) {
    final folder = LpcGearTierResolver.folder(tier);
    final fileStem = _tierStem(stem, family: family);
    final clamped = frameIndex.clamp(0, frameCount(stem, family: family) - 1);
    return '${framesDirFor(family)}/${folder}_${fileStem}_$clamped.png';
  }

  /// Doll / roster idle preview — avoid loading every animation stem.
  static List<String> pathsForIdleTier(
    LpcGearTier tier, {
    BodyFamily family = BodyFamily.warrior,
  }) {
    return [
      for (var i = 0; i < frameCount('idle', family: family); i++)
        framePath(tier: tier, stem: 'idle', frameIndex: i, family: family),
    ];
  }

  static List<String> pathsForTier(
    LpcGearTier tier, {
    BodyFamily family = BodyFamily.warrior,
  }) {
    final out = <String>[];
    frameCountsFor(family).forEach((stem, n) {
      for (var i = 0; i < n; i++) {
        out.add(
          framePath(tier: tier, stem: stem, frameIndex: i, family: family),
        );
      }
    });
    return out;
  }

  /// Only preload tiers worn by LPC tier-frame families when the flag is on.
  static List<String> pathsForParty(Iterable<PartyHero> heroes) {
    final out = <String>{};
    for (final hero in heroes) {
      final family = BodyFamilyCatalog.familyFor(hero);
      if (!hasTierFrames(family)) continue;
      out.addAll(
        pathsForTier(LpcGearTierResolver.forHero(hero), family: family),
      );
    }
    return out.toList();
  }

  static List<String> allAssetPaths({
    Iterable<LpcGearTier> tiers = LpcGearTier.values,
    BodyFamily family = BodyFamily.warrior,
  }) {
    final out = <String>[];
    for (final tier in tiers) {
      out.addAll(pathsForTier(tier, family: family));
    }
    return out;
  }
}