// Paladin per-spell rig poses (Holy / Protection / Retribution).
part of 'rig_ability_clips.dart';

abstract final class _PaladinAbilityClips {
  static const holyShock = RigClip(
    name: 'holyShock',
    length: 0.52,
    keys: [
      RigKey(0.0),
      RigKey(0.32, rootX: 2, rootY: -1, bones: {'fore_r': 28, 'torso': -9, 'upper_l': 15, 'upper_r': -37}),
      RigKey(1.0),
    ],
  );

  static const flashOfLight = RigClip(
    name: 'flashOfLight',
    length: 0.58,
    keys: [
      RigKey(0.0),
      RigKey(0.38, rootY: -3, bones: {'fore_l': 20, 'fore_r': -18, 'head': -6, 'torso': -7, 'upper_l': 36, 'upper_r': -27}),
      RigKey(1.0),
    ],
  );

  static const sacredShield = RigClip(
    name: 'sacredShield',
    length: 0.65,
    keys: [
      RigKey(0.0),
      RigKey(0.35, rootY: -2, bones: {'fore_l': -20, 'fore_r': 10, 'torso': 8, 'upper_l': -40, 'upper_r': 25}),
      RigKey(1.0, rootY: -2, bones: {'fore_l': -20, 'torso': 8, 'upper_l': -40}),
    ],
  );

  static const holyLight = RigClip(
    name: 'holyLight',
    length: 0.78,
    keys: [
      RigKey(0.0),
      RigKey(0.45, rootY: -4, bones: {'fore_l': 22, 'fore_r': -24, 'head': -7, 'torso': -9, 'upper_l': 38, 'upper_r': -34}),
      RigKey(1.0),
    ],
  );

  static const beaconOfLight = RigClip(
    name: 'beaconOfLight',
    length: 0.72,
    keys: [
      RigKey(0.0),
      RigKey(0.4, rootY: -3, bones: {'fore_l': 14, 'head': -8, 'torso': -5, 'upper_l': 43, 'upper_r': -10}),
      RigKey(1.0, rootY: -2, bones: {'fore_l': 12, 'torso': -3, 'upper_l': 39}),
    ],
  );

  static const consecrationHoly = RigClip(
    name: 'consecrationHoly',
    length: 0.75,
    keys: [
      RigKey(0.0),
      RigKey(0.32, rootY: 2, bones: {'fore_l': 16, 'fore_r': -11, 'torso': 7, 'upper_l': 40, 'upper_r': -35}),
      RigKey(0.52, rootY: 5, bones: {'thigh_l': 9, 'thigh_r': -9, 'torso': 13, 'upper_l': -10, 'upper_r': 15}),
      RigKey(1.0),
    ],
  );

  static const divineFavor = RigClip(
    name: 'divineFavor',
    length: 0.7,
    keys: [
      RigKey(0.0),
      RigKey(0.38, rootY: -3, bones: {'head': -4, 'sword': 7, 'torso': -11, 'upper_l': 38, 'upper_r': -34}),
      RigKey(1.0, rootY: -2, bones: {'torso': -9, 'upper_l': 34, 'upper_r': -30}),
    ],
  );

  static const layOnHands = RigClip(
    name: 'layOnHands',
    length: 0.85,
    keys: [
      RigKey(0.0),
      RigKey(0.42, rootY: -4, bones: {'fore_l': 27, 'fore_r': -18, 'head': -8, 'torso': -13, 'upper_l': 48, 'upper_r': -39}),
      RigKey(1.0, rootY: -2, bones: {'fore_l': 21, 'torso': -9, 'upper_l': 40}),
    ],
  );

  static const lightOfDawn = RigClip(
    name: 'lightOfDawn',
    length: 0.68,
    keys: [
      RigKey(0.0),
      RigKey(0.34, rootY: -2, bones: {'fore_l': 16, 'fore_r': -12, 'torso': -2, 'upper_l': 26, 'upper_r': -31}),
      RigKey(0.55, rootY: 3, bones: {'torso': 10, 'upper_l': -24, 'upper_r': 19}),
      RigKey(1.0),
    ],
  );

