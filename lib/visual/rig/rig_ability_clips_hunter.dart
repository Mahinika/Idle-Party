part of 'rig_ability_clips.dart';

/// Per-spell bow and trap poses for Beast Mastery, Marksmanship, and Survival.
abstract final class _RigAbilityClipsHunter {
  static const arcaneShot = RigClip(
    name: 'arcaneShot',
    length: 0.45,
    keys: [
      RigKey(0),
      RigKey(0.32, bones: {
        'torso': 4,
        'upper_l': -12,
        'fore_l': -8,
        'upper_r': 22,
        'fore_r': -20,
        'sword': -14,
      }),
      RigKey(0.52, rootY: 1, bones: {
        'torso': -10,
        'upper_r': -8,
        'fore_r': -4,
        'sword': -36,
      }),
      RigKey(1),
    ],
  );

  static const killCommand = RigClip(
    name: 'killCommand',
    length: 0.55,
    keys: [
      RigKey(0),
      RigKey(0.25, rootY: -2, bones: {
        'torso': -4,
        'head': -4,
        'upper_l': 18,
        'upper_r': 8,
        'fore_l': 12,
      }),
      RigKey(0.42, bones: {
        'torso': 6,
        'upper_l': -10,
        'upper_r': 26,
        'fore_r': -24,
        'sword': -18,
      }),
      RigKey(0.62, bones: {'torso': -8, 'upper_r': -6, 'sword': -40}),
      RigKey(1),
    ],
  );

  static const multiShot = RigClip(
    name: 'multiShot',
    length: 0.6,
    keys: [
      RigKey(0),
      RigKey(0.38, bones: {
        'torso': -6,
        'upper_l': 32,
        'upper_r': 18,
        'fore_l': 10,
        'fore_r': -14,
        'sword': -6,
      }),
      RigKey(0.58, bones: {
        'torso': 8,
        'upper_l': -8,
        'upper_r': -6,
        'sword': -34,
      }),
      RigKey(1),
    ],
  );

  static const bestialWrath = RigClip(
    name: 'bestialWrath',
    length: 0.7,
    keys: [
      RigKey(0),
      RigKey(0.4, rootY: -3, bones: {
        'torso': -10,
        'head': -8,
        'upper_l': -24,
        'upper_r': -20,
        'sword': 6,
      }),
      RigKey(1, rootY: -2, bones: {
        'torso': -6,
        'upper_l': -18,
        'upper_r': -14,
        'sword': 4,
      }),
    ],
  );

  static const intimidation = RigClip(
    name: 'intimidation',
    length: 0.65,
    keys: [
      RigKey(0),
      RigKey(0.35, rootY: 2, bones: {
        'torso': 8,
        'head': 6,
        'upper_l': 26,
        'upper_r': -20,
        'thigh_l': 10,
        'thigh_r': -10,
      }),
      RigKey(1, rootY: 1, bones: {'torso': 6, 'upper_l': 20, 'upper_r': -16}),
    ],
  );

  static const beastWithin = RigClip(
    name: 'beastWithin',
    length: 0.75,
    keys: [
      RigKey(0),
      RigKey(0.4, rootY: -4, bones: {
        'torso': -12,
        'head': -10,
        'upper_l': -28,
        'upper_r': -24,
        'sword': 12,
      }),
      RigKey(0.7, bones: {'torso': -8, 'upper_l': -20, 'sword': 18}),
      RigKey(1),
    ],
  );

  static const feignDeath = RigClip(
    name: 'feignDeath',
    length: 0.55,
    keys: [
      RigKey(0),
      RigKey(0.45, rootY: 12, bones: {
        'torso': 48,
        'head': 6,
        'thigh_l': 14,
        'thigh_r': -10,
        'upper_l': 16,
        'upper_r': 12,
        'sword': 8,
      }),
      RigKey(1, rootY: 12, bones: {'torso': 48, 'head': 6}),
    ],
  );

