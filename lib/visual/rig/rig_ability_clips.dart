import 'rig_clips.dart';
import 'rig_mage_ability_clips.dart';

part 'rig_ability_clip_registry.dart';
part 'rig_ability_clips_hunter.dart';
part 'rig_ability_clips_warlock.dart';
part 'rig_ability_clips_paladin.dart';
part 'rig_ability_clips_shaman.dart';
part 'rig_ability_clips_death_knight.dart';
part 'rig_ability_clip_registry_death_knight.dart';
part 'rig_druid_ability_clips.dart';

/// Warrior ability poses, keyed by the ability's Dart name.
/// Other classes fall back to the attack or cast clip.
abstract final class RigAbilityClips {
  static const defensiveStance = RigClip(
    name: 'defensiveStance',
    length: 0.8,
    keys: [
      RigKey(0.0),
      RigKey(0.35, bones: {'torso': 4, 'upper_l': -28, 'fore_l': -18, 'upper_r': 16, 'fore_r': 12, 'sword': -8, 'thigh_l': 8, 'thigh_r': -8}),
      RigKey(1.0, bones: {'torso': 4, 'upper_l': -28, 'fore_l': -18, 'upper_r': 16, 'fore_r': 12, 'sword': -8, 'thigh_l': 8, 'thigh_r': -8}),
    ],
  );

  static const charge = RigClip(
    name: 'charge',
    length: 0.7,
    keys: [
      RigKey(0.0),
      RigKey(0.25, rootY: 2, bones: {'torso': -14, 'upper_l': -36, 'fore_l': -10, 'upper_r': 22, 'sword': 12, 'thigh_l': 28, 'shin_l': -30, 'thigh_r': -8}),
      RigKey(0.55, rootY: 0, bones: {'torso': -8, 'upper_l': -20, 'upper_r': -16, 'sword': -36, 'thigh_l': -6, 'thigh_r': 24, 'shin_r': 18}),
      RigKey(1.0),
    ],
  );

  static const shieldBlock = RigClip(
    name: 'shieldBlock',
    length: 0.7,
    keys: [
      RigKey(0.0),
      RigKey(0.3, bones: {'torso': 6, 'upper_l': -42, 'fore_l': -24, 'head': -4}),
      RigKey(1.0, bones: {'torso': 6, 'upper_l': -42, 'fore_l': -24, 'head': -4}),
    ],
  );

  static const thunderClap = RigClip(
    name: 'thunderClap',
    length: 0.8,
    keys: [
      RigKey(0.0),
      RigKey(0.35, bones: {'upper_l': 46, 'fore_l': 16, 'upper_r': -46, 'fore_r': -16, 'torso': -4}),
      RigKey(0.55, rootX: 0, rootY: 3, bones: {'upper_l': -18, 'fore_l': -20, 'upper_r': 18, 'fore_r': 20, 'torso': 6}),
      RigKey(1.0),
    ],
  );

  static const devastate = RigClip(
    name: 'devastate',
    length: 0.75,
    keys: [
      RigKey(0.0),
      RigKey(0.28, bones: {'torso': 8, 'upper_r': 22, 'fore_r': -20, 'sword': -16}),
      RigKey(0.48, bones: {'torso': -14, 'upper_r': -18, 'fore_r': -6, 'sword': -48}),
      RigKey(1.0),
    ],
  );

  static const taunt = RigClip(
    name: 'taunt',
    length: 0.8,
    keys: [
      RigKey(0.0),
      RigKey(0.4, rootX: 0, rootY: -2, bones: {'torso': -6, 'head': -6, 'upper_l': 34, 'upper_r': -34, 'fore_l': 10, 'fore_r': -10}),
      RigKey(1.0, rootX: 0, rootY: -2, bones: {'torso': -6, 'head': -6, 'upper_l': 34, 'upper_r': -34}),
    ],
  );

  static const demoralizingShout = RigClip(
    name: 'demoralizingShout',
    length: 0.8,
    keys: [
      RigKey(0.0),
      RigKey(0.35, bones: {'torso': 8, 'head': 8, 'upper_l': 20, 'upper_r': -20}),
      RigKey(0.6, rootX: 0, rootY: 2, bones: {'torso': 12, 'head': 10, 'upper_l': -10, 'upper_r': 10}),
      RigKey(1.0),
    ],
  );

  static const shieldSlam = RigClip(
    name: 'shieldSlam',
    length: 0.7,
    keys: [
      RigKey(0.0),
      RigKey(0.25, bones: {'upper_l': 30, 'fore_l': 20}),
      RigKey(0.45, rootX: 4, rootY: 1, bones: {'torso': -8, 'upper_l': -40, 'fore_l': -16}),
      RigKey(1.0),
    ],
  );

  static const commandingShout = RigClip(
    name: 'commandingShout',
    length: 0.8,
    keys: [
      RigKey(0.0),
      RigKey(0.4, rootX: 0, rootY: -3, bones: {'torso': -8, 'head': -8, 'upper_l': 40, 'upper_r': -20, 'sword': 10}),
      RigKey(1.0, rootX: 0, rootY: -3, bones: {'torso': -8, 'upper_l': 40, 'upper_r': -20}),
    ],
  );

