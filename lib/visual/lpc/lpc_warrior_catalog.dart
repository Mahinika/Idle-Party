import 'lpc_warrior_tier.dart';

/// LPC-layout warrior sheets under `assets/custom/char/warrior/lpc/`.
abstract final class LpcWarriorCatalog {
  static const root = 'assets/custom/char/warrior/lpc';
  static const frameWidth = 128;
  static const frameHeight = 128;
  static const framesPerAnim = 2;

  static const anims = <String>[
    'idle',
    'walk',
    'slash',
    'hit',
    'death',
    'block',
    'dodge',
    'parry',
    'victory',
  ];

  /// Back → front draw stack.
  static const layerOrder = <String>[
    'back_cape',
    'body',
    'undershirt',
    'feet',
    'legs',
    'chest',
    'belt',
    'hands',
    'shoulders',
    'head',
    'hair_beard',
    'helmet',
    'helmet_mask',
    'front_cape',
    'off_hand',
    'main_hand',
    'effects',
  ];

  static const requiredLayers = <String>{
    'body',
    'undershirt',
  };

  static String sheetPath({
    required LpcWarriorGearTier tier,
    required String layer,
    required String anim,
  }) =>
      '$root/${LpcWarriorGearTierResolver.folder(tier)}/${layer}_$anim.png';

  static List<String> allAssetPaths({
    Iterable<LpcWarriorGearTier> tiers = LpcWarriorGearTier.values,
  }) {
    final out = <String>[manifestPath];
    for (final tier in tiers) {
      for (final anim in anims) {
        for (final layer in layerOrder) {
          out.add(
            sheetPath(tier: tier, layer: layer, anim: anim),
          );
        }
      }
    }
    return out;
  }

  static const manifestPath = '$root/manifest.json';
}