  static const hammerOfJusticeHoly = RigClip(
    name: 'hammerOfJusticeHoly',
    length: 0.72,
    keys: [
      RigKey(0.0),
      RigKey(0.3, rootY: -2, bones: {'fore_r': -21, 'sword': -3, 'torso': 5, 'upper_r': 26}),
      RigKey(0.5, rootY: 3, bones: {'fore_r': -5, 'sword': -45, 'torso': -17, 'upper_r': -20}),
      RigKey(1.0),
    ],
  );

  static const avengersShield = RigClip(
    name: 'avengersShield',
    length: 0.68,
    keys: [
      RigKey(0.0),
      RigKey(0.28, rootX: -2, bones: {'fore_l': 20, 'upper_l': 35}),
      RigKey(0.48, rootX: 3, rootY: 1, bones: {'fore_l': -16, 'torso': -9, 'upper_l': -43, 'upper_r': 8}),
      RigKey(1.0),
    ],
  );

  static const holyShield = RigClip(
    name: 'holyShield',
    length: 0.74,
    keys: [
      RigKey(0.0),
      RigKey(0.32, rootY: 4, bones: {'fore_l': -27, 'head': -4, 'sword': 7, 'torso': 9, 'upper_l': -46, 'upper_r': 15}),
      RigKey(1.0, rootY: 4, bones: {'fore_l': -27, 'torso': 9, 'upper_l': -46}),
    ],
  );

  static const hammerOfTheRighteous = RigClip(
    name: 'hammerOfTheRighteous',
    length: 0.78,
    keys: [
      RigKey(0.0),
      RigKey(0.3, rootY: -2, bones: {'sword': 8, 'upper_l': 30, 'upper_r': -30}),
      RigKey(0.5, rootY: 4, bones: {'sword': -42, 'torso': 9, 'upper_l': -20, 'upper_r': 20}),
      RigKey(1.0),
    ],
  );

  static const consecration = RigClip(
    name: 'consecration',
    length: 0.75,
    keys: [
      RigKey(0.0),
      RigKey(0.32, rootY: 2, bones: {'fore_l': 11, 'fore_r': -10, 'torso': 2, 'upper_l': 42, 'upper_r': -41}),
      RigKey(0.52, rootY: 5, bones: {'thigh_l': 16, 'thigh_r': -15, 'torso': 8, 'upper_l': -8, 'upper_r': 9}),
      RigKey(1.0),
    ],
  );

  static const shieldOfRighteousness = RigClip(
    name: 'shieldOfRighteousness',
    length: 0.66,
    keys: [
      RigKey(0.0),
      RigKey(0.24, bones: {'fore_l': 20, 'upper_l': 35}),
      RigKey(0.44, rootX: 4, rootY: 1, bones: {'fore_l': -18, 'torso': -11, 'upper_l': -39}),
      RigKey(1.0),
    ],
  );

  static const holyWrath = RigClip(
    name: 'holyWrath',
    length: 0.8,
    keys: [
      RigKey(0.0),
      RigKey(0.35, rootY: -3, bones: {'head': -11, 'torso': -10, 'upper_l': 39, 'upper_r': -42}),
      RigKey(0.58, rootY: 5, bones: {'head': 3, 'torso': 8, 'upper_l': -13, 'upper_r': 10}),
      RigKey(1.0),
    ],
  );

  static const divineProtection = RigClip(
    name: 'divineProtection',
    length: 0.82,
    keys: [
      RigKey(0.0),
      RigKey(0.38, rootY: 5, bones: {'fore_l': -18, 'fore_r': -17, 'thigh_l': 17, 'thigh_r': -17, 'torso': 8, 'upper_l': -41, 'upper_r': -36}),
      RigKey(1.0, rootY: 5, bones: {'fore_l': -18, 'thigh_l': 17, 'thigh_r': -17, 'torso': 8, 'upper_l': -41}),
    ],
  );