  static const stampede = RigClip(
    name: 'stampede',
    length: 0.8,
    keys: [
      RigKey(0),
      RigKey(0.35, rootY: -4, bones: {
        'torso': -8,
        'head': -10,
        'upper_l': 36,
        'upper_r': -28,
        'fore_l': 18,
      }),
      RigKey(0.65, bones: {
        'torso': 4,
        'upper_l': 14,
        'upper_r': 10,
        'sword': -8,
      }),
      RigKey(1),
    ],
  );

  static const killShotBm = RigClip(
    name: 'killShotBm',
    length: 0.7,
    keys: [
      RigKey(0),
      RigKey(0.4, rootY: -3, bones: {
        'torso': 8,
        'upper_l': -16,
        'upper_r': 30,
        'fore_r': -28,
        'sword': -10,
      }),
      RigKey(0.58, rootY: 2, bones: {'torso': -14, 'upper_r': -12, 'sword': -48}),
      RigKey(1),
    ],
  );

  static const claw = RigClip(
    name: 'claw',
    length: 0.5,
    keys: [
      RigKey(0),
      RigKey(0.3, bones: {'torso': -4, 'upper_l': 24, 'fore_l': 16, 'upper_r': 6}),
      RigKey(0.5, bones: {'torso': 6, 'upper_l': -8, 'upper_r': 14, 'sword': -12}),
      RigKey(1),
    ],
  );

  static const steadyShot = RigClip(
    name: 'steadyShot',
    length: 0.48,
    keys: [
      RigKey(0),
      RigKey(0.34, bones: {
        'torso': 2,
        'upper_l': -14,
        'upper_r': 20,
        'fore_r': -18,
        'sword': -12,
      }),
      RigKey(0.54, bones: {'torso': -8, 'upper_r': -6, 'sword': -34}),
      RigKey(1),
    ],
  );

  static const aimedShot = RigClip(
    name: 'aimedShot',
    length: 0.85,
    keys: [
      RigKey(0),
      RigKey(0.45, rootY: -4, bones: {
        'torso': 6,
        'head': -4,
        'upper_l': -20,
        'upper_r': 34,
        'fore_r': -30,
        'sword': -8,
      }),
      RigKey(0.7, rootY: 1, bones: {'torso': -16, 'upper_r': -14, 'sword': -52}),
      RigKey(1),
    ],
  );

  static const chimeraShot = RigClip(
    name: 'chimeraShot',
    length: 0.58,
    keys: [
      RigKey(0),
      RigKey(0.36, bones: {
        'torso': -4,
        'upper_l': -10,
        'upper_r': 24,
        'fore_r': -22,
        'sword': -16,
      }),
      RigKey(0.56, bones: {'torso': 6, 'upper_r': 8, 'sword': -32}),
      RigKey(1),
    ],
  );

  static const volley = RigClip(
    name: 'volley',
    length: 0.72,
    keys: [
      RigKey(0),
      RigKey(0.4, rootY: -5, bones: {
        'torso': -8,
        'upper_l': 38,
        'upper_r': 38,
        'fore_l': 12,
        'fore_r': -12,
        'sword': -4,
      }),
      RigKey(0.65, bones: {'torso': 10, 'upper_l': -6, 'upper_r': -6, 'sword': -30}),
      RigKey(1),
    ],
  );

  static const multiShotMm = RigClip(
    name: 'multiShotMm',
    length: 0.6,
    keys: [
      RigKey(0),
      RigKey(0.38, bones: {
        'torso': -5,
        'upper_l': 30,
        'upper_r': 16,
        'fore_l': 8,
        'fore_r': -12,
        'sword': -8,
      }),
      RigKey(0.58, bones: {'torso': 7, 'sword': -36}),
      RigKey(1),
    ],
  );