  static const revenge = RigClip(
    name: 'revenge',
    length: 0.65,
    keys: [
      RigKey(0.0),
      RigKey(0.3, bones: {'upper_l': -34, 'fore_l': -12, 'upper_r': 14, 'sword': -10}),
      RigKey(0.5, bones: {'torso': -8, 'upper_l': -16, 'upper_r': -20, 'sword': -42}),
      RigKey(1.0),
    ],
  );

  static const shockwave = RigClip(
    name: 'shockwave',
    length: 0.75,
    keys: [
      RigKey(0.0),
      RigKey(0.3, rootX: 0, rootY: -2, bones: {'upper_l': 40, 'upper_r': -40}),
      RigKey(0.5, rootX: 0, rootY: 6, bones: {'torso': 8, 'upper_l': 8, 'upper_r': -8, 'thigh_l': 14, 'thigh_r': -14}),
      RigKey(1.0),
    ],
  );

  static const lastStand = RigClip(
    name: 'lastStand',
    length: 0.8,
    keys: [
      RigKey(0.0),
      RigKey(0.4, rootX: 0, rootY: 4, bones: {'torso': 8, 'upper_l': -36, 'fore_l': -20, 'thigh_l': 16, 'thigh_r': -16, 'shin_l': -12, 'shin_r': 12}),
      RigKey(1.0, rootX: 0, rootY: 4, bones: {'torso': 8, 'upper_l': -36, 'fore_l': -20, 'thigh_l': 16, 'thigh_r': -16}),
    ],
  );

  static const shieldWall = RigClip(
    name: 'shieldWall',
    length: 0.8,
    keys: [
      RigKey(0.0),
      RigKey(0.35, rootX: 0, rootY: 5, bones: {'torso': 12, 'head': 6, 'upper_l': -48, 'fore_l': -28, 'upper_r': 24, 'sword': 8}),
      RigKey(1.0, rootX: 0, rootY: 5, bones: {'torso': 12, 'upper_l': -48, 'fore_l': -28, 'upper_r': 24}),
    ],
  );

  static const armsStance = RigClip(
    name: 'armsStance',
    length: 0.7,
    keys: [
      RigKey(0.0),
      RigKey(0.4, bones: {'torso': -4, 'upper_r': -12, 'fore_r': -8, 'sword': -6, 'upper_l': 8}),
      RigKey(1.0, bones: {'torso': -4, 'upper_r': -12, 'fore_r': -8, 'sword': -6}),
    ],
  );

  static const mortalStrike = RigClip(
    name: 'mortalStrike',
    length: 0.8,
    keys: [
      RigKey(0.0),
      RigKey(0.3, bones: {'torso': 10, 'upper_r': 28, 'fore_r': -24, 'sword': -8}),
      RigKey(0.5, bones: {'torso': -16, 'upper_r': -24, 'fore_r': -4, 'sword': -56}),
      RigKey(1.0),
    ],
  );

  static const overpower = RigClip(
    name: 'overpower',
    length: 0.55,
    keys: [
      RigKey(0.0),
      RigKey(0.25, bones: {'torso': 6, 'upper_r': 16, 'sword': -12}),
      RigKey(0.45, bones: {'torso': -10, 'upper_r': -14, 'sword': -36}),
      RigKey(1.0),
    ],
  );

  static const rend = RigClip(
    name: 'rend',
    length: 0.7,
    keys: [
      RigKey(0.0),
      RigKey(0.3, bones: {'torso': 6, 'upper_r': 18, 'sword': 20}),
      RigKey(0.55, bones: {'torso': -10, 'upper_r': -22, 'sword': -30}),
      RigKey(1.0),
    ],
  );

  static const sweepingStrikes = RigClip(
    name: 'sweepingStrikes',
    length: 0.8,
    keys: [
      RigKey(0.0),
      RigKey(0.3, bones: {'torso': 12, 'upper_r': 24, 'sword': 28, 'upper_l': -10}),
      RigKey(0.6, bones: {'torso': -14, 'upper_r': -26, 'sword': -34, 'upper_l': 16}),
      RigKey(1.0),
    ],
  );

  static const bladestorm = RigClip(
    name: 'bladestorm',
    length: 0.9,
    keys: [
      RigKey(0.0, bones: {'upper_r': -12, 'upper_l': 12, 'sword': -8}),
      RigKey(0.25, bones: {'torso': 14, 'upper_r': -28, 'upper_l': 22, 'sword': 22}),
      RigKey(0.5, bones: {'torso': -14, 'upper_r': 16, 'upper_l': -24, 'sword': -30}),
      RigKey(0.75, bones: {'torso': 14, 'upper_r': -28, 'upper_l': 22, 'sword': 22}),
      RigKey(1.0, bones: {'sword': -8, 'upper_r': -8}),
    ],
  );

