import '../../models/hero.dart';
import '../body_family.dart';
import 'lpc_warrior_tier.dart';

/// Restyled LPC composite frames (prototype `frames/`).
abstract final class LpcWarriorCatalog {
  static const root = 'assets/custom/char/warrior/lpc';
  static const framesDir = '$root/frames';
  static const frameWidth = 128;
  static const frameHeight = 128;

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

  static int frameCount(String stem) => frameCounts[stem] ?? 1;

  static String framePath({
    required LpcWarriorGearTier tier,
    required String stem,
    required int frameIndex,
  }) {
    final folder = LpcWarriorGearTierResolver.folder(tier);
    final clamped = frameIndex.clamp(0, frameCount(stem) - 1);
    return '$framesDir/${folder}_${stem}_$clamped.png';
  }

  /// Doll / roster idle preview — avoid loading every animation stem.
  static List<String> pathsForIdleTier(LpcWarriorGearTier tier) {
    return [
      for (var i = 0; i < frameCount('idle'); i++)
        framePath(tier: tier, stem: 'idle', frameIndex: i),
    ];
  }

  static List<String> pathsForTier(LpcWarriorGearTier tier) {
    final folder = LpcWarriorGearTierResolver.folder(tier);
    final out = <String>[];
    for (final stem in frameCounts.keys) {
      final n = frameCounts[stem]!;
      for (var i = 0; i < n; i++) {
        out.add('$framesDir/${folder}_${stem}_$i.png');
      }
    }
    return out;
  }

  /// Only preload tiers worn by warriors in the party when the flag is on.
  static List<String> pathsForParty(Iterable<PartyHero> heroes) {
    final out = <String>{};
    for (final hero in heroes) {
      if (BodyFamilyCatalog.familyFor(hero) != BodyFamily.warrior) continue;
      out.addAll(
        pathsForTier(LpcWarriorGearTierResolver.forHero(hero)),
      );
    }
    return out.toList();
  }

  static List<String> allAssetPaths({
    Iterable<LpcWarriorGearTier> tiers = LpcWarriorGearTier.values,
  }) {
    final out = <String>[];
    for (final tier in tiers) {
      out.addAll(pathsForTier(tier));
    }
    return out;
  }

}