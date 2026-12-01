import '../models/hero.dart';
import '../models/hero_spec.dart';
import '../models/loot.dart';
import 'hero_anim_state.dart';

/// Which of the three baked warrior looks to show.
///
/// Visual only: this does not change stats, loot, economy, or saves.
enum WarriorGearLook { none, low, high }

/// Pose names on the baked 96×168 innkeeper-style warrior sheets.
abstract final class WarriorBakedPose {
  static const idle = 'idle';
  static const walk1 = 'walk1';
  static const walk2 = 'walk2';
  static const windup = 'windup';
  static const swing = 'swing';
  static const block = 'block';
  static const dodge = 'dodge';
  static const parry = 'parry';
  static const hit = 'hit';
  static const death = 'death';
  static const victory = 'victory';

  static const order = <String>[
    idle,
    walk1,
    walk2,
    windup,
    swing,
    block,
    dodge,
    parry,
    hit,
    death,
    victory,
  ];
}

/// Warrior-class-only hookup of the baked none/low/high sheets.
///
/// Other classes, including paladin / death knight / guardian druid (who
/// share [BodyFamily.warrior] paper dolls), keep [HeroRigPainter].
///
/// Flip [enabled] to restore the paper doll on the warrior without a revert.
abstract final class WarriorBakedLook {
  static const bool enabled = true;

  static const int cellW = 96;
  static const int cellH = 168;
  static const int baselineY = 164;

  /// Measured standing height of the baked idle cells (feet at [baselineY]).
  static const int standingH = 104;

  /// Live 128×128 warrior [body_idle] metrics, used so the baked figure
  /// plants its feet with the same standing height as neighboring dolls.
  static const double refCanvas = 128;
  static const double refFeetY = 121;
  static const double refStandingH = 113;

  static const assetRoot = 'assets/custom/hero_proto/warrior/baked';

  /// Jewelry / thrown / potions never pick the body look.
  static const visibleSlots = <EquipmentSlot>{
    EquipmentSlot.head,
    EquipmentSlot.shoulder,
    EquipmentSlot.chest,
    EquipmentSlot.waist,
    EquipmentSlot.legs,
    EquipmentSlot.boots,
    EquipmentSlot.wrist,
    EquipmentSlot.hands,
    EquipmentSlot.cloak,
    EquipmentSlot.weapon,
    EquipmentSlot.offHand,
  };

  /// Mid-run gear starts reading as the low kit.
  static const int lowItemLevel = 15;

  /// Late / strong gear starts reading as the high kit.
  static const int highItemLevel = 40;

  static bool applies(PartyHero hero) =>
      enabled && hero.spec.classId == HeroClassId.warrior;

  static String assetPath(WarriorGearLook look, String pose) {
    final frame = WarriorBakedPose.order.contains(pose)
        ? pose
        : WarriorBakedPose.idle;
    return '$assetRoot/${look.name}/$frame.png';
  }

  static List<String> get allAssetPaths => [
    for (final look in WarriorGearLook.values)
      for (final pose in WarriorBakedPose.order) assetPath(look, pose),
  ];

  /// Visual-only pick from existing equipped rarity / itemLevel.
  ///
  /// - [WarriorGearLook.high]: any visible piece is epic or legendary, or
  ///   has effective itemLevel ≥ [highItemLevel].
  /// - [WarriorGearLook.low]: any visible piece is uncommon or rare, or
  ///   has effective itemLevel ≥ [lowItemLevel].
  /// - [WarriorGearLook.none]: unequipped, or only common starter-grade
  ///   pieces (starter kit is common, itemLevel 5).
  ///
  /// The strongest visible piece wins. Rings, necks, trinkets, thrown
  /// weapons and consumables are ignored so jewelry cannot swap the body.
  static WarriorGearLook resolve(PartyHero hero) {
    var bestRarity = -1;
    var bestLevel = 0;
    for (final slot in visibleSlots) {
      final item = hero.equipped[slot];
      if (item == null) continue;
      if (item.rarity.index > bestRarity) bestRarity = item.rarity.index;
      final level = item.effectiveItemLevel;
      if (level > bestLevel) bestLevel = level;
    }
    if (bestRarity >= LootRarity.epic.index || bestLevel >= highItemLevel) {
      return WarriorGearLook.high;
    }
    if (bestRarity >= LootRarity.uncommon.index || bestLevel >= lowItemLevel) {
      return WarriorGearLook.low;
    }
    return WarriorGearLook.none;
  }

  /// Map a live [HeroAnimPose] onto one of the 11 baked frames.
  ///
  /// Combat math is unchanged: this only picks a picture. Block uses the
  /// existing [HeroAnimPose.blocking] flag (shield-block timer). Dodge and
  /// parry frames play when [abilityName] says so; live avoidance is still
  /// the DODGE / PARRY floater (no combat hook is added here).
  static String frameFor(HeroAnimPose pose) {
    final name = pose.abilityName ?? '';
    if (pose.kind == HeroAnimKind.death) return WarriorBakedPose.death;
    if (pose.kind == HeroAnimKind.hit || _isHitName(name)) {
      return WarriorBakedPose.hit;
    }
    if (_isDodgeName(name)) return WarriorBakedPose.dodge;
    if (_isParryName(name)) return WarriorBakedPose.parry;
    if (_isBlockName(name)) return WarriorBakedPose.block;
    if (_isChargeName(name)) {
      return pose.progress < 0.45
          ? WarriorBakedPose.windup
          : WarriorBakedPose.swing;
    }
    switch (pose.kind) {
      case HeroAnimKind.death:
        return WarriorBakedPose.death;
      case HeroAnimKind.hit:
        return WarriorBakedPose.hit;
      case HeroAnimKind.victory:
        return WarriorBakedPose.victory;
      case HeroAnimKind.attack:
      case HeroAnimKind.cast:
        return pose.progress < 0.45
            ? WarriorBakedPose.windup
            : WarriorBakedPose.swing;
      case HeroAnimKind.walk:
        return pose.frame == 0
            ? WarriorBakedPose.walk1
            : WarriorBakedPose.walk2;
      case HeroAnimKind.idle:
        return pose.blocking ? WarriorBakedPose.block : WarriorBakedPose.idle;
    }
  }

  static bool _isHitName(String name) =>
      name == 'hit' ||
      name == 'hitRogue' ||
      name == 'hitMage' ||
      name == 'hitHealer';

  static bool _isDodgeName(String name) =>
      name == 'dodge' || name.toLowerCase().endsWith('dodge');

  static bool _isParryName(String name) =>
      name == 'parry' || name.toLowerCase().endsWith('parry');

  static bool _isBlockName(String name) =>
      name == 'shieldBlock' ||
      name == 'shieldWall' ||
      name == 'lastStand' ||
      name == 'block';

  static bool _isChargeName(String name) =>
      name == 'charge' || name == 'intercept' || name == 'intervene';
}