  static const armsExecute = RigClip(
    name: 'armsExecute',
    length: 0.8,
    keys: [
      RigKey(0.0),
      RigKey(0.35, rootX: 0, rootY: -3, bones: {'torso': 12, 'upper_r': 34, 'fore_r': -30, 'sword': 6}),
      RigKey(0.55, rootX: 0, rootY: 4, bones: {'torso': -18, 'upper_r': -28, 'sword': -62}),
      RigKey(1.0),
    ],
  );

  static const armsRally = RigClip(
    name: 'armsRally',
    length: 0.75,
    keys: [
      RigKey(0.0),
      RigKey(0.4, rootX: 0, rootY: -4, bones: {'torso': -10, 'head': -10, 'upper_l': 36, 'upper_r': -30}),
      RigKey(1.0, rootX: 0, rootY: -2, bones: {'torso': -6, 'upper_l': 28, 'upper_r': -22}),
    ],
  );

  static const berserkerStance = RigClip(
    name: 'berserkerStance',
    length: 0.7,
    keys: [
      RigKey(0.0),
      RigKey(0.4, bones: {'torso': -10, 'head': -4, 'upper_r': -20, 'sword': -18, 'upper_l': 22, 'fore_l': 12}),
      RigKey(1.0, bones: {'torso': -10, 'upper_r': -20, 'sword': -18, 'upper_l': 22}),
    ],
  );

  static const bloodthirst = RigClip(
    name: 'bloodthirst',
    length: 0.7,
    keys: [
      RigKey(0.0),
      RigKey(0.22, bones: {'torso': 6, 'upper_r': 16, 'fore_r': -8, 'sword': -10}),
      RigKey(0.42, bones: {'torso': -8, 'upper_r': -10, 'fore_r': -4, 'sword': -36}),
      RigKey(0.62, bones: {'torso': 4, 'upper_r': 10, 'sword': -8}),
      RigKey(0.85, bones: {'torso': -6, 'upper_r': -8, 'sword': -32}),
      RigKey(1.0),
    ],
  );

  static const whirlwind = RigClip(
    name: 'whirlwind',
    length: 0.85,
    keys: [
      RigKey(0.0, bones: {'upper_l': 16, 'upper_r': -16, 'sword': -6}),
      RigKey(0.35, bones: {'torso': 12, 'upper_l': 32, 'upper_r': -32, 'sword': 18}),
      RigKey(0.7, bones: {'torso': -12, 'upper_l': -8, 'upper_r': 20, 'sword': -36}),
      RigKey(1.0),
    ],
  );

  static const ragingBlow = RigClip(
    name: 'ragingBlow',
    length: 0.7,
    keys: [
      RigKey(0.0),
      RigKey(0.2, bones: {'torso': 8, 'upper_r': 18, 'sword': -6}),
      RigKey(0.4, bones: {'torso': -10, 'upper_r': -16, 'sword': -40}),
      RigKey(0.58, bones: {'torso': 6, 'upper_r': 12, 'sword': -8}),
      RigKey(0.8, bones: {'torso': -12, 'upper_r': -18, 'sword': -46}),
      RigKey(1.0),
    ],
  );

  static const enrageBuff = RigClip(
    name: 'enrageBuff',
    length: 0.6,
    keys: [
      RigKey(0.0),
      RigKey(0.4, bones: {'torso': -8, 'upper_l': 16, 'upper_r': -18, 'sword': -8, 'head': -4}),
      RigKey(0.7, bones: {'torso': -4, 'upper_l': 10, 'upper_r': -10}),
      RigKey(1.0),
    ],
  );

  static const deathWish = RigClip(
    name: 'deathWish',
    length: 0.75,
    keys: [
      RigKey(0.0),
      RigKey(0.4, bones: {'torso': -12, 'head': -6, 'upper_r': 20, 'sword': 16, 'upper_l': -16}),
      RigKey(1.0, bones: {'torso': -12, 'upper_r': 20, 'sword': 16, 'upper_l': -16}),
    ],
  );

  static const furyExecute = RigClip(
    name: 'furyExecute',
    length: 0.85,
    keys: [
      RigKey(0.0),
      RigKey(0.15, bones: {'torso': 6, 'upper_r': 14, 'sword': -4}),
      RigKey(0.3, bones: {'torso': -6, 'upper_r': -8, 'sword': -34}),
      RigKey(0.45, bones: {'torso': 4, 'upper_r': 8, 'sword': -8}),
      RigKey(0.6, bones: {'torso': -8, 'upper_r': -12, 'sword': -40}),
      RigKey(0.75, bones: {'torso': 4, 'upper_r': 8, 'sword': -6}),
      RigKey(0.9, bones: {'torso': -12, 'upper_r': -16, 'sword': -50}),
      RigKey(1.0),
    ],
  );

  static const enragedRegeneration = RigClip(
    name: 'enragedRegeneration',
    length: 0.9,
    keys: [
      RigKey(0.0),
      RigKey(0.4, rootX: 0, rootY: 5, bones: {'torso': 10, 'upper_l': -20, 'upper_r': 18, 'thigh_l': 18, 'thigh_r': -18}),
      RigKey(0.75, rootX: 0, rootY: -2, bones: {'torso': -4, 'upper_l': 12, 'upper_r': -12}),
      RigKey(1.0),
    ],
  );

