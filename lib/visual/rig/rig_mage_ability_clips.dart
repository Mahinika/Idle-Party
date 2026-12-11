import 'rig_clips.dart';

/// Per-spell mage poses keyed by [AbilityId.name] (Arcane, Fire, Frost specs).
///
/// Generic [RigClips.cast] is the fallback when a row is missing; each spell here
/// should read differently on the cutout rig (no shared generic cast look).
abstract final class RigMageAbilityClips {
  static const frostbolt = RigClip(
    name: 'frostbolt',
    length: 0.72,
    keys: [
      RigKey(0),
      RigKey(0.45, rootX: 3, bones: {
        'torso': -10,
        'head': -6,
        'upper_r': -52,
        'fore_r': -8,
        'upper_l': 18,
        'fore_l': 12,
      }),
      RigKey(1),
    ],
  );

  static const arcaneBarrage = RigClip(
    name: 'arcaneBarrage',
    length: 0.55,
    keys: [
      RigKey(0),
      RigKey(0.3, rootY: -2, bones: {
        'torso': -4,
        'upper_l': 48,
        'upper_r': -48,
        'fore_l': 8,
        'fore_r': -8,
      }),
      RigKey(0.55, rootY: 2, bones: {
        'torso': 6,
        'upper_l': -22,
        'upper_r': -22,
        'fore_l': -20,
        'fore_r': -20,
      }),
      RigKey(1),
    ],
  );

  static const fireball = RigClip(
    name: 'fireball',
    length: 0.7,
    keys: [
      RigKey(0),
      RigKey(0.35, rootY: -3, bones: {
        'torso': -8,
        'upper_r': -38,
        'fore_r': -28,
        'upper_l': 24,
      }),
      RigKey(0.55, rootX: 4, bones: {
        'torso': 4,
        'upper_r': -58,
        'fore_r': -6,
        'upper_l': 8,
      }),
      RigKey(1),
    ],
  );

  static const arcaneBlast = RigClip(
    name: 'arcaneBlast',
    length: 0.5,
    keys: [
      RigKey(0),
      RigKey(0.42, rootX: 2, bones: {
        'torso': -6,
        'upper_l': -24,
        'upper_r': -24,
        'fore_l': -22,
        'fore_r': -22,
      }),
      RigKey(1),
    ],
  );

  static const iceLance = RigClip(
    name: 'iceLance',
    length: 0.38,
    keys: [
      RigKey(0),
      RigKey(0.4, rootX: 5, bones: {
        'torso': 4,
        'upper_r': -44,
        'fore_r': -4,
        'upper_l': -6,
      }),
      RigKey(1),
    ],
  );

  static const livingBomb = RigClip(
    name: 'livingBomb',
    length: 0.62,
    keys: [
      RigKey(0),
      RigKey(0.4, rootY: -2, bones: {
        'torso': -6,
        'upper_l': 32,
        'upper_r': 28,
        'fore_l': -18,
        'fore_r': 16,
      }),
      RigKey(1),
    ],
  );

  static const blastWave = RigClip(
    name: 'blastWave',
    length: 0.65,
    keys: [
      RigKey(0),
      RigKey(0.38, rootY: 3, bones: {
        'torso': 10,
        'upper_l': 42,
        'upper_r': -42,
        'fore_l': 12,
        'fore_r': -12,
      }),
      RigKey(1),
    ],
  );

  static const flamestrike = RigClip(
    name: 'flamestrike',
    length: 0.75,
    keys: [
      RigKey(0),
      RigKey(0.35, rootY: -5, bones: {
        'torso': -8,
        'upper_l': 40,
        'upper_r': -36,
      }),
      RigKey(0.6, rootY: 6, bones: {
        'torso': 12,
        'upper_l': -14,
        'upper_r': 14,
        'fore_l': 20,
        'fore_r': -20,
      }),
      RigKey(1),
    ],
  );

  static const blink = RigClip(
    name: 'blink',
    length: 0.4,
    keys: [
      RigKey(0),
      RigKey(0.35, rootY: 10, bones: {
        'torso': 16,
        'head': 8,
        'upper_l': -20,
        'upper_r': 20,
        'thigh_l': 12,
        'thigh_r': 12,
      }),
      RigKey(1),
    ],
  );

  static const combustion = RigClip(
    name: 'combustion',
    length: 0.8,
    keys: [
      RigKey(0),
      RigKey(0.45, rootY: -4, bones: {
        'torso': -12,
        'head': -8,
        'upper_l': 44,
        'upper_r': 44,
        'fore_l': -12,
        'fore_r': -12,
      }),
      RigKey(1, rootY: -2, bones: {
        'torso': -8,
        'upper_l': 36,
        'upper_r': 36,
      }),
    ],
  );

  static const pyroblast = RigClip(
    name: 'pyroblast',
    length: 0.95,
    keys: [
      RigKey(0),
      RigKey(0.5, rootY: -6, bones: {
        'torso': -14,
        'head': -10,
        'upper_l': 46,
        'upper_r': 46,
        'fore_l': -24,
        'fore_r': -24,
      }),
      RigKey(0.75, rootX: 2, bones: {
        'torso': 8,
        'upper_l': -20,
        'upper_r': -20,
        'fore_l': -18,
        'fore_r': -18,
      }),
      RigKey(1),
    ],
  );