  static const rapidFire = RigClip(
    name: 'rapidFire',
    length: 0.65,
    keys: [
      RigKey(0),
      RigKey(0.35, bones: {
        'torso': -6,
        'upper_l': -22,
        'upper_r': -18,
        'sword': 10,
      }),
      RigKey(0.6, bones: {'torso': -4, 'upper_r': 12, 'sword': 16}),
      RigKey(1),
    ],
  );

  static const trueshot = RigClip(
    name: 'trueshot',
    length: 0.78,
    keys: [
      RigKey(0),
      RigKey(0.42, rootY: -4, bones: {
        'torso': -10,
        'head': -8,
        'upper_l': -26,
        'upper_r': -22,
        'sword': 14,
      }),
      RigKey(0.72, bones: {'torso': -6, 'sword': 22}),
      RigKey(1),
    ],
  );

  static const deterrence = RigClip(
    name: 'deterrence',
    length: 0.7,
    keys: [
      RigKey(0),
      RigKey(0.4, bones: {
        'torso': 6,
        'upper_l': -36,
        'fore_l': -22,
        'upper_r': -28,
        'fore_r': -16,
        'sword': -6,
      }),
      RigKey(1, bones: {'torso': 6, 'upper_l': -36, 'fore_l': -22}),
    ],
  );

  static const killShotMm = RigClip(
    name: 'killShotMm',
    length: 0.72,
    keys: [
      RigKey(0),
      RigKey(0.38, rootY: -3, bones: {
        'torso': 10,
        'upper_r': 32,
        'fore_r': -28,
        'sword': -12,
      }),
      RigKey(0.58, rootY: 2, bones: {'torso': -14, 'sword': -50}),
      RigKey(1),
    ],
  );

  static const bindingShot = RigClip(
    name: 'bindingShot',
    length: 0.62,
    keys: [
      RigKey(0),
      RigKey(0.32, bones: {'torso': 4, 'upper_r': 18, 'fore_r': -16, 'sword': -10}),
      RigKey(0.52, rootY: 2, bones: {
        'torso': 8,
        'upper_l': 22,
        'fore_l': 14,
        'upper_r': -8,
      }),
      RigKey(1),
    ],
  );

  static const explosiveShot = RigClip(
    name: 'explosiveShot',
    length: 0.5,
    keys: [
      RigKey(0),
      RigKey(0.34, bones: {
        'torso': 6,
        'upper_r': 20,
        'fore_r': -18,
        'sword': -14,
      }),
      RigKey(0.54, bones: {'torso': -10, 'sword': -38}),
      RigKey(1),
    ],
  );

  static const serpentSting = RigClip(
    name: 'serpentSting',
    length: 0.46,
    keys: [
      RigKey(0),
      RigKey(0.32, bones: {
        'torso': 3,
        'upper_l': -10,
        'upper_r': 18,
        'fore_r': -16,
        'sword': -12,
      }),
      RigKey(0.52, bones: {'torso': -7, 'sword': -32}),
      RigKey(1),
    ],
  );

  static const explosiveTrap = RigClip(
    name: 'explosiveTrap',
    length: 0.68,
    keys: [
      RigKey(0),
      RigKey(0.32, rootY: 2, bones: {
        'torso': 10,
        'upper_l': 18,
        'fore_l': 12,
        'upper_r': -6,
      }),
      RigKey(0.55, bones: {'torso': -4, 'upper_l': -30, 'fore_l': -18}),
      RigKey(1),
    ],
  );

  static const freezingTrap = RigClip(
    name: 'freezingTrap',
    length: 0.66,
    keys: [
      RigKey(0),
      RigKey(0.3, rootY: 3, bones: {
        'torso': 8,
        'upper_l': 16,
        'fore_l': 10,
        'upper_r': 4,
      }),
      RigKey(0.52, bones: {'torso': -2, 'upper_l': -28, 'fore_l': -16}),
      RigKey(1),
    ],
  );