  static const furyRecklessness = RigClip(
    name: 'furyRecklessness',
    length: 0.8,
    keys: [
      RigKey(0.0),
      RigKey(0.25, bones: {'torso': 8, 'upper_r': 20, 'sword': 24, 'upper_l': 24}),
      RigKey(0.5, bones: {'torso': -12, 'upper_r': -22, 'sword': -40, 'upper_l': -10}),
      RigKey(0.75, bones: {'torso': 6, 'sword': 18, 'upper_r': 12}),
      RigKey(1.0),
    ],
  );

  static const colossusSmash = RigClip(
    name: 'colossusSmash',
    length: 0.78,
    keys: [
      RigKey(0.0),
      RigKey(0.28, rootX: 0, rootY: -2, bones: {'torso': 14, 'upper_r': 36, 'fore_r': -28, 'sword': 10}),
      RigKey(0.5, rootX: 0, rootY: 3, bones: {'torso': -18, 'upper_r': -26, 'fore_r': -8, 'sword': -58}),
      RigKey(1.0),
    ],
  );

  static const dieByTheSword = RigClip(
    name: 'dieByTheSword',
    length: 0.75,
    keys: [
      RigKey(0.0),
      RigKey(0.32, bones: {'torso': 8, 'upper_l': -38, 'fore_l': -22, 'upper_r': 18, 'sword': 14, 'head': -4}),
      RigKey(0.55, bones: {'torso': 6, 'upper_l': -44, 'fore_l': -26, 'sword': 8}),
      RigKey(1.0, bones: {'torso': 6, 'upper_l': -44, 'fore_l': -26}),
    ],
  );

  static const armsCharge = RigClip(
    name: 'armsCharge',
    length: 0.72,
    keys: [
      RigKey(0.0),
      RigKey(0.22, rootX: 5, rootY: 1, bones: {'torso': -16, 'upper_l': -38, 'fore_l': -12, 'upper_r': 24, 'sword': 14, 'thigh_l': 30, 'shin_l': -32, 'thigh_r': -6}),
      RigKey(0.5, rootX: 12, rootY: 0, bones: {'torso': -10, 'upper_l': -18, 'upper_r': -14, 'sword': -40, 'thigh_l': -4, 'thigh_r': 26, 'shin_r': 16}),
      RigKey(1.0),
    ],
  );

  static const executeFury = RigClip(
    name: 'executeFury',
    length: 0.82,
    keys: [
      RigKey(0.0),
      RigKey(0.32, rootY: -2, bones: {'torso': 10, 'upper_r': 30, 'fore_r': -26, 'sword': 4, 'upper_l': 18, 'fore_l': 8}),
      RigKey(0.52, rootY: 3, bones: {'torso': -16, 'upper_r': -26, 'sword': -58, 'upper_l': -12}),
      RigKey(1.0),
    ],
  );

  static const piercingHowl = RigClip(
    name: 'piercingHowl',
    length: 0.82,
    keys: [
      RigKey(0.0),
      RigKey(0.3, rootX: 0, rootY: -3, bones: {'torso': 10, 'head': 12, 'upper_l': 28, 'upper_r': -28}),
      RigKey(0.55, rootX: 0, rootY: 4, bones: {'torso': 14, 'head': 14, 'upper_l': -16, 'upper_r': 16}),
      RigKey(1.0),
    ],
  );

  // ——— Rogue (Assassination / Combat / Subtlety) ———

  static const rogueBuilder = RigClip(
    name: 'rogueBuilder',
    length: 0.55,
    keys: [
      RigKey(0.0),
      RigKey(0.28, bones: {'torso': 6, 'upper_r': 22, 'fore_r': -14, 'upper_l': -8}),
      RigKey(0.5, bones: {'torso': -8, 'upper_r': -18, 'fore_r': -6, 'fore_l': 10}),
      RigKey(1.0),
    ],
  );

  static const rogueMutilate = RigClip(
    name: 'rogueMutilate',
    length: 0.65,
    keys: [
      RigKey(0.0),
      RigKey(0.22, bones: {'torso': 4, 'upper_r': 18, 'upper_l': -20, 'fore_r': -10, 'fore_l': 12}),
      RigKey(0.45, bones: {'torso': -6, 'upper_r': -14, 'upper_l': 16, 'fore_r': -4, 'fore_l': 8}),
      RigKey(0.7, bones: {'torso': 4, 'upper_r': 12, 'upper_l': -12}),
      RigKey(1.0),
    ],
  );

  static const rogueEnvenom = RigClip(
    name: 'rogueEnvenom',
    length: 0.6,
    keys: [
      RigKey(0.0),
      RigKey(0.35, bones: {'torso': -4, 'upper_l': 28, 'fore_l': 16, 'head': -4}),
      RigKey(0.55, bones: {'torso': 8, 'upper_r': -22, 'fore_r': -8, 'upper_l': 10}),
      RigKey(1.0),
    ],
  );

