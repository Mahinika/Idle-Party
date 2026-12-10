import '../../models/hero.dart';
import '../body_family.dart';
import 'lpc_frame_catalog.dart';
import 'lpc_gear_tier.dart';

export 'lpc_frame_catalog.dart' show LpcFrameCatalog;

@Deprecated('Use LpcFrameCatalog')
abstract final class LpcWarriorCatalog {
  static const frameWidth = LpcFrameCatalog.frameWidth;
  static const frameHeight = LpcFrameCatalog.frameHeight;

  static bool supports(BodyFamily family) => LpcFrameCatalog.supports(family);

  static bool supportsHero(PartyHero hero) => LpcFrameCatalog.supportsHero(hero);

  static bool drawsFamily(BodyFamily family) =>
      LpcFrameCatalog.drawsFamily(family);

  static bool drawsHeroInFight(PartyHero hero) =>
      LpcFrameCatalog.drawsHeroInFight(hero);

  static Map<String, int> frameCountsFor(BodyFamily family) =>
      LpcFrameCatalog.frameCountsFor(family);

  static int frameCount(
    String stem, {
    BodyFamily family = BodyFamily.warrior,
  }) =>
      LpcFrameCatalog.frameCount(stem, family: family);

  static String framePath({
    required LpcGearTier tier,
    required String stem,
    required int frameIndex,
    BodyFamily family = BodyFamily.warrior,
  }) =>
      LpcFrameCatalog.framePath(
        tier: tier,
        stem: stem,
        frameIndex: frameIndex,
        family: family,
      );

  static List<String> pathsForIdleTier(
    LpcGearTier tier, {
    BodyFamily family = BodyFamily.warrior,
  }) =>
      LpcFrameCatalog.pathsForIdleTier(tier, family: family);

  static List<String> pathsForTier(
    LpcGearTier tier, {
    BodyFamily family = BodyFamily.warrior,
  }) =>
      LpcFrameCatalog.pathsForTier(tier, family: family);

  static List<String> pathsForParty(Iterable<PartyHero> heroes) =>
      LpcFrameCatalog.pathsForParty(heroes);

  static List<String> allAssetPaths({
    Iterable<LpcGearTier> tiers = LpcGearTier.values,
    BodyFamily family = BodyFamily.warrior,
  }) =>
      LpcFrameCatalog.allAssetPaths(tiers: tiers, family: family);
}