  static const meteor = RigClip(
    name: 'meteor',
    length: 0.85,
    keys: [
      RigKey(0),
      RigKey(0.4, rootY: -5, bones: {
        'torso': -10,
        'upper_l': 50,
        'upper_r': 50,
        'fore_l': -30,
        'fore_r': -30,
      }),
      RigKey(0.65, rootY: 4, bones: {
        'torso': 8,
        'upper_l': 18,
        'upper_r': 18,
      }),
      RigKey(1),
    ],
  );

  static const arcaneMissiles = RigClip(
    name: 'arcaneMissiles',
    length: 0.58,
    keys: [
      RigKey(0),
      RigKey(0.3, bones: {
        'torso': -4,
        'upper_l': -34,
        'fore_l': -14,
        'upper_r': 10,
      }),
      RigKey(0.55, bones: {
        'torso': -4,
        'upper_r': -34,
        'fore_r': -14,
        'upper_l': 10,
      }),
      RigKey(1),
    ],
  );

  static const arcaneExplosion = RigClip(
    name: 'arcaneExplosion',
    length: 0.68,
    keys: [
      RigKey(0),
      RigKey(0.42, rootY: 2, bones: {
        'torso': 8,
        'upper_l': 38,
        'upper_r': -38,
        'fore_l': 16,
        'fore_r': -16,
      }),
      RigKey(1),
    ],
  );

  static const slow = RigClip(
    name: 'slow',
    length: 0.6,
    keys: [
      RigKey(0),
      RigKey(0.4, rootX: -2, bones: {
        'torso': 4,
        'upper_r': -46,
        'fore_r': -22,
        'upper_l': 6,
      }),
      RigKey(1),
    ],
  );

  static const presenceOfMind = RigClip(
    name: 'presenceOfMind',
    length: 0.65,
    keys: [
      RigKey(0),
      RigKey(0.45, rootY: -3, bones: {
        'torso': -10,
        'head': -12,
        'upper_l': 22,
        'upper_r': -22,
        'fore_l': -36,
        'fore_r': 36,
      }),
      RigKey(1),
    ],
  );

  static const arcanePower = RigClip(
    name: 'arcanePower',
    length: 0.78,
    keys: [
      RigKey(0),
      RigKey(0.42, rootY: -4, bones: {
        'torso': -8,
        'upper_l': 44,
        'upper_r': -44,
        'fore_l': -8,
        'fore_r': 8,
      }),
      RigKey(1, rootY: -2, bones: {
        'upper_l': 32,
        'upper_r': -32,
      }),
    ],
  );

  static const prismaticBarrier = RigClip(
    name: 'prismaticBarrier',
    length: 0.7,
    keys: [
      RigKey(0),
      RigKey(0.4, rootY: -2, bones: {
        'torso': -6,
        'upper_l': -40,
        'fore_l': -36,
        'upper_r': -40,
        'fore_r': -36,
      }),
      RigKey(1, bones: {
        'upper_l': -36,
        'fore_l': -32,
        'upper_r': -36,
        'fore_r': -32,
      }),
    ],
  );

  static const evocation = RigClip(
    name: 'evocation',
    length: 0.9,
    keys: [
      RigKey(0),
      RigKey(0.5, rootY: 4, bones: {
        'torso': 6,
        'head': 6,
        'upper_l': 28,
        'upper_r': 28,
        'fore_l': -40,
        'fore_r': -40,
      }),
      RigKey(1, rootY: 2, bones: {
        'upper_l': 24,
        'upper_r': 24,
        'fore_l': -36,
        'fore_r': -36,
      }),
    ],
  );

  static const coneOfCold = RigClip(
    name: 'coneOfCold',
    length: 0.62,
    keys: [
      RigKey(0),
      RigKey(0.42, rootX: -3, bones: {
        'torso': 6,
        'upper_l': -30,
        'upper_r': -14,
        'fore_l': -12,
        'fore_r': 6,
      }),
      RigKey(1),
    ],
  );

  static const blizzard = RigClip(
    name: 'blizzard',
    length: 0.78,
    keys: [
      RigKey(0),
      RigKey(0.4, rootY: -4, bones: {
        'torso': -6,
        'upper_l': 34,
        'upper_r': 34,
        'fore_l': -14,
        'fore_r': -14,
      }),
      RigKey(0.65, rootY: -2, bones: {
        'upper_l': 26,
        'fore_l': -48,
        'upper_r': 26,
        'fore_r': -48,
      }),
      RigKey(1),
    ],
  );

  static const frostNovaMage = RigClip(
    name: 'frostNovaMage',
    length: 0.6,
    keys: [
      RigKey(0),
      RigKey(0.38, rootY: 2, bones: {
        'torso': 6,
        'upper_l': 46,
        'upper_r': -46,
        'fore_l': 4,
        'fore_r': -4,
      }),
      RigKey(1),
    ],
  );