  static const rogueGarrote = RigClip(
    name: 'rogueGarrote',
    length: 0.7,
    keys: [
      RigKey(0.0),
      RigKey(0.3, rootX: 2, bones: {'torso': 10, 'upper_l': -32, 'fore_l': -18, 'upper_r': 8}),
      RigKey(0.55, bones: {'torso': -6, 'upper_l': -14, 'fore_l': 6, 'head': 4}),
      RigKey(1.0),
    ],
  );

  static const rogueRupture = RigClip(
    name: 'rogueRupture',
    length: 0.65,
    keys: [
      RigKey(0.0),
      RigKey(0.3, bones: {'torso': 8, 'upper_r': 24, 'fore_r': -16}),
      RigKey(0.52, bones: {'torso': -10, 'upper_r': -20, 'fore_r': 8}),
      RigKey(1.0),
    ],
  );

  static const rogueSliceAndDice = RigClip(
    name: 'rogueSliceAndDice',
    length: 0.55,
    keys: [
      RigKey(0.0),
      RigKey(0.35, bones: {'upper_r': -12, 'fore_r': 14, 'upper_l': 14, 'fore_l': -10, 'torso': 4}),
      RigKey(0.7, bones: {'upper_r': 8, 'fore_r': -8, 'torso': -2}),
      RigKey(1.0),
    ],
  );

  static const rogueKidneyShot = RigClip(
    name: 'rogueKidneyShot',
    length: 0.6,
    keys: [
      RigKey(0.0),
      RigKey(0.32, rootX: 3, bones: {'torso': -6, 'upper_r': 30, 'fore_r': -22}),
      RigKey(0.5, bones: {'torso': 6, 'upper_r': -8, 'fore_r': 10}),
      RigKey(1.0),
    ],
  );

  static const rogueFanOfKnives = RigClip(
    name: 'rogueFanOfKnives',
    length: 0.7,
    keys: [
      RigKey(0.0),
      RigKey(0.3, bones: {'upper_l': 38, 'upper_r': -38, 'fore_l': 12, 'fore_r': -12, 'torso': -4}),
      RigKey(0.55, rootY: 2, bones: {'upper_l': -16, 'upper_r': 16, 'fore_l': -8, 'fore_r': 8}),
      RigKey(1.0),
    ],
  );

  static const rogueColdBlood = RigClip(
    name: 'rogueColdBlood',
    length: 0.75,
    keys: [
      RigKey(0.0),
      RigKey(0.4, bones: {'torso': -8, 'head': -6, 'upper_l': -24, 'upper_r': -24, 'fore_l': -12, 'fore_r': -12}),
      RigKey(1.0, bones: {'torso': -6, 'head': -4, 'upper_l': -18, 'upper_r': -18}),
    ],
  );

  static const rogueVendetta = RigClip(
    name: 'rogueVendetta',
    length: 0.8,
    keys: [
      RigKey(0.0),
      RigKey(0.35, rootY: -3, bones: {'torso': -10, 'head': -8, 'upper_r': 34, 'fore_r': 8}),
      RigKey(0.65, bones: {'torso': -6, 'upper_r': 22, 'fore_r': 4}),
      RigKey(1.0),
    ],
  );

  static const rogueCloakOfShadows = RigClip(
    name: 'rogueCloakOfShadows',
    length: 0.8,
    keys: [
      RigKey(0.0),
      RigKey(0.4, bones: {'torso': 8, 'upper_l': -42, 'upper_r': -42, 'fore_l': -28, 'fore_r': -28, 'head': 6}),
      RigKey(1.0, bones: {'torso': 6, 'upper_l': -36, 'upper_r': -36, 'fore_l': -22, 'fore_r': -22}),
    ],
  );

  static const rogueCrimsonVial = RigClip(
    name: 'rogueCrimsonVial',
    length: 0.65,
    keys: [
      RigKey(0.0),
      RigKey(0.35, bones: {'upper_l': -36, 'fore_l': -22, 'head': 8, 'torso': 4}),
      RigKey(0.6, bones: {'upper_l': -28, 'fore_l': -16, 'torso': 2}),
      RigKey(1.0),
    ],
  );

  static const rogueBladeFlurry = RigClip(
    name: 'rogueBladeFlurry',
    length: 0.85,
    keys: [
      RigKey(0.0, bones: {'upper_l': 12, 'upper_r': -12}),
      RigKey(0.25, bones: {'torso': 10, 'upper_l': 28, 'upper_r': -28, 'fore_l': 8, 'fore_r': -8}),
      RigKey(0.5, bones: {'torso': -10, 'upper_l': -20, 'upper_r': 20}),
      RigKey(0.75, bones: {'torso': 8, 'upper_l': 24, 'upper_r': -24}),
      RigKey(1.0),
    ],
  );

  static const rogueSprint = RigClip(
    name: 'rogueSprint',
    length: 0.55,
    keys: [
      RigKey(0.0),
      RigKey(0.35, rootY: 2, bones: {'torso': -12, 'thigh_l': 20, 'thigh_r': -8, 'shin_l': -18, 'upper_r': 12}),
      RigKey(0.7, bones: {'torso': -8, 'thigh_l': 14, 'thigh_r': -4}),
      RigKey(1.0),
    ],
  );

