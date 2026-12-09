import '../../models/hero.dart';
import '../body_family.dart';
import 'lpc_gear_layers.dart';
import 'lpc_warrior_tier.dart';

/// Restyled LPC composite frames (debug-only fight art).
///
/// Warrior and mage have frames. Other families keep the rig. The class
/// keeps its warrior name so the older tests and call sites stay put.
abstract final class LpcWarriorCatalog {
  static const root = 'assets/custom/char/warrior/lpc';
  static const framesDir = '$root/frames';
  static const frameWidth = 128;
  static const frameHeight = 128;

  /// Families with shipped LPC frames.
  static const families = <BodyFamily>{BodyFamily.warrior, BodyFamily.mage};

  static bool supports(BodyFamily family) => families.contains(family);

  static bool supportsHero(PartyHero hero) =>
      supports(BodyFamilyCatalog.familyFor(hero));

  /// Families the LPC fight painter can draw: tier frames (warrior, mage)
  /// or per-slot layer bakes (warrior, rogue, healer).
  static bool drawsFamily(BodyFamily family) =>
      supports(family) || LpcGearLayers.supports(family);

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
  }) => frameCountsFor(family)[stem] ?? 1;

  static String framePath({
    required LpcWarriorGearTier tier,
    required String stem,
    required int frameIndex,
    BodyFamily family = BodyFamily.warrior,
  }) {
    final folder = LpcWarriorGearTierResolver.folder(tier);
    final clamped = frameIndex.clamp(0, frameCount(stem, family: family) - 1);
    return '${framesDirFor(family)}/${folder}_${stem}_$clamped.png';
  }

  /// Doll / roster idle preview — avoid loading every animation stem.
  static List<String> pathsForIdleTier(
    LpcWarriorGearTier tier, {
    BodyFamily family = BodyFamily.warrior,
  }) {
    return [
      for (var i = 0; i < frameCount('idle', family: family); i++)
        framePath(tier: tier, stem: 'idle', frameIndex: i, family: family),
    ];
  }

  static List<String> pathsForTier(
    LpcWarriorGearTier tier, {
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

  /// Only preload tiers worn by LPC families in the party when the flag is on.
  static List<String> pathsForParty(Iterable<PartyHero> heroes) {
    final out = <String>{};
    for (final hero in heroes) {
      final family = BodyFamilyCatalog.familyFor(hero);
      if (!supports(family)) continue;
      out.addAll(
        pathsForTier(LpcWarriorGearTierResolver.forHero(hero), family: family),
      );
    }
    return out.toList();
  }

  static List<String> allAssetPaths({
    Iterable<LpcWarriorGearTier> tiers = LpcWarriorGearTier.values,
    BodyFamily family = BodyFamily.warrior,
  }) {
    final out = <String>[];
    for (final tier in tiers) {
      out.addAll(pathsForTier(tier, family: family));
    }
    return out;
  }
}