  static const mongooseBite = RigClip(
    name: 'mongooseBite',
    length: 0.42,
    keys: [
      RigKey(0),
      RigKey(0.28, rootX: 3, bones: {
        'torso': 10,
        'upper_r': 26,
        'fore_r': -18,
        'sword': -22,
      }),
      RigKey(0.48, bones: {'torso': -8, 'upper_r': -12, 'sword': -44}),
      RigKey(1),
    ],
  );

  static const multiShotSurv = RigClip(
    name: 'multiShotSurv',
    length: 0.58,
    keys: [
      RigKey(0),
      RigKey(0.36, bones: {
        'torso': -4,
        'upper_l': 28,
        'upper_r': 14,
        'fore_l': 6,
        'fore_r': -10,
        'sword': -6,
      }),
      RigKey(0.56, bones: {'torso': 6, 'sword': -34}),
      RigKey(1),
    ],
  );

  static const blackArrow = RigClip(
    name: 'blackArrow',
    length: 0.76,
    keys: [
      RigKey(0),
      RigKey(0.4, rootY: -3, bones: {
        'torso': 4,
        'upper_l': -18,
        'upper_r': 28,
        'fore_r': -26,
        'sword': -14,
      }),
      RigKey(0.62, bones: {'torso': -12, 'upper_r': -8, 'sword': -46}),
      RigKey(1),
    ],
  );

  static const disengage = RigClip(
    name: 'disengage',
    length: 0.55,
    keys: [
      RigKey(0),
      RigKey(0.35, rootX: -8, rootY: -6, bones: {
        'torso': -16,
        'thigh_l': 24,
        'shin_l': -18,
        'thigh_r': -20,
        'upper_l': -24,
        'upper_r': 8,
      }),
      RigKey(0.6, rootX: -4, rootY: -2, bones: {'torso': -8, 'thigh_l': 12}),
      RigKey(1),
    ],
  );

  static const wildfireBomb = RigClip(
    name: 'wildfireBomb',
    length: 0.64,
    keys: [
      RigKey(0),
      RigKey(0.3, bones: {'torso': 6, 'upper_l': 14, 'fore_l': 8, 'upper_r': 10}),
      RigKey(0.5, rootY: 3, bones: {
        'torso': 12,
        'upper_l': -26,
        'fore_l': -16,
        'upper_r': -6,
      }),
      RigKey(1),
    ],
  );

  static const harpoonSurvival = RigClip(
    name: 'harpoonSurvival',
    length: 0.6,
    keys: [
      RigKey(0),
      RigKey(0.28, bones: {'torso': -6, 'upper_r': 12, 'fore_r': -8, 'sword': -6}),
      RigKey(0.48, rootX: 4, bones: {
        'torso': 4,
        'upper_r': -20,
        'fore_r': -6,
        'sword': -28,
      }),
      RigKey(1),
    ],
  );

  static RigClip? clipFor(String name) => switch (name) {
    'arcaneShot' => arcaneShot,
    'killCommand' => killCommand,
    'multiShot' => multiShot,
    'bestialWrath' => bestialWrath,
    'intimidation' => intimidation,
    'beastWithin' => beastWithin,
    'feignDeath' => feignDeath,
    'stampede' => stampede,
    'killShotBm' => killShotBm,
    'claw' => claw,
    'steadyShot' => steadyShot,
    'aimedShot' => aimedShot,
    'chimeraShot' => chimeraShot,
    'volley' => volley,
    'multiShotMm' => multiShotMm,
    'rapidFire' => rapidFire,
    'trueshot' => trueshot,
    'deterrence' => deterrence,
    'killShotMm' => killShotMm,
    'bindingShot' => bindingShot,
    'explosiveShot' => explosiveShot,
    'serpentSting' => serpentSting,
    'explosiveTrap' => explosiveTrap,
    'freezingTrap' => freezingTrap,
    'mongooseBite' => mongooseBite,
    'multiShotSurv' => multiShotSurv,
    'blackArrow' => blackArrow,
    'disengage' => disengage,
    'wildfireBomb' => wildfireBomb,
    'harpoonSurvival' => harpoonSurvival,
    _ => null,
  };
}