  static const rogueVanish = RigClip(
    name: 'rogueVanish',
    length: 0.7,
    keys: [
      RigKey(0.0),
      RigKey(0.35, rootY: 6, bones: {'torso': 14, 'head': 10, 'upper_l': -28, 'upper_r': -28, 'thigh_l': 12, 'thigh_r': 12}),
      RigKey(0.6, rootY: 8, bones: {'torso': 10, 'head': 8, 'upper_l': -36, 'upper_r': -36}),
      RigKey(1.0, rootY: 8, bones: {'torso': 10, 'upper_l': -32, 'upper_r': -32}),
    ],
  );

  static const rogueKillingSpree = RigClip(
    name: 'rogueKillingSpree',
    length: 0.9,
    keys: [
      RigKey(0.0),
      RigKey(0.2, rootX: 2, bones: {'torso': -8, 'upper_l': 20, 'upper_r': -20}),
      RigKey(0.45, rootX: -2, bones: {'torso': 8, 'upper_l': -18, 'upper_r': 18}),
      RigKey(0.7, rootX: 2, bones: {'torso': -6, 'upper_l': 16, 'upper_r': -16}),
      RigKey(1.0),
    ],
  );

  static const rogueAdrenalineRush = RigClip(
    name: 'rogueAdrenalineRush',
    length: 0.75,
    keys: [
      RigKey(0.0),
      RigKey(0.35, rootY: -4, bones: {'torso': -8, 'upper_l': 32, 'upper_r': 32, 'fore_l': 8, 'fore_r': 8}),
      RigKey(0.65, bones: {'torso': -4, 'upper_l': 20, 'upper_r': 20}),
      RigKey(1.0),
    ],
  );

  static const rogueHemorrhage = RigClip(
    name: 'rogueHemorrhage',
    length: 0.6,
    keys: [
      RigKey(0.0),
      RigKey(0.3, bones: {'torso': 6, 'upper_r': 20, 'fore_r': -12, 'upper_l': -6}),
      RigKey(0.52, bones: {'torso': -8, 'upper_r': -16, 'fore_r': 6}),
      RigKey(1.0),
    ],
  );

  static const rogueBackstab = RigClip(
    name: 'rogueBackstab',
    length: 0.7,
    keys: [
      RigKey(0.0),
      RigKey(0.28, rootX: -3, bones: {'torso': 12, 'upper_l': -28, 'fore_l': -14}),
      RigKey(0.5, bones: {'torso': -14, 'upper_l': -10, 'fore_l': -6, 'upper_r': 14}),
      RigKey(1.0),
    ],
  );

  static const rogueShadowstep = RigClip(
    name: 'rogueShadowstep',
    length: 0.55,
    keys: [
      RigKey(0.0),
      RigKey(0.25, rootY: 4, bones: {'torso': 8, 'thigh_l': 16, 'thigh_r': 16, 'upper_r': -12}),
      RigKey(0.5, rootY: 0, bones: {'torso': -4, 'thigh_l': -6, 'thigh_r': 10}),
      RigKey(1.0),
    ],
  );

  static const roguePremeditation = RigClip(
    name: 'roguePremeditation',
    length: 0.6,
    keys: [
      RigKey(0.0),
      RigKey(0.4, bones: {'torso': -6, 'upper_l': -18, 'upper_r': -18, 'fore_l': -10, 'fore_r': -10, 'head': -4}),
      RigKey(1.0, bones: {'torso': -4, 'upper_l': -12, 'upper_r': -12}),
    ],
  );

  static const rogueShadowDance = RigClip(
    name: 'rogueShadowDance',
    length: 0.85,
    keys: [
      RigKey(0.0),
      RigKey(0.3, rootY: -2, bones: {'torso': -10, 'upper_l': 26, 'upper_r': -26, 'head': -6}),
      RigKey(0.55, bones: {'torso': 8, 'upper_l': -20, 'upper_r': 20}),
      RigKey(0.8, bones: {'torso': -6, 'upper_l': 18, 'upper_r': -18}),
      RigKey(1.0),
    ],
  );

  static const rogueCheapShot = RigClip(
    name: 'rogueCheapShot',
    length: 0.65,
    keys: [
      RigKey(0.0),
      RigKey(0.3, rootX: 2, bones: {'torso': -8, 'upper_r': 34, 'fore_r': -18, 'upper_l': 20}),
      RigKey(0.55, bones: {'torso': 4, 'upper_r': -6, 'fore_r': 8}),
      RigKey(1.0),
    ],
  );

  static const roguePreparation = RigClip(
    name: 'roguePreparation',
    length: 0.75,
    keys: [
      RigKey(0.0),
      RigKey(0.35, bones: {'torso': 6, 'upper_l': -30, 'fore_l': -16, 'upper_r': 24, 'fore_r': 10}),
      RigKey(0.65, bones: {'torso': -4, 'upper_l': -18, 'upper_r': 14}),
      RigKey(1.0),
    ],
  );