  static const handOfReckoning = RigClip(
    name: 'handOfReckoning',
    length: 0.76,
    keys: [
      RigKey(0.0),
      RigKey(0.38, rootY: -2, bones: {'fore_l': 11, 'fore_r': -8, 'head': -7, 'torso': -8, 'upper_l': 38, 'upper_r': -38}),
      RigKey(1.0, rootY: -2, bones: {'torso': -8, 'upper_l': 36, 'upper_r': -36}),
    ],
  );

  static const ardentDefender = RigClip(
    name: 'ardentDefender',
    length: 0.82,
    keys: [
      RigKey(0.0),
      RigKey(0.38, rootY: 5, bones: {'fore_l': -26, 'fore_r': -17, 'thigh_l': 17, 'thigh_r': -13, 'torso': 13, 'upper_l': -40, 'upper_r': -34}),
      RigKey(1.0, rootY: 5, bones: {'fore_l': -26, 'thigh_l': 17, 'thigh_r': -13, 'torso': 13, 'upper_l': -40}),
    ],
  );

  static const wordOfGloryProt = RigClip(
    name: 'wordOfGloryProt',
    length: 0.58,
    keys: [
      RigKey(0.0),
      RigKey(0.38, rootY: -3, bones: {'fore_l': 20, 'fore_r': -10, 'head': -7, 'torso': -2, 'upper_l': 35, 'upper_r': -29}),
      RigKey(1.0),
    ],
  );

  static const crusaderStrike = RigClip(
    name: 'crusaderStrike',
    length: 0.55,
    keys: [
      RigKey(0.0),
      RigKey(0.28, bones: {'fore_r': -23, 'sword': -13, 'torso': 9, 'upper_r': 14}),
      RigKey(0.48, rootY: 1, bones: {'sword': -41, 'torso': -9, 'upper_r': -18}),
      RigKey(1.0),
    ],
  );

  static const judgment = RigClip(
    name: 'judgment',
    length: 0.62,
    keys: [
      RigKey(0.0),
      RigKey(0.32, rootY: -2, bones: {'fore_r': 24, 'torso': -5, 'upper_l': 17, 'upper_r': -24}),
      RigKey(1.0),
    ],
  );

  static const divineStorm = RigClip(
    name: 'divineStorm',
    length: 0.82,
    keys: [
      RigKey(0.0, bones: {'sword': -3, 'upper_l': 16, 'upper_r': -10}),
      RigKey(0.35, rootY: 2, bones: {'sword': 23, 'torso': 10, 'upper_l': 32, 'upper_r': -26}),
      RigKey(0.7, bones: {'sword': -31, 'torso': -12, 'upper_l': -8, 'upper_r': 22}),
      RigKey(1.0),
    ],
  );

  static const hammerOfWrath = RigClip(
    name: 'hammerOfWrath',
    length: 0.7,
    keys: [
      RigKey(0.0),
      RigKey(0.28, rootY: -3, bones: {'fore_r': -28, 'sword': 0, 'torso': 7, 'upper_r': 36}),
      RigKey(0.48, rootY: 4, bones: {'sword': -62, 'torso': -19, 'upper_r': -20}),
      RigKey(1.0),
    ],
  );

  static const zealotry = RigClip(
    name: 'zealotry',
    length: 0.7,
    keys: [
      RigKey(0.0),
      RigKey(0.38, rootY: -3, bones: {'head': -7, 'sword': 8, 'torso': -10, 'upper_l': 33, 'upper_r': -29}),
      RigKey(1.0, rootY: -2, bones: {'torso': -8, 'upper_l': 29, 'upper_r': -25}),
    ],
  );