  static const frostNova = RigClip(
    name: 'frostNova',
    length: 0.58,
    keys: [
      RigKey(0),
      RigKey(0.38, rootY: 1, bones: {
        'torso': 4,
        'upper_l': 44,
        'upper_r': -44,
      }),
      RigKey(1),
    ],
  );

  static const icyVeins = RigClip(
    name: 'icyVeins',
    length: 0.66,
    keys: [
      RigKey(0),
      RigKey(0.42, rootY: -3, bones: {
        'torso': -8,
        'upper_l': 20,
        'upper_r': -28,
        'fore_l': -10,
        'fore_r': 10,
      }),
      RigKey(1),
    ],
  );

  static const summonWaterElemental = RigClip(
    name: 'summonWaterElemental',
    length: 0.82,
    keys: [
      RigKey(0),
      RigKey(0.45, rootY: -3, bones: {
        'torso': -6,
        'upper_l': 36,
        'upper_r': 36,
        'fore_l': -20,
        'fore_r': -20,
      }),
      RigKey(0.7, rootY: 3, bones: {
        'upper_l': -18,
        'upper_r': -18,
        'fore_l': 28,
        'fore_r': 28,
      }),
      RigKey(1),
    ],
  );

  static const iceBarrierFrost = RigClip(
    name: 'iceBarrierFrost',
    length: 0.72,
    keys: [
      RigKey(0),
      RigKey(0.4, rootY: -2, bones: {
        'torso': -4,
        'upper_l': -38,
        'fore_l': -40,
        'upper_r': 10,
      }),
      RigKey(1, bones: {
        'upper_l': -34,
        'fore_l': -36,
      }),
    ],
  );

  static const frostMageConeOfCold = RigClip(
    name: 'frostMageConeOfCold',
    length: 0.64,
    keys: [
      RigKey(0),
      RigKey(0.4, rootX: 4, bones: {
        'torso': 8,
        'upper_l': -26,
        'upper_r': -26,
        'fore_l': 8,
        'fore_r': 8,
        'head': 6,
      }),
      RigKey(1),
    ],
  );

  static const iceBlockMage = RigClip(
    name: 'iceBlock',
    length: 0.85,
    keys: [
      RigKey(0),
      RigKey(0.45, rootY: 5, bones: {
        'torso': 14,
        'head': 4,
        'upper_l': -44,
        'fore_l': -32,
        'upper_r': -44,
        'fore_r': -32,
        'thigh_l': 10,
        'thigh_r': -10,
      }),
      RigKey(1, rootY: 5, bones: {
        'torso': 14,
        'upper_l': -44,
        'fore_l': -32,
        'upper_r': -44,
        'fore_r': -32,
      }),
    ],
  );

  static RigClip? forAbilityName(String? name) => switch (name) {
    'frostbolt' => frostbolt,
    'arcaneBarrage' => arcaneBarrage,
    'fireball' => fireball,
    'arcaneBlast' => arcaneBlast,
    'iceLance' => iceLance,
    'livingBomb' => livingBomb,
    'blastWave' => blastWave,
    'flamestrike' => flamestrike,
    'blink' => blink,
    'combustion' => combustion,
    'pyroblast' => pyroblast,
    'meteor' => meteor,
    'arcaneMissiles' => arcaneMissiles,
    'arcaneExplosion' => arcaneExplosion,
    'slow' => slow,
    'presenceOfMind' => presenceOfMind,
    'arcanePower' => arcanePower,
    'prismaticBarrier' => prismaticBarrier,
    'evocation' => evocation,
    'coneOfCold' => coneOfCold,
    'blizzard' => blizzard,
    'frostNovaMage' => frostNovaMage,
    'frostNova' => frostNova,
    'icyVeins' => icyVeins,
    'summonWaterElemental' => summonWaterElemental,
    'iceBarrierFrost' => iceBarrierFrost,
    'frostMageConeOfCold' => frostMageConeOfCold,
    'iceBlock' || 'arcaneIceBlock' || 'frostMageIceBlock' => iceBlockMage,
    _ => null,
  };

  /// Castable mage kit ids (excluding passives) that must have a clip row.
  static const castAbilityNames = [
    'fireball',
    'livingBomb',
    'frostNova',
    'blastWave',
    'flamestrike',
    'blink',
    'combustion',
    'pyroblast',
    'iceBlock',
    'arcaneBlast',
    'arcaneMissiles',
    'arcaneExplosion',
    'slow',
    'presenceOfMind',
    'arcanePower',
    'arcaneIceBlock',
    'arcaneBarrage',
    'prismaticBarrier',
    'evocation',
    'meteor',
    'frostbolt',
    'iceLance',
    'coneOfCold',
    'blizzard',
    'frostNovaMage',
    'icyVeins',
    'summonWaterElemental',
    'frostMageIceBlock',
    'iceBarrierFrost',
    'frostMageConeOfCold',
  ];
}