  static const rogueSecretTechnique = RigClip(
    name: 'rogueSecretTechnique',
    length: 0.9,
    keys: [
      RigKey(0.0),
      RigKey(0.25, bones: {'upper_l': 30, 'upper_r': -30, 'torso': -6}),
      RigKey(0.5, rootY: 3, bones: {'torso': 10, 'upper_l': -24, 'upper_r': 24}),
      RigKey(0.75, bones: {'torso': -8, 'upper_l': 20, 'upper_r': -20}),
      RigKey(1.0),
    ],
  );

  // ——— Priest (Discipline / Holy Priest / Shadow) ———

  /// Priest holy cast — raised hands; named per spell in [forName].
  static const priestHolyCast = RigClip(
    name: 'priestHolyCast',
    length: 0.62,
    keys: [
      RigKey(0),
      RigKey(0.42, rootY: -4, bones: {
        'torso': -6,
        'head': -4,
        'upper_l': 40,
        'upper_r': -34,
        'fore_l': 22,
        'fore_r': -16,
      }),
      RigKey(1),
    ],
  );

  /// Priest void cast — one hand reaches; Shadow stays on healer body.
  static const priestShadowCast = RigClip(
    name: 'priestShadowCast',
    length: 0.66,
    keys: [
      RigKey(0),
      RigKey(0.38, rootY: -3, bones: {
        'torso': -8,
        'head': -6,
        'upper_l': 22,
        'fore_l': 10,
        'upper_r': -46,
        'fore_r': -26,
      }),
      RigKey(1),
    ],
  );

  /// Channeled bolts (Penance, Mind Flay).
  static const priestChannel = RigClip(
    name: 'priestChannel',
    length: 0.82,
    keys: [
      RigKey(0),
      RigKey(0.45, rootY: -3, bones: {
        'torso': -10,
        'head': -8,
        'upper_l': 34,
        'fore_l': 18,
        'upper_r': 30,
        'fore_r': 12,
      }),
      RigKey(0.72, rootY: -2, bones: {
        'torso': -8,
        'upper_l': 30,
        'fore_l': 14,
        'upper_r': 26,
        'fore_r': 10,
      }),
      RigKey(1),
    ],
  );

  /// Holy nova, Halo, Psychic Scream, circle heals.
  static const priestRadiant = RigClip(
    name: 'priestRadiant',
    length: 0.76,
    keys: [
      RigKey(0),
      RigKey(0.38, bones: {
        'upper_l': 42,
        'fore_l': 10,
        'upper_r': -42,
        'fore_r': -10,
        'torso': -4,
        'head': -2,
      }),
      RigKey(0.58, rootY: 2, bones: {
        'upper_l': -10,
        'fore_l': -6,
        'upper_r': 10,
        'fore_r': 6,
        'torso': 4,
      }),
      RigKey(1),
    ],
  );

  /// Shields, barriers, emergency wards.
  static const priestWard = RigClip(
    name: 'priestWard',
    length: 0.72,
    keys: [
      RigKey(0),
      RigKey(0.36, bones: {
        'torso': 4,
        'head': -6,
        'upper_l': -44,
        'fore_l': -26,
        'upper_r': 18,
        'fore_r': 8,
      }),
      RigKey(1, bones: {'torso': 4, 'upper_l': -44, 'fore_l': -26}),
    ],
  );

  /// Short recoil. Warrior keeps the shared hit. The others are not that chop.
  static const hit = RigClips.hit;

  static const hitRogue = RigClip(
    name: 'hitRogue',
    length: 0.28,
    keys: [
      RigKey(0),
      RigKey(0.4, rootY: 5, bones: {
        'torso': 10,
        'head': 14,
        'thigh_l': 4,
        'thigh_r': 4,
        'upper_l': -16,
        'upper_r': 16,
      }),
      RigKey(1),
    ],
  );

  static const hitMage = RigClip(
    name: 'hitMage',
    length: 0.28,
    keys: [
      RigKey(0),
      RigKey(0.4, rootX: -3, bones: {
        'torso': -8,
        'head': -6,
        'upper_l': -28,
        'upper_r': 22,
        'fore_l': -16,
        'fore_r': 14,
      }),
      RigKey(1),
    ],
  );

  static const castSpell = RigClips.cast;
  static const meleeSwing = RigClips.attack;

  static const hitHealer = RigClip(
    name: 'hitHealer',
    length: 0.28,
    keys: [
      RigKey(0),
      RigKey(0.4, bones: {
        'torso': 4,
        'head': 6,
        'upper_l': -42,
        'upper_r': 42,
        'fore_l': -48,
        'fore_r': 48,
      }),
      RigKey(1),
    ],
  );