  static const templarsVerdict = RigClip(
    name: 'templarsVerdict',
    length: 0.82,
    keys: [
      RigKey(0.0),
      RigKey(0.32, rootY: -2, bones: {'fore_r': -27, 'sword': -3, 'torso': 14, 'upper_r': 26}),
      RigKey(0.52, rootY: 3, bones: {'sword': -51, 'torso': -12, 'upper_r': -30}),
      RigKey(1.0),
    ],
  );

  static const divineShield = RigClip(
    name: 'divineShield',
    length: 0.82,
    keys: [
      RigKey(0.0),
      RigKey(0.38, rootY: 5, bones: {'fore_l': -18, 'fore_r': -21, 'thigh_l': 18, 'thigh_r': -14, 'torso': 14, 'upper_l': -37, 'upper_r': -37}),
      RigKey(1.0, rootY: 5, bones: {'fore_l': -18, 'thigh_l': 18, 'thigh_r': -14, 'torso': 14, 'upper_l': -37}),
    ],
  );

  static const consecrationRet = RigClip(
    name: 'consecrationRet',
    length: 0.75,
    keys: [
      RigKey(0.0),
      RigKey(0.32, rootY: 2, bones: {'fore_l': 16, 'fore_r': -16, 'torso': 2, 'upper_l': 41, 'upper_r': -38}),
      RigKey(0.52, rootY: 5, bones: {'thigh_l': 12, 'thigh_r': -15, 'torso': 8, 'upper_l': -9, 'upper_r': 12}),
      RigKey(1.0),
    ],
  );

  static const hammerOfJusticeRet = RigClip(
    name: 'hammerOfJusticeRet',
    length: 0.72,
    keys: [
      RigKey(0.0),
      RigKey(0.3, rootY: -2, bones: {'fore_r': -19, 'sword': -10, 'torso': 6, 'upper_r': 29}),
      RigKey(0.5, rootY: 3, bones: {'fore_r': -3, 'sword': -52, 'torso': -16, 'upper_r': -17}),
      RigKey(1.0),
    ],
  );

  static const wordOfGloryRet = RigClip(
    name: 'wordOfGloryRet',
    length: 0.58,
    keys: [
      RigKey(0.0),
      RigKey(0.38, rootY: -3, bones: {'fore_l': 19, 'fore_r': -11, 'head': -1, 'torso': -4, 'upper_l': 38, 'upper_r': -28}),
      RigKey(1.0),
    ],
  );

  static RigClip? forName(String name) => switch (name) {
    'holyShock' => holyShock,
    'flashOfLight' => flashOfLight,
    'sacredShield' => sacredShield,
    'holyLight' => holyLight,
    'beaconOfLight' => beaconOfLight,
    'consecrationHoly' => consecrationHoly,
    'divineFavor' => divineFavor,
    'layOnHands' => layOnHands,
    'lightOfDawn' => lightOfDawn,
    'hammerOfJusticeHoly' => hammerOfJusticeHoly,
    'avengersShield' => avengersShield,
    'holyShield' => holyShield,
    'hammerOfTheRighteous' => hammerOfTheRighteous,
    'consecration' => consecration,
    'shieldOfRighteousness' => shieldOfRighteousness,
    'holyWrath' => holyWrath,
    'divineProtection' => divineProtection,
    'handOfReckoning' => handOfReckoning,
    'ardentDefender' => ardentDefender,
    'wordOfGloryProt' => wordOfGloryProt,
    'crusaderStrike' => crusaderStrike,
    'judgment' => judgment,
    'divineStorm' => divineStorm,
    'hammerOfWrath' => hammerOfWrath,
    'zealotry' => zealotry,
    'templarsVerdict' => templarsVerdict,
    'divineShield' => divineShield,
    'consecrationRet' => consecrationRet,
    'hammerOfJusticeRet' => hammerOfJusticeRet,
    'wordOfGloryRet' => wordOfGloryRet,
    _ => null,
  };
}
