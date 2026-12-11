part of 'rig_ability_clips.dart';

/// Death Knight pose families — distinct from warrior-named clips and generic
/// [RigClips.attack] / [RigClips.cast], but shared across several kit rows.
abstract final class RigDeathKnightClips {
  static const dkMeleeSwing = RigClip(
    name: 'dkMeleeSwing',
    length: 0.72,
    keys: [
      RigKey(0.0),
      RigKey(
        0.32,
        bones: {
          'torso': 12,
          'head': -4,
          'upper_r': 26,
          'fore_r': -20,
          'upper_l': -10,
          'sword': -14,
        },
      ),
      RigKey(
        0.52,
        rootY: 2,
        bones: {
          'torso': -18,
          'upper_r': -22,
          'fore_r': -6,
          'sword': -54,
          'thigh_l': 6,
          'thigh_r': -4,
        },
      ),
      RigKey(1.0),
    ],
  );

  static const dkFrostStrike = RigClip(
    name: 'dkFrostStrike',
    length: 0.68,
    keys: [
      RigKey(0.0),
      RigKey(
        0.28,
        bones: {
          'torso': 6,
          'upper_r': 18,
          'fore_r': -16,
          'sword': 12,
          'upper_l': -14,
          'fore_l': -8,
        },
      ),
      RigKey(
        0.48,
        rootX: 2,
        bones: {
          'torso': -14,
          'upper_r': -26,
          'fore_r': -4,
          'sword': -46,
        },
      ),
      RigKey(1.0),
    ],
  );

  static const dkCastUnholy = RigClip(
    name: 'dkCastUnholy',
    length: 0.62,
    keys: [
      RigKey(0.0),
      RigKey(
        0.38,
        rootY: -3,
        bones: {
          'torso': 10,
          'head': 8,
          'upper_r': -34,
          'fore_r': -30,
          'upper_l': 16,
          'fore_l': 8,
        },
      ),
      RigKey(
        1.0,
        rootY: -2,
        bones: {
          'torso': 8,
          'upper_r': -30,
          'fore_r': -26,
          'upper_l': 12,
        },
      ),
    ],
  );

  static const dkCastFrost = RigClip(
    name: 'dkCastFrost',
    length: 0.64,
    keys: [
      RigKey(0.0),
      RigKey(
        0.3,
        bones: {
          'torso': -6,
          'head': -4,
          'upper_l': 30,
          'upper_r': 22,
          'fore_l': 14,
          'fore_r': 10,
          'sword': 6,
        },
      ),
      RigKey(
        0.55,
        rootY: -2,
        bones: {
          'torso': -10,
          'upper_r': -36,
          'fore_r': -22,
          'sword': -18,
          'upper_l': 8,
        },
      ),
      RigKey(1.0),
    ],
  );

  static const dkGroundPulse = RigClip(
    name: 'dkGroundPulse',
    length: 0.76,
    keys: [
      RigKey(0.0),
      RigKey(
        0.32,
        rootY: -2,
        bones: {
          'torso': 8,
          'upper_l': 38,
          'upper_r': -12,
          'fore_l': 16,
          'sword': 8,
        },
      ),
      RigKey(
        0.52,
        rootY: 4,
        bones: {
          'torso': 14,
          'upper_l': -6,
          'upper_r': 18,
          'thigh_l': 12,
          'thigh_r': -12,
        },
      ),
      RigKey(1.0),
    ],
  );

  static const dkTaunt = RigClip(
    name: 'dkTaunt',
    length: 0.74,
    keys: [
      RigKey(0.0),
      RigKey(
        0.36,
        rootY: -3,
        bones: {
          'torso': -8,
          'head': -10,
          'upper_l': 32,
          'upper_r': -26,
          'fore_l': 12,
          'fore_r': -10,
          'sword': 6,
        },
      ),
      RigKey(
        1.0,
        rootY: -2,
        bones: {'torso': -6, 'head': -8, 'upper_l': 28, 'upper_r': -22},
      ),
    ],
  );

  static const dkFortitude = RigClip(
    name: 'dkFortitude',
    length: 0.82,
    keys: [
      RigKey(0.0),
      RigKey(
        0.38,
        rootY: 4,
        bones: {
          'torso': 10,
          'head': 4,
          'upper_l': -40,
          'fore_l': -24,
          'upper_r': 14,
          'sword': 4,
          'thigh_l': 14,
          'thigh_r': -14,
        },
      ),
      RigKey(
        1.0,
        rootY: 3,
        bones: {
          'torso': 8,
          'upper_l': -44,
          'fore_l': -26,
          'thigh_l': 12,
          'thigh_r': -12,
        },
      ),
    ],
  );

  static const dkBreath = RigClip(
    name: 'dkBreath',
    length: 0.88,
    keys: [
      RigKey(0.0),
      RigKey(
        0.28,
        rootY: -2,
        bones: {
          'torso': -12,
          'head': -8,
          'upper_l': 20,
          'upper_r': 16,
          'sword': -6,
        },
      ),
      RigKey(
        0.55,
        rootY: 2,
        bones: {
          'torso': 6,
          'head': 4,
          'upper_l': -24,
          'upper_r': -32,
          'fore_r': -18,
          'sword': -22,
        },
      ),
      RigKey(1.0),
    ],
  );

  static const dkChains = RigClip(
    name: 'dkChains',
    length: 0.66,
    keys: [
      RigKey(0.0),
      RigKey(
        0.34,
        bones: {
          'torso': -4,
          'upper_r': -20,
          'fore_r': -32,
          'upper_l': 24,
          'fore_l': -10,
        },
      ),
      RigKey(1.0, bones: {'upper_r': -16, 'fore_r': -28, 'upper_l': 20}),
    ],
  );

  static const dkEmpower = RigClip(
    name: 'dkEmpower',
    length: 0.7,
    keys: [
      RigKey(0.0),
      RigKey(
        0.4,
        rootY: -4,
        bones: {
          'torso': -10,
          'head': -6,
          'upper_l': 34,
          'upper_r': 34,
          'fore_l': 20,
          'fore_r': 20,
          'sword': 14,
        },
      ),
      RigKey(1.0, rootY: -2, bones: {'torso': -6, 'upper_l': 26, 'upper_r': 26}),
    ],
  );
}