  static RigClip? forName(String? name) {
    if (name == null) return null;
    final druid = _DruidRigAbilityClips.byAbilityName[name];
    if (druid != null) return druid;
    final shaman = ShamanRigAbilityClips.forName(name);
    if (shaman != null) return shaman;
    final hunter = _RigAbilityClipsHunter.clipFor(name);
    if (hunter != null) return hunter;
    final dk = _RigAbilityClipRegistryDeathKnight.byAbilityName[name];
    if (dk != null) return dk;
    final warlock = _WarlockRigClips.forName(name);
    if (warlock != null) return warlock;
    return switch (name) {
      'hit' => hit,
    'hitRogue' => hitRogue,
    'hitMage' => hitMage,
    'hitHealer' => hitHealer,
    'defensiveStance' => defensiveStance,
    'charge' => charge,
    'armsCharge' => armsCharge,
    'shieldBlock' => shieldBlock,
    'thunderClap' => thunderClap,
    'devastate' => devastate,
    'taunt' => taunt,
    'demoralizingShout' => demoralizingShout,
    'shieldSlam' => shieldSlam,
    'commandingShout' => commandingShout,
    'revenge' => revenge,
    'shockwave' => shockwave,
    'lastStand' => lastStand,
    'shieldWall' => shieldWall,
    'armsStance' => armsStance,
    'mortalStrike' => mortalStrike,
    'overpower' => overpower,
    'rend' => rend,
    'sweepingStrikes' => sweepingStrikes,
    'bladestorm' => bladestorm,
    'armsExecute' => armsExecute,
    'armsRally' => armsRally,
    'berserkerStance' => berserkerStance,
    'bloodthirst' => bloodthirst,
    'whirlwind' => whirlwind,
    'ragingBlow' => ragingBlow,
    'enrageBuff' => enrageBuff,
    'deathWish' => deathWish,
    'furyExecute' => furyExecute,
    'enragedRegeneration' => enragedRegeneration,
    'furyRecklessness' => furyRecklessness,
    'colossusSmash' => colossusSmash,
    'dieByTheSword' => dieByTheSword,
    'executeFury' => executeFury,
    'piercingHowl' => piercingHowl,
    'mutilate' => rogueMutilate,
    'envenom' => rogueEnvenom,
    'garrote' => rogueGarrote,
    'rupture' => rogueRupture,
    'coldBlood' => rogueColdBlood,
    'fanOfKnives' => rogueFanOfKnives,
    'vendetta' => rogueVendetta,
    'cloakOfShadows' => rogueCloakOfShadows,
    'crimsonVial' => rogueCrimsonVial,
    'kidneyShotAssa' => rogueKidneyShot,
    'sliceAndDice' => rogueSliceAndDice,
    'kidneyShot' => rogueKidneyShot,
    'bladeFlurry' => rogueBladeFlurry,
    'sprint' => rogueSprint,
    'vanish' => rogueVanish,
    'killingSpree' => rogueKillingSpree,
    'fanOfKnivesCombat' => rogueFanOfKnives,
    'adrenalineRush' => rogueAdrenalineRush,
    'revealingStrike' => rogueBuilder,
    'hemorrhage' => rogueHemorrhage,
    'backstab' => rogueBackstab,
    'shadowstep' => rogueShadowstep,
    'premeditation' => roguePremeditation,
    'shadowDance' => rogueShadowDance,
    'fanOfKnivesSub' => rogueFanOfKnives,
    'cheapShot' => rogueCheapShot,
    'preparation' => roguePreparation,
    'secretTechnique' => rogueSecretTechnique,
    // Priest — Discipline / Holy Priest / Shadow (before mage/registry fallbacks).
    'powerWordShield' => priestWard,
    'prayerOfMending' => priestHolyCast,
    'penance' => priestChannel,
    'powerWordFortitude' => priestWard,
    'flashHeal' => priestHolyCast,
    'painSuppression' => priestWard,
    'powerInfusion' => priestHolyCast,
    'powerWordBarrier' => priestWard,
    'halo' => priestRadiant,
    'shadowfiendDisc' => priestShadowCast,
    'renew' => priestHolyCast,
    'holyPriestFlash' => priestHolyCast,
    'circleOfHealing' => priestRadiant,
    'guardianSpirit' => priestWard,
    'holyPriestNova' => priestRadiant,
    'divineHymn' => priestRadiant,
    'desperatePrayer' => priestWard,
    'holyFire' => priestHolyCast,
    'holyWordSanctify' => priestRadiant,
    'prayerOfMendingHoly' => priestHolyCast,
    'mindFlay' => priestChannel,
    'vampiricTouch' => priestShadowCast,
    'devouringPlague' => priestShadowCast,
    'shadowWordPain' => priestShadowCast,
    'mindSear' => priestRadiant,
    'psychicScream' => priestRadiant,
    'mindBlast' => priestShadowCast,
    'dispersion' => priestWard,
    'shadowWordDeath' => priestShadowCast,
    'shadowfiendShadow' => priestShadowCast,
      final registered =>
          _PaladinAbilityClips.forName(registered) ??
          RigMageAbilityClips.forAbilityName(registered) ??
          _RigAbilityClipRegistry.byAbilityName[registered],
    };
  }

  /// How long a named pose should stay up. Zero when this ability has no clip.
  static double holdFor(String? name) => forName(name)?.length ?? 0;
}
