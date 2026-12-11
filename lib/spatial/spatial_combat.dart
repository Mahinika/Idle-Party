import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../core/boss_finale.dart';
import '../core/ability_mastery.dart';
import '../core/audio_assets.dart';
import '../core/blessing_constellation.dart';
import '../core/boss_hit_stop.dart';
import '../core/combat_feel.dart';
import '../ui/shell/combat_payoff_lines.dart';
import '../core/enemy_flavor.dart';
import '../core/game_logic.dart';
import '../core/gear/find_upgrade.dart';
import '../core/gauntlet_anomaly.dart';
import '../core/gauntlet_pact.dart';
import '../core/game_state.dart';
import '../core/keystone.dart';
import '../core/loot_pipeline.dart';
import '../models/class_ability.dart';
import '../models/combat_ratings.dart';
import '../models/dungeon_room.dart';
import '../models/enemy.dart';
import '../models/gear_set.dart';
import '../models/hero.dart';
import '../models/hero_spec.dart';
import '../models/loot.dart';
import '../models/spec_mastery.dart';
import '../models/spell_bolt_style.dart';
import '../models/combat_numbers_density.dart';
import '../models/vfx_quality.dart';
import '../assets/kenney_assets.dart';
import '../visual/rig/rig_ability_clips.dart';
import 'combat_avoidance.dart';
import '../core/film_capture_gate.dart';
import '../core/film_runtime.dart';
import 'combat_floater_layout.dart';
import 'hideout_stash.dart';
import 'loot_glow_hold.dart';
import 'party_room_mark.dart';
import 'room_beat_callout.dart';
import 'room_happening.dart';
import 'tile_map.dart';
import 'waypoint_cache.dart';

import 'ability_effects.dart';
import 'enemy_specials.dart';
export 'ability_effects.dart' show AbilityEffectRunner;
export 'kit_migrated_casts.dart' show KitNamedCasts;
export '../models/spell_bolt_style.dart';

part 'hero_focus.dart';
part 'aoe_aim.dart';
part 'combat_presence.dart';
part 'spell_vfx.dart';
part 'spell_particles.dart';
part 'combat_pathing.dart';
part 'combat_damage.dart';
part 'combat_payoff_feel.dart';
part 'floor_flow.dart';
part 'spell_look.dart';
part 'combat_audio_cues.dart';
part 'combat_audio_feel.dart';
part 'room_happening_step.dart';

enum SpatialTeam { hero, enemy }

bool actorIsTank(SpatialActor h) {
  final id = h.heroSpecId;
  if (id == null) return false;
  return HeroSpecs.def(id).isTank;
}

bool actorIsHealer(SpatialActor h) {
  final id = h.heroSpecId;
  if (id == null) return false;
  return HeroSpecs.def(id).isHealer;
}

bool actorIsMeleeDps(SpatialActor h) {
  final id = h.heroSpecId;
  if (id == null) return false;
  return HeroSpecs.def(id).roleTag == SpecRoleTag.meleeDps;
}

/// Personal ATK fraction for BM / Demo / Unholy companions.
/// BM stays the pet-family leader; Unholy ghoul is a disease assist.
double _classCompanionAtkScale(HeroSpecId spec) {
  return switch (spec) {
    HeroSpecId.beastMastery => 0.51,
    HeroSpecId.unholy => 0.40,
    HeroSpecId.demonology => 0.30,
    _ => 0.36,
  };
}

String _classCompanionLabel(HeroSpecId spec) {
  return switch (spec) {
    HeroSpecId.beastMastery => 'Packmate',
    HeroSpecId.demonology => 'Felguard',
    HeroSpecId.unholy => 'Ghoul',
    _ => 'Pet',
  };
}

/// Resource return on a successful combat hit (melee direct or projectile).
/// [skipRageTank] when the caller already applied tank/rage-from-dealt.
void _grantCombatResource(
  SpatialActor hero, {
  required int dealt,
  bool skipRageTank = false,
}) {
  final resource = _actorResource(hero);
  if (!skipRageTank) {
    if (actorIsTank(hero) || resource == SpecResource.rage) {
      SpatialCombat.gainRage(hero, 4 + dealt * 0.15);
    }
  }
  if (resource == SpecResource.mana && !actorIsHealer(hero)) {
    SpatialCombat.gainRage(hero, 4);
  }
  if (resource == SpecResource.energy || resource == SpecResource.runic) {
    SpatialCombat.gainRage(hero, 5);
  }
}

SpecResource? _actorResource(SpatialActor h) {
  final id = h.heroSpecId;
  if (id != null) return HeroSpecs.def(id).resource;
  return switch (h.heroRole) {
    HeroRole.warrior => SpecResource.rage,
    HeroRole.rogue => SpecResource.energy,
    HeroRole.healer || HeroRole.mage => SpecResource.mana,
    null => null,
  };
}

bool _partyHeroIsTank(PartyHero hero) => hero.spec.isTank;

MasteryCombatant masteryView(SpatialActor a) => MasteryCombatant(
  specId: a.heroSpecId,
  masteryPoints: a.masteryPoints,
  rage: a.rage,
  hp: a.hp,
  maxHp: a.effectiveMaxHp,
  rooted: a.rootTimer > 0,
  eclipseArcane: (a.buffTimers['eclipse_arcane'] ?? 0) > 0,
  eclipseNature: (a.buffTimers['eclipse_nature'] ?? 0) > 0,
);

void applyEnemyRoot(SpatialActor enemy, double baseDuration) {
  final dr = enemy.ccRootDrLevel;
  final dur = CombatAvoidance.ccRootDuration(baseDuration, dr);
  if (dur <= 0) return;
  enemy.rootTimer = math.max(enemy.rootTimer, dur);
  enemy.ccRootDrLevel = math.min(3, dr + 1);
}

/// Root plus a real stop: no swing and no special until it ends.
void applyEnemyStun(SpatialActor enemy, double baseDuration) {
  applyEnemyRoot(enemy, baseDuration);
  if (enemy.rootTimer <= 0) return;
  enemy.stunTimer = math.max(enemy.stunTimer, enemy.rootTimer);
}

void _syncHeroCataStats(SpatialActor actor, PartyHero hero, GameState state) {
  final ratings = state.ratingsFor(hero);
  actor.attack = state.effectiveHeroAttack(hero);
  actor.physicalAttack = ratings.physicalAttack;
  actor.spellPower = ratings.spellPower;
  actor.dodgePercent = ratings.dodgePercent;
  actor.parryPercent = ratings.parryPercent;
  actor.masteryPoints = ratings.masteryPoints;
  actor.blockChance =
      SpecMastery.blockChance(
        MasteryCombatant(
          specId: hero.specId,
          masteryPoints: ratings.masteryPoints,
        ),
      ) +
      BlessingConstellation.blockChanceAdd(state);
  actor.uncrittable = hero.spec.isTank;
  actor.defense = state.effectiveHeroDefense(hero);
  actor.spellCrit = state.effectiveHeroCrit(hero).clamp(0, 75);
}

class SpatialActor {
  SpatialActor({
    required this.id,
    required this.name,
    required this.team,
    required this.x,
    required this.y,
    required this.hp,
    required this.maxHp,
    required this.attack,
    required this.defense,
    required this.moveSpeed,
    required this.attackRange,
    required this.attackCooldown,
    this.assetIndex = 0,
    this.role = EnemyRole.normal,
    this.archetype = EnemyArchetype.brute,
    this.heroRole,
    this.heroSpecId,
    this.partyIndex,
    this.heroLevel = 1,
    this.fireCooldown = 0,
    this.pattern = ProjectilePattern.single,
    this.ranged = false,
    this.preferredRange,
    this.chamberIndex = 0,
    this.isPet = false,
    this.petOwnerId,
    this.petLifeTimer = 0,
    this.dormant = false,
    this.bossEcho = false,
    this.blockValue = 0,
    this.spiritRegenBonus = 0,
    this.mp5RegenBonus = 0,
    this.physicalAttack = 0,
    this.spellPower = 0,
    this.dodgePercent = 0,
    this.parryPercent = 0,
    this.blockChance = 0,
    this.masteryPoints = 0,
    this.uncrittable = false,
  });

  final String id;
  final String name;
  final SpatialTeam team;
  double x;
  double y;
  int hp;
  int maxHp;
  int attack;
  int defense;

  /// Gear crit chance (0–75). Kit spells and heals roll this, not only whites.
  int spellCrit = 5;
  int physicalAttack;
  int spellPower;
  double dodgePercent;
  double parryPercent;
  double blockChance;
  double masteryPoints;
  bool uncrittable;
  double moveSpeed;

  /// Tiles per second for the drawn charge. Gameplay [x]/[y] is already the
  /// landing. Three sim steps (2× pace plus one catch-up step) stay under a
  /// tile, which is the camera's follow band, so the view copies the slide
  /// instead of dropping into the retarget glide.
  static const double pictureRushTilesPerSec = 18;
  double pictureRushFromX = 0;
  double pictureRushFromY = 0;
  double pictureRushLeft = 0;
  double pictureRushSpan = 0;

  final double attackRange;
  double attackCooldown;
  final int assetIndex;
  final EnemyRole role;
  final EnemyArchetype archetype;
  final HeroRole? heroRole;

  /// Talent-tree kit identity (party heroes).
  final HeroSpecId? heroSpecId;

  /// Index into [GameState.heroes] when this is a party member.
  final int? partyIndex;

  /// Where the body is drawn. A charge keeps combat on [x]/[y] and slides
  /// the picture from the takeoff so the camera can stay with it.
  ({double x, double y}) picturePoint() {
    if (pictureRushLeft <= 0 || pictureRushSpan <= 0) return (x: x, y: y);
    final t = (pictureRushLeft / pictureRushSpan).clamp(0.0, 1.0);
    return (
      x: x + (pictureRushFromX - x) * t,
      y: y + (pictureRushFromY - y) * t,
    );
  }

  void beginPictureRush(double fromX, double fromY) {
    final dx = x - fromX;
    final dy = y - fromY;
    final dist = math.sqrt(dx * dx + dy * dy);
    if (dist < 0.75) {
      pictureRushLeft = 0;
      return;
    }
    pictureRushFromX = fromX;
    pictureRushFromY = fromY;
    pictureRushSpan = dist / pictureRushTilesPerSec;
    pictureRushLeft = pictureRushSpan;
  }

  void tickPictureRush(double dt) {
    if (pictureRushLeft <= 0 || dt <= 0) return;
    pictureRushLeft = math.max(0, pictureRushLeft - dt);
  }

  /// Snapshot of hero level for ability unlock checks.
  int heroLevel;

  double fireCooldown;
  final ProjectilePattern pattern;
  final bool ranged;
  final double? preferredRange;
  final int chamberIndex;
  final bool isPet;

  /// Hero id that owns a temporary summon (Army / Spirit Wolves).
  final String? petOwnerId;

  /// Seconds remaining for temporary pets; 0 = permanent companion.
  double petLifeTimer;

  /// Flat damage blocked while Shield Block is active (Str/20).
  final int blockValue;

  /// Extra mana regen /s from Spirit (casters).
  final double spiritRegenBonus;

  /// Extra mana regen /s from Mp5 gear.
  final double mp5RegenBonus;

  /// Seconds until Spirit regen recovers after taking damage (5SR).
  double spiritRegenPaused = 0;

  /// CC diminishing-return stack for roots/stuns.
  int ccRootDrLevel = 0;

  /// Cast-bar lockout for signature spells.
  double castingTimer = 0;

  /// Initial cast length (seconds) while [castingTimer] counts down — for UI ring.
  double castingDuration = 0;
  String? pendingCastDef;

  /// Waiting for chamber unlock (gated rooms).
  bool dormant;

  /// Gauntlet anomaly: this trash body may fire a cave boss tell.
  final bool bossEcho;

  /// Brief visual punch when the actor attacks (seconds remaining).
  double attackFlash = 0;

  /// Brief cast VFX timer (seconds remaining) for cast anim.
  double castFlash = 0;

  /// Which ability the rig should pose. Not saved.
  AbilityId? animAbility;

  /// Seconds into [animAbility]'s pose, and how long that pose should hold.
  double poseTime = 0;
  double poseHold = 0;

  /// Brief hit flinch timer (seconds remaining).
  double hitFlash = 0;

  /// World aim of the last attack (for lunge / facing during [attackFlash]).
  double attackAimX = 0;
  double attackAimY = 0;

  /// Smoothed facing aim (lerps toward attack / move target).
  double faceAimX = 0;
  double faceAimY = 0;

  /// Steering velocity in tiles/sec (soft inertia).
  double vx = 0;
  double vy = 0;

  /// 0–1 personality: higher breaks pack leash sooner / prefers nearer foes.
  double impatience = 0.5;

  /// Preferred-range multiplier (Fire panic kite >1, Arcane closer <1).
  double kiteMul = 1.0;

  /// Sidestep bias while kiting (−1 / +1).
  double kiteSide = 0;

  /// Focus this enemy locked its approach bearing against.
  String? approachFocusId;

  /// Where the approach started. Keeps slot facing stable so packs don't orbit.
  double approachX = 0;
  double approachY = 0;

  /// Where the focus stood when the approach locked. Relock if they move far.
  double approachHeroX = 0;
  double approachHeroY = 0;

  /// Stable arc slot around the current melee focus (hysteresis).
  String? meleeRingFocusId;
  int meleeRingSlot = -1;

  /// Seconds until another speech bark may fire.
  double barkCd = 0;

  /// One low-HP bark per distress streak.
  bool lowHpBarked = false;

  /// Class resource 0?100 (rage / mana / energy).
  double rage = 0;

  /// Per-ability cooldown remaining (AbilityId.name ? seconds).
  final Map<String, double> abilityCd = <String, double>{};

  double shieldBlockTimer = 0;
  double shieldWallTimer = 0;
  double lastStandTimer = 0;
  int bonusMaxHp = 0;

  /// Brief VFX/HUD flag after Shockwave.
  double shockwaveFlash = 0;

  /// Next melee is Shield Slam / Revenge empowered.
  bool queuedShieldSlam = false;
  bool revengeReady = false;

  // ?? Disc Priest (WotLK) ??
  int absorbShield = 0;
  double painSuppressionTimer = 0;
  double fortitudeTimer = 0;
  int pomCharges = 0;
  int pomHeal = 0;
  double powerInfusionTimer = 0;

  /// Inner Fire glow (always-on visual while unlocked & alive).
  bool innerFireActive = false;

  /// Always-on kit passive multipliers (refreshed each ability tick).
  double kitOutMul = 1.0;
  double kitInMul = 1.0;
  double kitHealMul = 1.0;
  double kitHasteMul = 1.0;
  double kitRootBonus = 0.0;

  /// Dungeon armor 4pc on-hit proc (from [GearSets.fourPieceProc]).
  double setProcChance = 0;
  String? setProcTag;
  int setProcArgb = 0xFFFFD070;

  // ?? Mage (Fire) ??
  /// Damage amp window (Fire Combustion, Assa Vendetta/Cold Blood, Arcane Power).
  double combustionTimer = 0;
  double iceBlockTimer = 0;

  /// While a Living Bomb you cast is still ticking on any foe.
  double livingBombArmed = 0;

  /// Fire Hot Streak: consecutive Fireball crits → free Pyroblast.
  int hotStreakStack = 0;
  bool hotStreakReady = false;

  /// Arcane Blast charges (0–4); Missiles dump spends them.
  int arcaneCharges = 0;

  /// Holy Paladin Beacon: heals peel onto this ally while [beaconTimer] > 0.
  String? beaconTargetId;
  double beaconTimer = 0;

  // ?? Rogue (Combat) ??
  int comboPoints = 0;
  double sliceAndDiceTimer = 0;
  double bladeFlurryTimer = 0;
  double sprintTimer = 0;
  double vanishTimer = 0;
  double killingSpreeTimer = 0;

  /// Enemy: forced to attack [forcedTargetId] while timer > 0.
  String? forcedTargetId;
  double forcedTargetTimer = 0;

  /// Hero: sticky combat focus (runtime only; not saved).
  String? focusEnemyId;

  /// Hero: soft lock after acquiring [focusEnemyId] (seconds).
  double focusLockTimer = 0;

  /// Enemy: attack cadence slowed while > 0.
  double attackSlowTimer = 0;

  /// Enemy enrage (tank low-HP / boss phase).
  double enrageTimer = 0;

  /// Periodic boss/elite special ability cooldown.
  double specialCd = 0;

  /// Boss wind-up remaining (Mainspring SLAM telegraph).
  double telegraphTimer = 0;

  /// When true, the next zero [telegraphTimer] fires the wound-up slam.
  bool telegraphSlam = false;

  /// Sunder Armor stacks (max 5) while [sunderTimer] > 0.
  int sunderStacks = 0;
  double sunderTimer = 0;

  /// Hard stop: cannot move, swing, or use a special.
  double stunTimer = 0;

  /// Remaining channel pulses (Penance / Mind Flay) after the first hit.
  int channelTicksLeft = 0;
  double channelAcc = 0;
  int channelAmount = 0;
  String channelTargetId = '';

  /// `heal` or `hit`.
  String channelKind = '';

  /// Demoralizing Shout: reduced attack while > 0.
  double demoShoutTimer = 0;

  /// Living Bomb DoT (Fire Mage).
  double livingBombTimer = 0;
  double livingBombDps = 0;
  double livingBombAcc = 0;
  String? livingBombCasterId;

  /// Generic bleed DoT (Rip / Rake / Rend / Affliction / Shadow).
  double bleedTimer = 0;
  double bleedDps = 0;
  double bleedAcc = 0;
  String? bleedCasterId;

  /// Last ability id that applied [bleedTimer] (maintain / stack checks).
  String? bleedAbilityId;

  /// Ally heal-over-time (Riptide / Renew / Rejuvenation).
  double hotHps = 0;
  double hotAcc = 0;

  /// Who applied [hotHps] — meter HPS credits this hero on ticks.
  String? hotCasterId;

  /// Cumulative combat stats this floor (heroes only; for party meter).
  int damageDealt = 0;
  int healingDone = 0;
  int damageTaken = 0;
  int meleeDamageTaken = 0;
  int rangedOrSpellDamageTaken = 0;

  /// Root / stun (Frost Nova, Kidney Shot).
  double rootTimer = 0;

  /// Generic buff timers for data-driven kits (haste / shield / …).
  final Map<String, double> buffTimers = <String, double>{};

  /// Dormancy prevents combat actions, not life-state checks or healing.
  bool get isAlive => hp > 0;

  int get effectiveMaxHp {
    var bonus = bonusMaxHp;
    if (fortitudeTimer > 0) bonus += math.max(6, (maxHp * 0.12).round());
    return maxHp + bonus;
  }

  int get effectiveDefense {
    if (sunderTimer <= 0 || sunderStacks <= 0) return defense;
    return math.max(0, defense - sunderStacks * 2);
  }

  int get effectiveAttack {
    var atk = attack;
    if (demoShoutTimer > 0) atk = (atk * 0.8).round();
    if (enrageTimer > 0) atk = (atk * 1.35).round();
    return math.max(1, atk);
  }

  double get moveSpeedMul {
    var m = 1.0;
    if (sprintTimer > 0) m *= 1.28;
    if (enrageTimer > 0 && team == SpatialTeam.enemy) m *= 1.25;
    if (rootTimer > 0 || stunTimer > 0) m = 0;
    if (iceBlockTimer > 0) m = 0;
    if (vanishTimer > 0) m *= 1.2;
    if ((buffTimers['haste'] ?? 0) > 0) m *= 1.12;
    return m;
  }

  double get attackSpeedMul {
    var m = kitHasteMul;
    if (sliceAndDiceTimer > 0) m *= 1.35;
    // Combat Spree: haste fantasy without turning pack whites into a blender.
    if (killingSpreeTimer > 0) m *= 1.18;
    if (powerInfusionTimer > 0) {
      final caster =
          heroSpecId != null &&
          HeroSpecs.def(heroSpecId!).roleTag == SpecRoleTag.caster;
      m *= caster ? 1.22 : 1.4;
    }
    // Combustion amps spell damage elsewhere — do not also haste whites.
    if (iceBlockTimer > 0) m = 0;
    return m;
  }
}

class SpatialProjectile {
  SpatialProjectile({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.damage,
    required this.team,
    this.life = 1.6,
    this.pierce = false,
    this.hitsRemaining = 1,
    this.isCrit = false,
    this.style = SpellBoltStyle.weapon,
    this.label,
    this.labelArgb,
    this.radius = 0.12,
    this.delay = 0,
    this.onHitHealCaster = false,
    this.casterId,
  });

  double x;
  double y;
  final double vx;
  final double vy;
  final int damage;
  final SpatialTeam team;
  double life;
  final bool pierce;
  int hitsRemaining;
  final bool isCrit;
  final SpellBoltStyle style;
  final String? label;
  final int? labelArgb;
  final double radius;

  /// Seconds before the bolt starts moving (staggered casts like Penance).
  double delay;

  /// Disc: bolt damage lightly tops the party when it lands.
  final bool onHitHealCaster;
  final String? casterId;
}

class GroundLoot {
  GroundLoot({
    required this.x,
    required this.y,
    required this.drop,
    this.age = 0,
    this.chestSocket,
    this.banked = false,
    this.visualLinger = 0,
  });

  double x;
  double y;
  final LootDrop drop;
  double age;

  /// Index into `TileMap.lootChestPoints` when this came from a room chest.
  final int? chestSocket;

  /// The drop is already in the bag. Runtime only: ground loot is not saved.
  bool banked;

  /// Seconds of on-ground picture left after [banked]. Zero means no picture.
  double visualLinger;

  GroundLootKind get kind {
    if (drop.isEquipment) {
      return drop.rarity.index >= LootRarity.epic.index
          ? GroundLootKind.chest
          : GroundLootKind.gear;
    }
    final name = drop.name.toLowerCase();
    if (name.contains('gold') ||
        name.contains('coin') ||
        name.contains('pouch')) {
      return GroundLootKind.gold;
    }
    return GroundLootKind.essence;
  }
}

enum GroundLootKind { gold, essence, gear, chest }

enum SpatialFloaterKind {
  /// Damage / heal / loot numbers.
  combat,

  /// Short speech bark above a hero.
  speech,
}

class SpatialFloater {
  SpatialFloater({
    required this.x,
    required this.y,
    required this.text,
    required this.argb,
    this.life = 0.55,
    this.vx = 0,
    this.vy = -2.1,
    this.priority = 0,
    this.kind = SpatialFloaterKind.combat,
    this.placement = CombatFloaterPlacement.payoff,
    this.sourceInitial = '',
    this.mergeKey,
    this.followActorId,
    this.spawnAt = 0,
    this.initialLife = 0.55,
    this.isCrit = false,
    this.pillStackOffset = 0,
    this.styleScale = 1.0,
    this.gutterAmount,
    this.gutterTargetMaxHp,
    this.laneMergeIdentity,
  });

  double x;
  double y;
  double life;
  double vx;
  double vy;
  String text;
  int argb;

  /// 0 = routine damage, 1 = heal/ability, 2 = crit/loot/wipe-critical.
  final int priority;

  final SpatialFloaterKind kind;
  CombatFloaterPlacement placement;
  String sourceInitial;
  String? mergeKey;
  String? followActorId;
  double spawnAt;
  double initialLife;
  bool isCrit;

  /// Vertical offset (tiles) above the follow anchor for unit pills. Kept when
  /// [_tickFloaters] tracks the anchor so stacked pills stay separated.
  double pillStackOffset;

  /// Label scale (e.g. softer sub-threshold hits in Fewer mode).
  double styleScale;

  /// Raw merged combat value for density rules (pre-initial label).
  int? gutterAmount;

  /// Target max HP at spawn/merge for Fewer cap (matches [spawnFloater] threshold).
  int? gutterTargetMaxHp;

  /// Repeat key for gutter coalescing on one lane (display only).
  String? laneMergeIdentity;
}

class SpatialBurst {
  SpatialBurst({
    required this.x,
    required this.y,
    this.life = 0.35,
    this.argb = 0xFFFFC14A,
    this.radius = 0.55,
    this.vx = 0,
    this.vy = 0,
    this.angle,
    this.slash = false,
    this.kind = SpatialBurstKind.blast,
    this.crisp = false,
    this.x2,
    this.y2,
    this.paintId,
  });

  double x;
  double y;
  double life;

  /// Spark motion for the boss loot fountain. Combat does not read these.
  double vx;
  double vy;
  final int argb;
  final double radius;

  /// Radians; used when [slash] is true or [kind] is cone.
  final double? angle;
  final bool slash;
  final SpatialBurstKind kind;

  /// Tight core on a signature impact. Paint only; combat does not read it.
  final bool crisp;

  /// Optional beam end (Lightning Bolt, Chain Lightning, Holy Shock).
  final double? x2;
  final double? y2;

  /// Paint-only id for summon silhouettes, pillars, domes. Combat ignores it.
  final AbilityId? paintId;
}

enum SpatialBurstKind {
  /// Soft filled disc (default impact).
  blast,

  /// Weapon swing arc.
  slash,

  /// Expanding hollow ring (Blast Wave, Nova, Shockwave).
  ring,

  /// Forward cone wedge (Shockwave).
  cone,

  /// Tiny spark ticks (PoM bounce, Living Bomb fuse).
  spark,

  /// Leaves (Rejuvenation, Healing Wave, Wrath).
  leaf,

  /// Line / zigzag (lightning, holy shock, penance).
  beam,

  /// Falling streaks (Blizzard, Hurricane, Volley, Healing Rain).
  rain,

  /// Ice crystals (Frostbolt shatter, Howling Blast, Frost Nova).
  shards,

  /// Flame petals (Fireball, Immolate, Fire Nova).
  flame,

  /// Holy cross / rays (Holy Shock, Consecration pop, Divine Storm).
  cross,

  /// Poison drips (Envenom, Garrote).
  poison,

  /// Shadow swirl (Shadow Bolt, Death Coil, Mind Blast).
  skull,

  /// Temp companion rise (Shadowfiend, elemental, treant, stampede dust).
  summon,

  /// Vertical holy/fel light column (Holy Fire, Soul Fire).
  pillar,
}

enum SpatialGroundFxKind {
  disc,
  holy,
  frost,
  fire,
  rain,
  shadow,
  nature,
  poison,
  steel,

  /// Dark red pools (Blood Boil) — not steel arcs or a shadow swirl.
  blood,
}

/// Lasting ground disc (Consecration / Bladestorm / Shadowfury).
class SpatialGroundFx {
  SpatialGroundFx({
    required this.x,
    required this.y,
    required this.radius,
    required this.argb,
    required this.life,
    required this.maxLife,
    this.kind = SpatialGroundFxKind.disc,
    this.tickDamage = 0,
    this.ownerId = '',
  });

  double x;
  double y;
  double radius;
  int argb;
  double life;
  double maxLife;
  final SpatialGroundFxKind kind;

  /// Damage each pulse while the disc is up. 0 = picture only.
  int tickDamage;
  double tickAcc = 0;
  String ownerId;
}

class SpatialWorld {
  SpatialWorld({
    required this.map,
    required this.heroes,
    required this.enemies,
    required this.projectiles,
    required this.groundLoot,
    required this.isTreasure,
    this.treasureOpen = false,
    this.happeningSpent = false,
    this.treasureTimer = 0,
    this.awaitingExit = false,
    this.exitWaitTimer = 0,
    this.exitHoldSec = 0,
    this.guideX,
    this.guideY,
    this.guideTimer = 0,
    this.godHandCooldown = 0,
    this.mendTimer = 0,
    this.activeChamber = 0,
    Set<int>? openGateIds,
    Set<int>? clearedChambers,
    Set<int>? packShoutedChambers,
    this.pets = const <SpatialActor>[],
    this.pulseX,
    this.pulseY,
    this.pulseTimer = 0,
    this.bossBannerTimer = 0,
    this.bossBannerName = '',
    this.beatCalloutTimer = 0,
    this.beatCalloutLabel = '',
    Set<int>? beatCalloutShown,
    this.afkAssist = false,
    this.roleCover = false,
    this.dungeonId = 'sandy',
    this.keystoneRunAffixes = const <String>[],
    this.keystoneWeekDungeonId = '',
    this.inWorldBoss = false,
    this.inGauntlet = false,
    this.gauntletAnomaly,
    this.combatFloor = 1,
    this.affixBannerShown = false,
    this.combatElapsed = 0,
    this.combatPace = 1,
    this.petMitigateFlat = 0,
    this.petHealBoost = 0,
    this.pendingAbilityCasts = 0,
    this.pendingFeelCrits = 0,
    this.pendingFeelBigHits = 0,
    this.pendingFeelLevelUps = 0,
    this.pendingFeelKills = 0,
    this.pendingFeelPickups = 0,
    this.pendingFeelStairs = 0,
    List<CombatFeelHit>? pendingFeelHits,
    List<CombatFeelLaunch>? pendingFeelLaunches,
    List<String>? pendingAudioCues,
    this.pendingVacuumLootLine,
    this.godHandRadius = 1.8,
    this.godHandArgb = 0xFFFFE080,
    this.bagFullFloaterCooldown = 0,
    List<SpatialFloater>? floaters,
    List<SpatialBurst>? bursts,
    List<SpatialGroundFx>? groundFx,
    List<SpellSpark>? spellSparks,
  }) : openGateIds = openGateIds ?? <int>{},
       clearedChambers = clearedChambers ?? <int>{},
       packShoutedChambers = packShoutedChambers ?? <int>{},
       beatCalloutShown = beatCalloutShown ?? <int>{},
       floaters = floaters ?? <SpatialFloater>[],
       bursts = bursts ?? <SpatialBurst>[],
       groundFx = groundFx ?? <SpatialGroundFx>[],
       spellSparks = spellSparks ?? <SpellSpark>[],
       pendingFeelHits = pendingFeelHits ?? <CombatFeelHit>[],
       pendingFeelLaunches = pendingFeelLaunches ?? <CombatFeelLaunch>[],
       pendingAudioCues = pendingAudioCues ?? <String>[];

  final TileMap map;
  final List<SpatialActor> heroes;
  final List<SpatialActor> enemies;
  final List<SpatialProjectile> projectiles;
  final List<GroundLoot> groundLoot;
  final List<SpatialActor> pets;
  final List<SpatialFloater> floaters;
  final List<SpatialBurst> bursts;
  final List<SpatialGroundFx> groundFx;

  /// Visual sparks only. Never read by damage, loot, or offline results.
  final List<SpellSpark> spellSparks;
  final bool isTreasure;

  /// When true, enemy outgoing damage is softened (offline AFK sim).
  final bool afkAssist;

  /// Live fights only. Casters shoot an exposed non-tank. Offline stays
  /// on the melee leash so a long away does not change credited loot.
  final bool roleCover;

  /// Zone id for unique boss tells (Sandy SLAM, Tide WAVE, Brass WIND-UP then SLAM).
  final String dungeonId;

  /// Locked KEY affixes for live combat tells (fortified / tyrannical / swarm).
  final List<String> keystoneRunAffixes;

  /// KEY week cave for pack mix / boss tell (empty = PATH dungeon tell).
  final String keystoneWeekDungeonId;

  /// Ashen Crown ticket or practice run.
  final bool inWorldBoss;

  /// Infinity Gauntlet — scales crystal boss tells by [combatFloor].
  final bool inGauntlet;

  /// Non-boss Gauntlet floor modifier (null on PATH / boss floors).
  final GauntletAnomaly? gauntletAnomaly;

  /// Current floor number (Gauntlet climb / wipe advice).
  final int combatFloor;

  /// One-shot affix banner per floor (SWARM / FORTIFIED).
  bool affixBannerShown;

  /// Mirrors [GameState.reducedVfx] for the current step (Full vs Lite/Minimal).
  bool reducedVfx = false;

  /// Fight speed (1× or 2×) for merge windows and [FloaterHold].
  double combatPace = 1;

  /// Per-step combat modifiers from [GameState] (not saved on the world).
  double relicBossDamageMul = 1;
  double relicLowHpDr = 0;
  double earlyWipeMercy = 1;

  /// Mirrors [GameState.spawnPersistentVfx] — discs + aura rings on Full/Lite.
  bool spawnPersistentVfx = true;
  bool treasureOpen;

  /// The chest, trap, or altar in the first room already fired this visit.
  bool happeningSpent;
  /// Seconds the treasure chest shakes before it bursts open.
  static const double treasureShowSec = 2.0;

  double treasureTimer;
  bool awaitingExit;

  /// Seconds spent in [awaitingExit] (anti soft-lock).
  double exitWaitTimer;

  /// While > 0, party stays put instead of walking to stairs (player HOLD).
  double exitHoldSec;
  double? guideX;
  double? guideY;
  double guideTimer;
  double godHandCooldown;

  /// Seconds left on a boss-kill freeze. Presentation only. Combat
  /// stats, gold, and drops do not advance while this is above zero.
  double hitStopSec = 0;

  /// C2: better-than-worn finds this step. The director plays one cue and
  /// clears it. Presentation only.
  int pendingUpgradeFinds = 0;
  /// C1: real seconds of boss-kill slow motion left. Presentation only;
  /// see [BossFinale].
  double slowMoSec = 0;

  /// Battery saver: no gold rain or loot sparks on a boss kill. Set by the
  /// combat loop each step. Presentation only.
  bool calmFx = false;

  /// Mirrors [GameState.vfxQuality] for presentation gates this step.
  VfxQuality vfxQuality = VfxQuality.full;

  /// Armed by [CombatPayoffFeel]; applied in the combat loop with pace/VFX gates.
  double pendingCritHitStopSec = 0;

  /// Fast-kill announcer chain (Triple / Rampage).
  double fastKillChainSec = 0;
  int fastKillCount = 0;

  /// The boss name card already shook the screen for this fight.
  bool bossIntroShaken = false;
  double mendTimer;
  int activeChamber;
  final Set<int> openGateIds;
  final Set<int> clearedChambers;

  /// Chambers that already shouted their pack word. Once per wake.
  final Set<int> packShoutedChambers;
  double? pulseX;
  double? pulseY;
  double pulseTimer;
  double bossBannerTimer;
  String bossBannerName;
  double beatCalloutTimer;
  String beatCalloutLabel;
  final Set<int> beatCalloutShown;

  /// Seconds of active combat this floor (for DPS meter).
  double combatElapsed;

  /// Wall-clock throttle for gutter feed lines (not saved).
  double gutterFeedLastAtLeft = 0;
  double gutterFeedLastAtRight = 0;

  /// Fight stands already given out this step, so the next body
  /// does not take the same tile.
  final List<(double, double)> fightClaims = <(double, double)>[];

  /// Smoothed party facing (toward the fight). Keeps the wedge from twitching.
  double packFaceX = 1;
  double packFaceY = 0;
  bool packFaceReady = false;

  /// Flat incoming damage reduction from mitigate pets.
  int petMitigateFlat;

  /// Extra heal potency from heal-boost pets.
  int petHealBoost;

  /// Ability casts this [SpatialCombat.step] (flushed into [SpatialStepResult]).
  int pendingAbilityCasts;

  /// Crit hits this step (audio/haptics; counted even when VFX is reduced).
  int pendingFeelCrits;

  /// Outgoing hits that cleared [CombatFloaterLayout.bigHitDamageThreshold].
  int pendingFeelBigHits;

  /// Hero level-ups this step (audio/haptics; counted even when VFX is reduced).
  int pendingFeelLevelUps;

  /// Enemies slain this step (audio/haptics; counted even when VFX is reduced).
  int pendingFeelKills;

  /// Ground-loot pickups this step (audio/haptics).
  int pendingFeelPickups;

  /// Stairs just opened this step (GO juice).
  int pendingFeelStairs;

  /// Combat-hit feel events this step (weapon / spell; rate-limited in audio).
  final List<CombatFeelHit> pendingFeelHits;

  /// Arrow releases and spell casts waiting to be heard.
  final List<CombatFeelLaunch> pendingFeelLaunches;

  /// One-shot body cues for this step (`enemy_hit`, `boss_tell`, …).
  /// Offline (`afkAssist`) never queues these.
  final List<String> pendingAudioCues;

  /// Short vacuum pickup line (≤3 item names + gold) for stairs-open toast.
  String? pendingVacuumLootLine;

  /// Cached God Hand radius for guide ring paint (set on cast).
  double godHandRadius;

  /// BAL gold / FOCUS orange / WIDE blue. Set with [godHandRadius].
  int godHandArgb;

  /// Suppress stacked "BAG FULL +Ne" floaters while salvage spam is high.
  double bagFullFloaterCooldown;

  int get cols => map.cols;
  int get rows => map.rows;

  bool get allEnemiesDead => enemies.isEmpty || enemies.every((e) => e.hp <= 0);

  bool get allHeroesDead => heroes.isEmpty || heroes.every((h) => h.hp <= 0);

  SpatialActor? get leader {
    for (final h in heroes) {
      if (h.hp > 0 && actorIsTank(h)) return h;
    }
    for (final h in heroes) {
      if (h.hp > 0) return h;
    }
    return null;
  }

  bool canWalk(double x, double y) =>
      map.isWalkableWorld(x, y, openGateIds: openGateIds);

  bool canWalkTile(int x, int y) =>
      map.isWalkable(x, y, openGateIds: openGateIds);
}

class SpatialStepResult {
  const SpatialStepResult({
    required this.world,
    required this.state,
    this.roomCleared = false,
    this.partyWiped = false,
    this.goldFromKills = 0,
    this.kills = 0,
    this.abilityCasts = 0,
    this.critHits = 0,
    this.bigHits = 0,
    this.heroLevelUps = 0,
    this.lootPickups = 0,
    this.stairsOpened = false,
    this.vacuumLootLine,
    this.feelHits = const <CombatFeelHit>[],
    this.feelLaunches = const <String>[],
    this.audioCues = const <String>[],
  });

  final SpatialWorld world;
  final GameState state;
  final bool roomCleared;
  final bool partyWiped;
  final int goldFromKills;

  /// Enemies slain this result (God Hand / step kill bank).
  final int kills;
  final int abilityCasts;

  /// Crits landed this result — live juice only (offline ignores).
  final int critHits;

  /// Big outgoing hits this result (screen punch; live juice only).
  final int bigHits;

  /// Combat hit feel events (blade / bow / spell_*) for this step.
  final List<CombatFeelHit> feelHits;

  /// Arrow releases and spell casts drained this step.
  final List<String> feelLaunches;

  /// Body cues drained from [SpatialWorld.pendingAudioCues] this step.
  final List<String> audioCues;

  /// Party members who gained a level this result.
  final int heroLevelUps;

  /// Ground loot collected this result (audio/haptics).
  final int lootPickups;

  /// Floor is cleared and the stairs just opened this result.
  final bool stairsOpened;

  /// Vacuum pickup list when stairs opened (≤3 names + gold).
  final String? vacuumLootLine;
}

abstract final class SpatialCombat {
  /// Path steps from the party entry to the nearest member of the first
  /// awake pack, at most. Further packs are slid toward the entry.
  static const int firstPackMaxSteps = 4;

  /// Slides the first awake pack (non-boss, [firstCombat] chamber) along the
  /// walk path toward [entry] until its nearest member is within
  /// [firstPackMaxSteps] path steps. Pack shape is kept where the floor
  /// allows; cells stay spawnable, reachable and off the party spawn.
  static void pullFirstPackCloser({
    required TileMap map,
    required List<SpatialActor> enemies,
    required (int, int) entry,
    required int firstCombat,
    Set<int> openGateIds = const <int>{},
  }) {
    final pack = [
      for (final e in enemies)
        if (e.chamberIndex == firstCombat &&
            e.role != EnemyRole.boss &&
            !e.dormant)
          e,
    ];
    if (pack.isEmpty) return;
    final cols = map.cols;
    final rows = map.rows;
    final dist = List<int>.filled(cols * rows, -1);
    final parent = List<int>.filled(cols * rows, -1);
    final queue = <int>[];
    if (!map.inBounds(entry.$1, entry.$2)) return;
    final start = entry.$2 * cols + entry.$1;
    dist[start] = 0;
    queue.add(start);
    for (var qi = 0; qi < queue.length; qi++) {
      final cur = queue[qi];
      final cx = cur % cols;
      final cy = cur ~/ cols;
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final nx = cx + dx;
        final ny = cy + dy;
        if (!map.inBounds(nx, ny) ||
            !map.isWalkable(nx, ny, openGateIds: openGateIds)) {
          continue;
        }
        final ni = ny * cols + nx;
        if (dist[ni] >= 0) continue;
        dist[ni] = dist[cur] + 1;
        parent[ni] = cur;
        queue.add(ni);
      }
    }
    int stepsTo(SpatialActor e) {
      final x = e.x.floor();
      final y = e.y.floor();
      if (!map.inBounds(x, y)) return -1;
      return dist[y * cols + x];
    }

    SpatialActor? lead;
    var leadSteps = 1 << 30;
    for (final e in pack) {
      final d = stepsTo(e);
      if (d < 0) return; // Behind a closed gate or off the walk: leave it.
      if (d < leadSteps) {
        leadSteps = d;
        lead = e;
      }
    }
    if (lead == null || leadSteps <= firstPackMaxSteps) return;
    var cell = lead.y.floor() * cols + lead.x.floor();
    while (dist[cell] > firstPackMaxSteps && parent[cell] >= 0) {
      cell = parent[cell];
    }
    final shiftX = cell % cols - lead.x.floor();
    final shiftY = cell ~/ cols - lead.y.floor();
    final spawnCells = map.spawnPoints;
    final used = <int>{
      for (final e in enemies)
        if (!pack.contains(e)) e.y.floor() * cols + e.x.floor(),
    };
    bool ok(int x, int y) {
      if (!map.isSpawnable(x, y)) return false;
      final i = y * cols + x;
      if (dist[i] < 0 || used.contains(i)) return false;
      for (final p in spawnCells) {
        if ((p.$1 - x).abs() <= 2 && (p.$2 - y).abs() <= 2) return false;
      }
      return true;
    }

    for (final e in pack) {
      final wantX = e.x.floor() + shiftX;
      final wantY = e.y.floor() + shiftY;
      (int, int)? pick;
      for (var r = 0; r <= 6 && pick == null; r++) {
        for (var dy = -r; dy <= r && pick == null; dy++) {
          for (var dx = -r; dx <= r; dx++) {
            if (dx.abs() != r && dy.abs() != r) continue;
            if (ok(wantX + dx, wantY + dy)) {
              pick = (wantX + dx, wantY + dy);
              break;
            }
          }
        }
      }
      if (pick == null) continue; // No room: this member keeps its cell.
      used.add(pick.$2 * cols + pick.$1);
      e.x = pick.$1 + 0.5;
      e.y = pick.$2 + 0.5;
    }
  }

  static int get cols => 30;
  static int get rows => 22;

  /// Accessibility: swaps combat floaters to an Okabe-Ito colorblind-safe
  /// palette (avoids relying on red/green hue alone to distinguish types).
  static bool colorblindMode = false;
  static bool hideHealFloaters = false;
  static bool compactNumbers = false;
  static CombatNumbersDensity combatNumbersDensity = CombatNumbersDensity.all;
  static bool alwaysShowEnemyHp = true;

  /// SETTINGS “Hide heal numbers” drops numeric heals only — not tell words.
  static bool suppressHealFloater({required String text, required int argb}) {
    if (!hideHealFloaters) return false;
    if (argb != floaterHeal) return false;
    final body = text.startsWith('+') ? text.substring(1) : text;
    return int.tryParse(body) != null;
  }

  static String compactCount(int n) => _compactFloaterText('$n');

  static String _compactFloaterText(String text) {
    final plus = text.startsWith('+');
    final body = plus ? text.substring(1) : text;
    final n = int.tryParse(body);
    if (n == null) return text;
    final abs = n.abs();
    final core = abs >= 1000000
        ? '${(n / 1000000).toStringAsFixed(1)}M'
        : abs >= 10000
        ? '${(n / 1000).toStringAsFixed(1)}K'
        : '$n';
    return plus ? '+$core' : core;
  }

  /// Reused per step — avoid fresh spreads/lists on the hot path.
  static final List<SpatialActor> _scratchAllies = <SpatialActor>[];
  static final List<SpatialActor> _scratchLivingHeroes = <SpatialActor>[];
  static final List<SpatialProjectile> _scratchProjectiles =
      <SpatialProjectile>[];

  static int get floaterDamage => colorblindMode ? 0xFFD55E00 : 0xFFFF6A4A;

  /// Damage the party takes — distinct from teal heals in the left lane.
  static int get floaterPartyDamage => colorblindMode ? 0xFFD55E00 : 0xFFFF3B30;
  static int get _floaterCrit => colorblindMode ? 0xFFF0E442 : 0xFFFFC14A;
  static int get _floaterGold => colorblindMode ? 0xFFE69F00 : 0xFFFFE08A;
  static int get _floaterEssence => colorblindMode ? 0xFF56B4E9 : 0xFF7EC8FF;
  static int get _floaterGear => colorblindMode ? 0xFF0072B2 : 0xFFB8E986;

  /// Green gear spark at the moment a drop's picture ends.
  static int get gearPickupSparkArgb => _floaterGear;
  static int get floaterHeal => colorblindMode ? 0xFFCC79A7 : 0xFF4CD964;

  /// OVERKILL / TRIPLE / RAMPAGE shout ink.
  static int get payoffShoutArgb => _floaterCrit;

  /// Enemy ability tells (MEND / TOTEM) — not a heal amount.
  static int get floaterTell => colorblindMode ? 0xFF0072B2 : 0xFF5BB8C8;
  static int get _floaterXp => colorblindMode ? 0xFF009E73 : 0xFF9AD0FF;
  static int get _floaterPet => colorblindMode ? 0xFF56B4E9 : 0xFF7CE8FF;

  static bool _packShoutLive(SpatialWorld world) {
    for (final f in world.floaters) {
      if (f.priority >= 3 && f.life > 0.35) return true;
    }
    return false;
  }

  static const int _maxFloaters =
      CombatFloaterLayout.maxGutterLaneFloaters * 2 + 4;
  static const int _maxBursts = 28;
  static const int _maxProjectiles = 36;
  static const int _maxGroundFx = 6;

  static CombatFloaterTarget _floaterTarget(SpatialActor? actor) {
    if (actor == null) return CombatFloaterTarget.unknown;
    return actor.team == SpatialTeam.hero
        ? CombatFloaterTarget.party
        : CombatFloaterTarget.enemy;
  }

  static String? _nearestActorId(SpatialWorld world, double x, double y) {
    SpatialActor? best;
    var bestD = 0.85;
    for (final a in [...world.heroes, ...world.enemies, ...world.pets]) {
      if (!a.isAlive) continue;
      final d = math.sqrt(math.pow(a.x - x, 2) + math.pow(a.y - y, 2));
      if (d < bestD) {
        bestD = d;
        best = a;
      }
    }
    return best?.id;
  }

  static SpatialActor? _actorByIdOrNearest(
    SpatialWorld world,
    String? id,
    double x,
    double y,
  ) {
    if (id != null) return _actorById(world, id);
    final nearId = _nearestActorId(world, x, y);
    if (nearId == null) return null;
    return _actorById(world, nearId);
  }

  /// Re-layout floaters that were inserted without [spawnFloater] (e.g. goldens).
  static void reconcileWorldFloaters(SpatialWorld world) {
    for (final f in world.floaters) {
      if (f.placement.isGutter &&
          (f.x == CombatFloaterLayout.laneLeftX ||
              f.x == CombatFloaterLayout.laneRightX)) {
        continue;
      }
      final speech = f.kind == SpatialFloaterKind.speech;
      final anchorX = f.x;
      final anchorY = f.y;
      f.followActorId ??= _nearestActorId(world, anchorX, anchorY);
      final targetActor = _actorByIdOrNearest(
        world,
        f.followActorId,
        anchorX,
        anchorY,
      );
      final target = _floaterTarget(targetActor);
      final placement = CombatFloaterLayout.classify(
        text: f.text,
        argb: f.argb,
        priority: f.priority,
        healArgb: floaterHeal,
        speech: speech,
        target: target,
      );
      var isCrit = f.isCrit;
      if ((placement.isGutter ||
              placement == CombatFloaterPlacement.unitPill) &&
          CombatFloaterLayout.isHostileNumber(f.text) &&
          (f.priority >= 2 || CombatFloaterLayout.isCritText(f.text))) {
        isCrit = true;
      }
      final partyIncoming =
          target == CombatFloaterTarget.party &&
          CombatFloaterLayout.isHostileNumber(f.text) &&
          !CombatFloaterLayout.isBeneficialNumber(f.text, f.argb, floaterHeal);
      if (partyIncoming && !isCrit && f.argb == floaterDamage) {
        f.argb = floaterPartyDamage;
      }
      if (f.sourceInitial.isEmpty) {
        final credit = _actorByIdOrNearest(
          world,
          f.followActorId,
          anchorX,
          anchorY,
        );
        if (credit != null &&
            placement.isLeftGutter &&
            CombatFloaterLayout.isBeneficialNumber(
              f.text,
              f.argb,
              floaterHeal,
            )) {
          f.sourceInitial = CombatFloaterLayout.heroInitial(credit.name);
        }
      }
      f.placement = placement;
      f.isCrit = isCrit;
      if (placement.isGutter) {
        f.x = placement.isLeftGutter
            ? CombatFloaterLayout.laneLeftX
            : CombatFloaterLayout.laneRightX;
        f.y = 0;
        f.vx = 0;
        f.vy = 0;
        f.text = CombatFloaterLayout.formatLaneLabel(
          placement: placement,
          text: f.text,
          sourceInitial: f.sourceInitial,
          isCrit: isCrit,
          partyIncoming: partyIncoming,
        );
        if (f.life < CombatFloaterLayout.gutterLaneLifeSec) {
          f.life = CombatFloaterLayout.gutterLaneLifeSec;
          f.initialLife = f.life;
        }
      } else if (placement == CombatFloaterPlacement.unitPill) {
        f.y = anchorY - 0.45;
        f.vx = 0;
        f.vy = 0;
        f.text = CombatFloaterLayout.formatLaneLabel(
          placement: placement,
          text: f.text,
          sourceInitial: f.sourceInitial,
          isCrit: isCrit,
          partyIncoming: partyIncoming,
        );
        f.life = math.max(f.life, 0.8);
        f.initialLife = f.life;
      } else if (placement == CombatFloaterPlacement.payoff) {
        f.y = anchorY - 0.35;
        f.vy = -1.4;
      } else if (placement == CombatFloaterPlacement.payoffBanner) {
        f.y = anchorY - 1.2;
        f.vy = -0.55;
      }
    }
  }

  static void spawnFloater(
    SpatialWorld world, {
    required double x,
    required double y,
    required String text,
    required int argb,
    double life = 0.55,
    int priority = 0,
    SpatialFloaterKind kind = SpatialFloaterKind.combat,
    String sourceInitial = '',
    String? mergeKey,
    String? followActorId,
    SpatialActor? onActor,
    SpatialActor? creditActor,
    VfxQuality? vfxQuality,
  }) {
    if (suppressHealFloater(text: text, argb: argb)) return;
    if (filmCaptureActive) {
      final critMode = FilmRuntime.critMode;
      if (critMode == 0 && CombatFloaterLayout.isCritText(text)) return;
      if (critMode == 1 && CombatFloaterLayout.isCritText(text)) {
        priority = math.max(priority, 3);
        life = math.max(life, 1.05);
      }
    }
    if (compactNumbers) {
      text = _compactFloaterText(text);
    }
    // Skip empty / whitespace-only.
    if (text.isEmpty) return;

    var anchorX = onActor?.x ?? x;
    var anchorY = onActor?.y ?? y;
    followActorId ??= onActor?.id;
    followActorId ??= _nearestActorId(world, anchorX, anchorY);
    if (creditActor != null) {
      sourceInitial = CombatFloaterLayout.heroInitial(creditActor.name);
    }
    // Pack shouts own the stage — routine cast tags step back in paint order.
    final packDemotedCast = priority == 1 && _packShoutLive(world);
    if (packDemotedCast) {
      priority = 0;
    }
    // Fewer hides routine casts unless priority ≥ 2; demoted tags still spawn.
    final densityPriority = packDemotedCast ? 2 : priority;
    // One speech bark at a time — stacked Gotcha/Clean hit wallpaper the map.
    if (kind == SpatialFloaterKind.speech) {
      for (final f in world.floaters) {
        if (f.kind == SpatialFloaterKind.speech) return;
      }
    }

    final speech = kind == SpatialFloaterKind.speech;
    final targetActor =
        onActor ??
        (followActorId != null ? _actorById(world, followActorId) : null);
    final target = _floaterTarget(targetActor);
    final placement = CombatFloaterLayout.classify(
      text: text,
      argb: argb,
      priority: priority,
      healArgb: floaterHeal,
      speech: speech,
      target: target,
    );
    if (placement.isGutter) {
      final pace = _combatPace(world);
      life = math.max(life, CombatFloaterLayout.gutterLaneLifeSec * pace);
    }
    final hostileNumber = CombatFloaterLayout.isHostileNumber(text);
    final healNumber = CombatFloaterLayout.isBeneficialNumber(
      text,
      argb,
      floaterHeal,
    );
    final partyIncoming =
        target == CombatFloaterTarget.party && hostileNumber && !healNumber;
    if (partyIncoming &&
        priority < 2 &&
        !CombatFloaterLayout.isCritText(text) &&
        (argb == floaterDamage || argb == floaterPartyDamage)) {
      argb = floaterPartyDamage;
      if (priority < 1) priority = 1;
    }
    if (creditActor != null && hostileNumber && !partyIncoming) {
      argb = CombatFloaterLayout.heroTintArgb(creditActor.name);
    }
    final isCrit =
        hostileNumber &&
        (priority >= 2 || CombatFloaterLayout.isCritText(text));
    final mitigationPill =
        CombatFloaterLayout.isMitigationWord(text) ||
        CombatFloaterLayout.isAbsorbWord(text);
    final quality =
        vfxQuality ?? (world.reducedVfx ? VfxQuality.lite : VfxQuality.full);
    if (!CombatFloaterLayout.visibleAtQuality(
      quality: quality,
      placement: placement,
      priority: priority,
      mitigationPill: mitigationPill,
    )) {
      if (!mitigationPill) return;
    }
    final targetMaxHp = targetActor?.effectiveMaxHp;
    final rawText = text;
    final incomingAmount = CombatFloaterLayout.parseSpawnAmount(
      rawText,
      argb: argb,
      healArgb: floaterHeal,
    );

    if (mergeKey == null && onActor != null) {
      final creditId = creditActor?.id ?? '';
      if (healNumber) {
        mergeKey = 'heal:$creditId:${onActor.id}';
      } else if (hostileNumber) {
        mergeKey = partyIncoming
            ? 'hurt:$creditId:${onActor.id}'
            : 'hit:$creditId:${onActor.id}';
      } else if (mitigationPill) {
        mergeKey = 'mit:${text.trim().toUpperCase()}:${onActor.id}';
      }
    }

    final densityGoverned =
        placement.isGutter || placement == CombatFloaterPlacement.unitPill;
    if (densityGoverned &&
        kind == SpatialFloaterKind.combat &&
        combatNumbersDensity == CombatNumbersDensity.off &&
        !mitigationPill &&
        (hostileNumber || healNumber)) {
      return;
    }

    var laneIdentity = CombatFloaterLayout.laneMergeIdentity(
      rawText: rawText,
      argb: argb,
      priority: priority,
      healArgb: floaterHeal,
      hostileNumber: hostileNumber,
      healNumber: healNumber,
      mitigation: mitigationPill,
    );
    if (mitigationPill && placement.isGutter) {
      laneIdentity = text.trim().toUpperCase();
    }

    final formattedIncoming =
        placement.isGutter || placement == CombatFloaterPlacement.unitPill
        ? CombatFloaterLayout.formatLaneLabel(
            placement: placement,
            text: rawText,
            sourceInitial: sourceInitial,
            isCrit: isCrit,
            partyIncoming: partyIncoming,
          )
        : rawText;

    // Ability words coalesce only when they are anchored to a body (SLAM x2
    // on the brute). An unanchored shout — the KEY week banner and the boss
    // telegraph — keeps its own word, so two WAVEs in one step stay "WAVE".
    if (placement.isGutter && laneIdentity == null && onActor != null) {
      final disp =
          CombatFloaterLayout.gutterDisplayIdentity(formattedIncoming);
      if (disp != null && !CombatFloaterLayout.isLootPayout(rawText, priority)) {
        laneIdentity = disp;
      }
    }

    if (placement.isGutter &&
        densityGoverned &&
        kind == SpatialFloaterKind.combat) {
      final window = CombatFloaterLayout.mergeWindowForPace(_combatPace(world));
      SpatialFloater? newest;
      for (final f in world.floaters) {
        if (f.placement != placement) continue;
        final age = world.combatElapsed - f.spawnAt;
        if (age > window) continue;
        final keyMatch = mergeKey != null && f.mergeKey == mergeKey;
        final idMatch =
            laneIdentity != null && f.laneMergeIdentity == laneIdentity;
        if (!keyMatch && !idMatch) continue;
        if (newest == null || f.spawnAt > newest.spawnAt) newest = f;
      }
      if (newest != null &&
          (hostileNumber || healNumber) &&
          mergeKey == null &&
          laneIdentity == null) {
        newest = null;
      }
      if (newest != null) {
        final id = laneIdentity ?? newest.laneMergeIdentity ?? '';
        final merged = CombatFloaterLayout.mergeGutterDisplay(
          existing: newest.text,
          incoming: formattedIncoming,
          identity: id,
          hostileNumber: hostileNumber,
          healNumber: healNumber,
          signedHostile: partyIncoming,
        );
        if (merged != null) {
          newest.text = merged;
          newest.laneMergeIdentity = laneIdentity ?? newest.laneMergeIdentity;
          newest.life = life;
          newest.initialLife = life;
          newest.spawnAt = world.combatElapsed;
          if (isCrit) {
            newest.isCrit = true;
            newest.argb = _floaterCrit;
          }
          if (incomingAmount != null) {
            newest.gutterAmount = (newest.gutterAmount ?? 0) + incomingAmount;
          }
          if (targetMaxHp != null) {
            newest.gutterTargetMaxHp = targetMaxHp;
          }
          final mergeVisible = CombatFloaterLayout.visibleAtNumbersDensity(
            density: combatNumbersDensity,
            text: rawText,
            argb: newest.argb,
            priority: densityPriority,
            healArgb: floaterHeal,
            mitigationPill: mitigationPill,
            isCrit: newest.isCrit,
            targetMaxHp: targetMaxHp,
            combatAmount: newest.gutterAmount,
          );
          if (!mergeVisible) {
            return;
          }
          newest.styleScale = CombatFloaterLayout.fewerStyleScale(
            density: combatNumbersDensity,
            priority: newest.priority,
            isCrit: newest.isCrit,
            targetMaxHp: targetMaxHp,
            combatAmount: newest.gutterAmount,
          );
          return;
        }
      }
    }

    if (placement.isGutter) {
      final pace = _combatPace(world);
      final gap = CombatFloaterLayout.gutterSpawnMinGapSec / pace;
      final lastAt = placement.isLeftGutter
          ? world.gutterFeedLastAtLeft
          : world.gutterFeedLastAtRight;
      final elapsed = world.combatElapsed - lastAt;
      final routine =
          priority < 2 &&
          !mitigationPill &&
          !CombatFloaterLayout.isPayoffBannerWord(text);
      if (routine && lastAt > 0 && elapsed > 0 && elapsed < gap) {
        return;
      }
      if (placement.isLeftGutter) {
        world.gutterFeedLastAtLeft = world.combatElapsed;
      } else {
        world.gutterFeedLastAtRight = world.combatElapsed;
      }
    }

    var laneCap = 0;
    final maxLane = CombatFloaterLayout.maxGutterLaneFloaters;
    SpatialFloater? oldestLane;
    if (placement.isGutter) {
      for (final f in world.floaters) {
        if (f.placement != placement) continue;
        laneCap++;
        if (oldestLane == null ||
            f.spawnAt < oldestLane.spawnAt ||
            (f.spawnAt == oldestLane.spawnAt && f.life < oldestLane.life)) {
          oldestLane = f;
        }
      }
      if (laneCap >= maxLane && oldestLane != null) {
        world.floaters.remove(oldestLane);
      }
    }

    var wx = anchorX;
    var wy = anchorY;
    var vx = 0.0;
    var vy = 0.0;
    var pillLife = life;

    int? gutterAmount = incomingAmount;
    if (densityGoverned && kind == SpatialFloaterKind.combat) {
      final show = CombatFloaterLayout.visibleAtNumbersDensity(
        density: combatNumbersDensity,
        text: rawText,
        argb: argb,
        priority: densityPriority,
        healArgb: floaterHeal,
        mitigationPill: mitigationPill,
        isCrit: isCrit,
        targetMaxHp: targetMaxHp,
        combatAmount: gutterAmount,
      );
      if (!show) {
        final mergeSeed =
            combatNumbersDensity == CombatNumbersDensity.fewer &&
            incomingAmount != null &&
            (hostileNumber || healNumber);
        if (!mergeSeed) {
          return;
        }
      }
    }

    if (placement.isGutter) {
      wx = placement.isLeftGutter
          ? CombatFloaterLayout.laneLeftX
          : CombatFloaterLayout.laneRightX;
      wy = 0;
    }
    if (placement.isGutter || placement == CombatFloaterPlacement.unitPill) {
      text = formattedIncoming;
    }
    if (placement == CombatFloaterPlacement.unitPill) {
      wx = anchorX;
      wy = anchorY - 0.45;
      pillLife = math.max(life, 0.8);
    } else if (placement == CombatFloaterPlacement.payoff) {
      wx = anchorX;
      wy = anchorY - 0.35;
      vy = -1.4;
    } else if (placement == CombatFloaterPlacement.payoffBanner) {
      wy = y - 1.2;
      vy = -0.55;
    } else if (placement == CombatFloaterPlacement.speech) {
      vy = -0.55;
    }

    final styleScale = densityGoverned
        ? CombatFloaterLayout.fewerStyleScale(
            density: combatNumbersDensity,
            priority: priority,
            isCrit: isCrit,
            targetMaxHp: targetMaxHp,
            combatAmount: gutterAmount,
          )
        : 1.0;

    world.floaters.add(
      SpatialFloater(
        x: wx,
        y: wy,
        text: text,
        argb: argb,
        life: placement == CombatFloaterPlacement.unitPill ? pillLife : life,
        vx: vx,
        vy: vy,
        priority: priority,
        kind: kind,
        placement: placement,
        sourceInitial: sourceInitial,
        mergeKey: mergeKey,
        followActorId: followActorId,
        spawnAt: world.combatElapsed,
        initialLife: placement == CombatFloaterPlacement.unitPill
            ? pillLife
            : life,
        isCrit: isCrit,
        styleScale: styleScale,
        gutterAmount: gutterAmount,
        gutterTargetMaxHp: densityGoverned && kind == SpatialFloaterKind.combat
            ? targetMaxHp
            : null,
        laneMergeIdentity: placement.isGutter ? laneIdentity : null,
      ),
    );
    assert(() {
      if (placement.isGutter) {
        assert(
          wx == CombatFloaterLayout.laneLeftX ||
              wx == CombatFloaterLayout.laneRightX,
        );
      }
      return true;
    }());

    _trimFloaters(world);
    if (placement == CombatFloaterPlacement.unitPill) {
      _stackUnitPills(world);
    }
  }

  static double _combatPace(SpatialWorld world) =>
      world.combatPace <= 0 ? 1 : world.combatPace;

  /// Melee / bolt hit numbers — crits always, routine hits throttled.
  static void _spawnHitFloater(
    SpatialWorld world, {
    required double x,
    required double y,
    required int dealt,
    required bool isCrit,
    int? abilityArgb,
    math.Random? rng,
    String? attackerId,
    String? attackerName,
    String? targetId,
  }) {
    if (dealt <= 0) return;
    // One unused roll keeps boss tells and crits on the same stream as when
    // routine hits were sometimes hidden. The number still always shows.
    rng?.nextDouble();
    final ability = abilityArgb != null;
    final initial = attackerName != null
        ? CombatFloaterLayout.heroInitial(attackerName)
        : '';
    final mergeKey = (attackerId != null && targetId != null)
        ? 'hit:$attackerId:$targetId'
        : null;
    spawnFloater(
      world,
      x: x,
      y: y,
      text: isCrit ? 'CRIT $dealt' : '$dealt',
      argb: isCrit ? _floaterCrit : (abilityArgb ?? floaterDamage),
      life: isCrit ? 0.55 : (ability ? 0.45 : 0.32),
      priority: isCrit ? 2 : (ability ? 1 : 0),
      sourceInitial: initial,
      mergeKey: mergeKey,
      followActorId: targetId,
      onActor: targetId != null ? _actorById(world, targetId) : null,
      creditActor: attackerId != null ? _heroById(world, attackerId) : null,
    );
  }

  /// Prefer a word-boundary cut so loot names stay readable.
  static String _shortFloaterLabel(String text, {int max = 20}) {
    final t = text.trim();
    if (t.length <= max) return t;
    final cut = t.substring(0, max - 1);
    final sp = cut.lastIndexOf(' ');
    if (sp >= 6) return '${cut.substring(0, sp)}…';
    return '$cut…';
  }

  /// Separate actor pills by the drawn bubble, including width.
  ///
  /// DODGE / BLOCK / PARRY are unit pills, so they clear number pills too.
  /// The newer pill steps upward. A 2 px gap keeps the bubbles from touching.
  static void _stackUnitPills(SpatialWorld world) {
    final pills = [
      for (final f in world.floaters)
        if (f.placement == CombatFloaterPlacement.unitPill) f,
    ];
    if (pills.length < 2) {
      _syncUnitPillStackOffsets(world);
      return;
    }
    final gap = 2 / CombatFloaterLayout.unitPillStackTilePx;
    for (var n = 0; n < 8; n++) {
      var moved = false;
      for (var i = 0; i < pills.length; i++) {
        for (var j = i + 1; j < pills.length; j++) {
          final a = pills[i];
          final b = pills[j];
          final newer = !a.spawnAt.isNaN && a.spawnAt >= b.spawnAt ? a : b;
          final older = identical(newer, a) ? b : a;
          final rn = _unitPillClearance(newer);
          final ro = _unitPillClearance(older);
          if (!rn.overlaps(ro.inflate(gap / 2))) continue;
          final need = (rn.height + ro.height) / 2 + gap;
          final delta = rn.center.dy - (ro.center.dy - need);
          if (delta <= 0.0001) continue;
          newer.y -= delta;
          moved = true;
        }
      }
      if (!moved) break;
    }
    _syncUnitPillStackOffsets(world);
  }

  static Rect _unitPillClearance(SpatialFloater floater) {
    return CombatFloaterLayout.unitPillClearanceRect(
      x: floater.x,
      y: floater.y,
      text: floater.text,
      isCrit: floater.isCrit,
      styleScale: floater.styleScale,
    );
  }

  static void _syncUnitPillStackOffsets(SpatialWorld world) {
    for (final f in world.floaters) {
      if (f.placement != CombatFloaterPlacement.unitPill) continue;
      final id = f.followActorId;
      if (id == null) continue;
      final anchor = _actorById(world, id);
      if (anchor == null) continue;
      f.pillStackOffset = f.y - (anchor.y + 0.35);
    }
  }

  static void _trimFloaters(SpatialWorld world) {
    while (world.floaters.length > _maxFloaters) {
      var dropAt = 0;
      var best = world.floaters[0];
      for (var i = 1; i < world.floaters.length; i++) {
        final f = world.floaters[i];
        if (f.priority < best.priority ||
            (f.priority == best.priority && f.life < best.life)) {
          best = f;
          dropAt = i;
        }
      }
      final last = world.floaters.length - 1;
      if (dropAt != last) {
        world.floaters[dropAt] = world.floaters[last];
      }
      world.floaters.removeLast();
    }
  }

  static void addProjectile(SpatialWorld world, SpatialProjectile p) {
    world.projectiles.add(p);
    CombatAudioFeel.noteProjectile(world, p);
    if (world.projectiles.length > _maxProjectiles) {
      world.projectiles.removeRange(
        0,
        world.projectiles.length - _maxProjectiles,
      );
    }
  }

  static void _addProjectiles(
    SpatialWorld world,
    Iterable<SpatialProjectile> list,
  ) {
    for (final p in list) {
      addProjectile(world, p);
    }
  }

  static void spawnBurst(
    SpatialWorld world, {
    required double x,
    required double y,
    int argb = 0xFFFFC14A,
    double radius = 0.55,
    double? angle,
    bool slash = false,
    double life = 0.48,
    double vx = 0,
    double vy = 0,
    SpatialBurstKind kind = SpatialBurstKind.blast,
    bool crisp = false,
    double? x2,
    double? y2,
    AbilityId? paintId,
  }) {
    if (world.bursts.length >= _maxBursts) {
      world.bursts.removeAt(0);
    }
    world.bursts.add(
      SpatialBurst(
        x: x,
        y: y,
        argb: argb,
        radius: radius,
        angle: angle,
        slash: slash || kind == SpatialBurstKind.slash,
        life: life,
        vx: vx,
        vy: vy,
        kind: slash ? SpatialBurstKind.slash : kind,
        crisp: crisp,
        x2: x2,
        y2: y2,
        paintId: paintId,
      ),
    );
  }

  /// Sparks that arc up and fall. Not loot. Drops stay on [GroundLoot].
  static void spawnBossLootFountain(SpatialWorld world, double x, double y) {
    const count = 8;
    for (var i = 0; i < count; i++) {
      final ang = -math.pi * 0.5 + (i - (count - 1) / 2) * 0.22;
      spawnBurst(
        world,
        x: x,
        y: y - 0.2,
        argb: i.isEven ? 0xFFFFE08A : 0xFFFFF6C8,
        radius: 0.16,
        life: 0.62,
        vx: math.cos(ang) * 2.6,
        vy: math.sin(ang) * 3.6,
        kind: SpatialBurstKind.spark,
      );
    }
  }

  /// C2: a hero just leveled. A ring at the feet and sparks that rise.
  static void spawnLevelUpLift(SpatialWorld world, double x, double y) {
    spawnRing(world, x: x, y: y, argb: _floaterXp, radius: 0.7, life: 0.55);
    for (var i = 0; i < 4; i++) {
      spawnBurst(
        world,
        x: x + (i - 1.5) * 0.18,
        y: y - 0.1,
        argb: i.isEven ? _floaterXp : 0xFFFFFFFF,
        radius: 0.12,
        life: 0.7,
        vx: (i - 1.5) * 0.15,
        // Gravity is +7.5; this keeps them rising for most of their life.
        vy: -4.2,
        kind: SpatialBurstKind.spark,
      );
    }
  }

  /// C1: gold coins fall over a dead boss. Sparks, not loot.
  static void spawnBossGoldRain(SpatialWorld world, double x, double y) {
    if (world.calmFx) return;
    const count = BossFinale.coinCount;
    for (var i = 0; i < count; i++) {
      // Spread across about three tiles, staggered in height so they land
      // one after another. Fixed offsets keep the sim deterministic.
      final t = count == 1 ? 0.5 : i / (count - 1);
      final dx = (t - 0.5) * 3.2 + ((i * 37) % 7 - 3) * 0.05;
      spawnBurst(
        world,
        x: x + dx,
        y: y - 2.1 - (i % 3) * 0.35,
        argb: i % 3 == 0 ? 0xFFFFF0A8 : 0xFFFFC94A,
        radius: 0.15,
        life: 1.05 + (i % 4) * 0.08,
        vx: ((i * 13) % 5 - 2) * 0.12,
        vy: 0.6,
        kind: SpatialBurstKind.spark,
      );
    }
  }

  static void spawnRing(
    SpatialWorld world, {
    required double x,
    required double y,
    required int argb,
    double radius = 1.2,
    double life = 0.4,
  }) {
    spawnBurst(
      world,
      x: x,
      y: y,
      argb: argb,
      radius: radius,
      life: life,
      kind: SpatialBurstKind.ring,
    );
  }

  static void spawnGroundFx(
    SpatialWorld world, {
    required double x,
    required double y,
    required int argb,
    double radius = 2.7,
    double life = 4.5,
    SpatialGroundFxKind kind = SpatialGroundFxKind.disc,
    int tickDamage = 0,
    String ownerId = '',
  }) {
    if (world.groundFx.length >= _maxGroundFx) {
      world.groundFx.removeAt(0);
    }
    world.groundFx.add(
      SpatialGroundFx(
        x: x,
        y: y,
        radius: radius,
        argb: argb,
        life: life,
        maxLife: life,
        kind: kind,
        tickDamage: tickDamage,
        ownerId: ownerId,
      ),
    );
  }

  /// Mid-fight flask heal feedback on heroes who actually gained HP.
  static void spawnFlaskHealFx(
    SpatialWorld world, {
    required bool reducedVfx,
    Set<String>? healedHeroIds,
  }) {
    // Minimal stays still. Lite keeps the flask word and one green ring.
    if (reducedVfx && !world.spawnPersistentVfx) return;
    for (final h in world.heroes) {
      if (!h.isAlive) continue;
      if (healedHeroIds != null) {
        if (!healedHeroIds.contains(h.id)) continue;
      } else if (h.hp >= h.effectiveMaxHp) {
        continue;
      }
      spawnRing(
        world,
        x: h.x,
        y: h.y,
        argb: 0xFF60E080,
        radius: 0.95,
        life: 0.45,
      );
      spawnSpark(world, x: h.x, y: h.y - 0.15, argb: 0xFFA0FFB0, radius: 0.4);
      spawnFloater(
        world,
        x: h.x,
        y: h.y - 0.45,
        text: 'FLASK',
        argb: 0xFF70F090,
        life: 1.2,
        priority: 2,
        onActor: h,
        creditActor: h,
      );
    }
  }

  static void spawnCone(
    SpatialWorld world, {
    required double x,
    required double y,
    required double angle,
    required int argb,
    double radius = 1.6,
    double life = 0.38,
  }) {
    spawnBurst(
      world,
      x: x,
      y: y,
      argb: argb,
      radius: radius,
      angle: angle,
      life: life,
      kind: SpatialBurstKind.cone,
    );
  }

  static void spawnSpark(
    SpatialWorld world, {
    required double x,
    required double y,
    required int argb,
    double radius = 0.35,
    double life = 0.28,
  }) {
    spawnBurst(
      world,
      x: x,
      y: y,
      argb: argb,
      radius: radius,
      life: life,
      kind: SpatialBurstKind.spark,
    );
  }

  static void spawnSlash(
    SpatialWorld world, {
    required SpatialActor from,
    required SpatialActor to,
    required bool isCrit,
  }) {
    final dx = to.x - from.x;
    final dy = to.y - from.y;
    final angle = math.atan2(dy, dx);
    final warrior = from.heroRole == HeroRole.warrior;
    final rogue = from.heroRole == HeroRole.rogue;
    // WoW-like weapon swing: wide arc near the attacker, impact spark on target.
    spawnBurst(
      world,
      x: from.x + dx * 0.35,
      y: from.y + dy * 0.35,
      argb: isCrit
          ? _floaterCrit
          : (warrior ? 0xFFFFD070 : (rogue ? 0xFFFFB0C0 : 0xFFFFE8A0)),
      radius: warrior ? (isCrit ? 1.35 : 1.15) : (isCrit ? 1.0 : 0.8),
      angle: angle,
      slash: true,
      life: warrior ? (isCrit ? 0.42 : 0.34) : (isCrit ? 0.32 : 0.24),
    );
    // Second trailing arc (heavier weapons).
    if (warrior || isCrit) {
      spawnBurst(
        world,
        x: from.x + dx * 0.55,
        y: from.y + dy * 0.55,
        argb: 0x88FFF8E0,
        radius: warrior ? 0.95 : 0.7,
        angle: angle + 0.25,
        slash: true,
        life: 0.22,
      );
    }
    spawnBurst(
      world,
      x: to.x,
      y: to.y,
      argb: isCrit ? _floaterCrit : 0xFFFFC14A,
      radius: warrior ? 0.55 : 0.35,
      life: 0.18,
    );
  }

  static void setAttackAnim(SpatialActor from, SpatialActor to, double life) {
    from.attackFlash = life;
    from.attackAimX = to.x;
    from.attackAimY = to.y;
    // Facing catches up smoothly; punch aim snaps for the lunge.
    CombatPresence.updateFacing(from, to.x, to.y, 0.08);
  }

  static void _tickCombatBuffs(SpatialWorld world, double dt) {
    for (final a in world.heroes) {
      _tickActorBuffs(world, a, dt);
    }
    for (final a in world.enemies) {
      _tickActorBuffs(world, a, dt);
    }
    for (final a in world.pets) {
      _tickActorBuffs(world, a, dt);
    }
  }

  static void _tickActorBuffs(SpatialWorld world, SpatialActor a, double dt) {
    a.tickPictureRush(dt);
    if (a.shieldBlockTimer > 0) {
      a.shieldBlockTimer = math.max(0, a.shieldBlockTimer - dt);
    }
    if (a.shieldWallTimer > 0) {
      a.shieldWallTimer = math.max(0, a.shieldWallTimer - dt);
    }
    if (a.lastStandTimer > 0) {
      a.lastStandTimer = math.max(0, a.lastStandTimer - dt);
      if (a.lastStandTimer <= 0 && a.bonusMaxHp > 0) {
        a.bonusMaxHp = 0;
        if (a.hp > a.effectiveMaxHp) a.hp = a.effectiveMaxHp;
      }
    }
    if (a.forcedTargetTimer > 0) {
      a.forcedTargetTimer = math.max(0, a.forcedTargetTimer - dt);
      if (a.forcedTargetTimer <= 0) a.forcedTargetId = null;
    }
    if (a.focusLockTimer > 0) {
      a.focusLockTimer = math.max(0, a.focusLockTimer - dt);
    }
    if (a.attackSlowTimer > 0) {
      a.attackSlowTimer = math.max(0, a.attackSlowTimer - dt);
    }
    if (a.enrageTimer > 0) {
      a.enrageTimer = math.max(0, a.enrageTimer - dt);
    }
    if (a.specialCd > 0) {
      a.specialCd = math.max(0, a.specialCd - dt);
    }
    if (a.telegraphTimer > 0) {
      a.telegraphTimer = math.max(0, a.telegraphTimer - dt);
    }
    if (a.sunderTimer > 0) {
      a.sunderTimer = math.max(0, a.sunderTimer - dt);
      if (a.sunderTimer <= 0) a.sunderStacks = 0;
    }
    if (a.demoShoutTimer > 0) {
      a.demoShoutTimer = math.max(0, a.demoShoutTimer - dt);
    }
    if (a.livingBombTimer > 0) {
      a.livingBombTimer = math.max(0, a.livingBombTimer - dt);
      if (a.livingBombTimer <= 0) {
        a.livingBombDps = 0;
        a.livingBombCasterId = null;
      }
    }
    if (a.bleedTimer > 0) {
      a.bleedTimer = math.max(0, a.bleedTimer - dt);
      if (a.bleedTimer <= 0) {
        a.bleedDps = 0;
        a.bleedAcc = 0;
        a.bleedCasterId = null;
        a.bleedAbilityId = null;
      }
    }
    if (a.stunTimer > 0) {
      a.stunTimer = math.max(0, a.stunTimer - dt);
    }
    if (a.rootTimer > 0) {
      a.rootTimer = math.max(0, a.rootTimer - dt);
    } else if (a.ccRootDrLevel > 0) {
      a.ccRootDrLevel = math.max(0, a.ccRootDrLevel - 1);
    }
    if (a.castingTimer > 0) {
      a.castingTimer = math.max(0, a.castingTimer - dt);
      if (a.castingTimer <= 0) {
        a.pendingCastDef = null;
        a.castingDuration = 0;
      }
    }
    if (a.spiritRegenPaused > 0) {
      a.spiritRegenPaused = math.max(0, a.spiritRegenPaused - dt);
    }
    if (a.painSuppressionTimer > 0) {
      a.painSuppressionTimer = math.max(0, a.painSuppressionTimer - dt);
    }
    if (a.fortitudeTimer > 0) {
      a.fortitudeTimer = math.max(0, a.fortitudeTimer - dt);
      if (a.fortitudeTimer <= 0 && a.hp > a.effectiveMaxHp) {
        a.hp = a.effectiveMaxHp;
      }
    }
    if (a.powerInfusionTimer > 0) {
      a.powerInfusionTimer = math.max(0, a.powerInfusionTimer - dt);
    }
    if (a.combustionTimer > 0) {
      a.combustionTimer = math.max(0, a.combustionTimer - dt);
    }
    if (a.beaconTimer > 0) {
      a.beaconTimer = math.max(0, a.beaconTimer - dt);
      if (a.beaconTimer <= 0) a.beaconTargetId = null;
    }
    if (a.iceBlockTimer > 0) {
      a.iceBlockTimer = math.max(0, a.iceBlockTimer - dt);
    }
    if (a.sliceAndDiceTimer > 0) {
      a.sliceAndDiceTimer = math.max(0, a.sliceAndDiceTimer - dt);
    }
    if (a.bladeFlurryTimer > 0) {
      a.bladeFlurryTimer = math.max(0, a.bladeFlurryTimer - dt);
    }
    if (a.sprintTimer > 0) {
      a.sprintTimer = math.max(0, a.sprintTimer - dt);
    }
    if (a.vanishTimer > 0) {
      a.vanishTimer = math.max(0, a.vanishTimer - dt);
    }
    if (a.killingSpreeTimer > 0) {
      a.killingSpreeTimer = math.max(0, a.killingSpreeTimer - dt);
    }
    if (a.shockwaveFlash > 0) {
      a.shockwaveFlash = math.max(0, a.shockwaveFlash - dt);
    }
    if (a.livingBombArmed > 0) {
      a.livingBombArmed = math.max(0, a.livingBombArmed - dt);
      // Desync guard: no live bomb on any foe → clear armed chip.
      if (a.livingBombArmed > 0 &&
          !world.enemies.any(
            (e) =>
                e.hp > 0 &&
                e.livingBombTimer > 0 &&
                e.livingBombCasterId == a.id,
          )) {
        a.livingBombArmed = 0;
      }
    }
    _CombatPathing.tickStringTimers(a.abilityCd, dt);
    _CombatPathing.tickStringTimers(
      a.buffTimers,
      dt,
      onExpire: (key) {
        if (key == 'hot') {
          a.hotHps = 0;
          a.hotAcc = 0;
          a.hotCasterId = null;
        }
      },
    );
    // Ally HoT ticks (Riptide / Renew / Rejuv) — credit the caster, not target.
    if (a.team == SpatialTeam.hero &&
        a.hp > 0 &&
        (a.buffTimers['hot'] ?? 0) > 0 &&
        a.hotHps > 0) {
      a.hotAcc += a.hotHps * dt;
      if (a.hotAcc >= 1) {
        final tick = a.hotAcc.floor();
        a.hotAcc -= tick;
        final before = a.hp;
        a.hp = math.min(a.effectiveMaxHp, a.hp + tick);
        final gained = a.hp - before;
        if (gained > 0) {
          recordHeroHeal(_heroById(world, a.hotCasterId), gained);
        }
      }
    }
    CombatPresence.tick(a, dt);
  }

  static double abilityCdLeft(SpatialActor a, AbilityId id) =>
      a.abilityCd[id.name] ?? 0;

  static void startAbilityCd(
    SpatialWorld world,
    SpatialActor a,
    AbilityId id,
    double cd,
  ) {
    if (cd > 0) a.abilityCd[id.name] = cd;
    world.pendingAbilityCasts++;
    final hold = RigAbilityClips.holdFor(id.name);
    if (hold > 0) {
      a.animAbility = id;
      a.poseTime = 0;
      a.poseHold = hold;
    }
  }

  static void spendRage(SpatialActor a, int cost) {
    a.rage = math.max(0, a.rage - cost);
  }

  static void gainRage(SpatialActor a, double amount) {
    a.rage = math.min(100, a.rage + amount);
  }

  /// Incoming damage to a hero after mitigation / absorbs.
  static int applyHeroIncomingDamage(
    SpatialWorld world,
    SpatialActor hero,
    int rawDamage, {
    required bool reducedVfx,
    required math.Random rng,
    bool isMelee = true,
  }) => combatApplyHeroIncomingDamage(
    world,
    hero,
    rawDamage,
    reducedVfx: reducedVfx,
    rng: rng,
    isMelee: isMelee,
  );

  /// Direct heal to the lowest ally (used by Penance side-heal in WotLK kit).
  static void healLowestAlly(
    SpatialWorld world,
    int amount, {
    required bool reducedVfx,
    SpatialActor? healer,
  }) {
    final heal = math.max(1, amount + world.petHealBoost);
    SpatialActor? lowest;
    var worst = 2.0;
    for (final h in world.heroes) {
      if (!h.isAlive) continue;
      final frac = h.hp / math.max(1, h.effectiveMaxHp);
      if (frac < worst) {
        worst = frac;
        lowest = h;
      }
    }
    if (lowest == null || heal <= 0) return;
    final before = lowest.hp;
    lowest.hp = math.min(lowest.effectiveMaxHp, lowest.hp + heal);
    final gained = lowest.hp - before;
    recordHeroHeal(healer, gained);
    if (gained > 0 && gained >= 8) {
      spawnFloater(
        world,
        x: lowest.x,
        y: lowest.y - 0.4,
        text: '+$gained',
        argb: floaterHeal,
        life: 0.4,
        priority: 2,
        onActor: lowest,
        creditActor: healer ?? lowest,
      );
    }
  }

  static void _triggerPrayerOfMending(SpatialWorld world, SpatialActor hit) {
    if (hit.pomCharges <= 0 || hit.pomHeal <= 0) return;
    final heal = hit.pomHeal;
    hit.pomCharges -= 1;
    final before = hit.hp;
    hit.hp = math.min(hit.effectiveMaxHp, hit.hp + heal);
    final gained = hit.hp - before;
    if (gained > 0) {
      final credit = _heroById(world, hit.hotCasterId) ?? hit;
      spawnFloater(
        world,
        x: hit.x,
        y: hit.y - 0.35,
        text: '+$gained',
        argb: floaterHeal,
        life: 0.45,
        priority: 2,
        onActor: hit,
        creditActor: credit,
      );
      spawnSpark(
        world,
        x: hit.x,
        y: hit.y,
        argb: 0xFFFFF0A0,
        radius: 0.5,
        life: 0.3,
      );
    }
    if (hit.pomCharges <= 0) {
      hit.pomHeal = 0;
      return;
    }
    // Bounce to another injured ally.
    SpatialActor? next;
    var worst = 1.0;
    for (final h in world.heroes) {
      if (!h.isAlive || h.id == hit.id || h.pomCharges > 0) continue;
      final frac = h.hp / math.max(1, h.effectiveMaxHp);
      if (frac < worst) {
        worst = frac;
        next = h;
      }
    }
    if (next == null) {
      hit.pomCharges = 0;
      hit.pomHeal = 0;
      return;
    }
    next.pomCharges = hit.pomCharges;
    next.pomHeal = heal;
    hit.pomCharges = 0;
    hit.pomHeal = 0;
  }

  /// Softens caster kit casts vs white hits so spam kits don't eclipse melee.
  /// Raised toward parity after AL20 dense-pack boards left casters soft.
  static const double casterAbilityTax = 0.92;

  static ({int damage, String? tag, int tagArgb}) _classAttackMods(
    SpatialWorld world,
    SpatialActor hero,
    int baseDamage, {
    required math.Random rng,
  }) => combatClassAttackMods(world, hero, baseDamage, rng: rng);

  static ({GameState state, int gold}) _tickBurningGround(
    SpatialWorld world,
    GameState state, {
    required double dt,
    required math.Random rng,
  }) {
    var gold = 0;
    for (final g in world.groundFx) {
      if (g.tickDamage <= 0) continue;
      g.tickAcc += dt;
      if (g.tickAcc < 0.7) continue;
      g.tickAcc -= 0.7;
      final owner = _heroById(world, g.ownerId);
      for (final e in world.enemies) {
        if (e.hp <= 0 || e.dormant) continue;
        if (distPoint(g.x, g.y, e.x, e.y) > g.radius) continue;
        final dealt = CombatRatings.mitigateByArmor(
          rawDamage: g.tickDamage,
          defense: e.effectiveDefense,
          attackerAttack: owner?.attack ?? g.tickDamage,
        );
        final wasAlive = e.hp > 0;
        hurtEnemy(world, e, dealt);
        if (owner != null) recordHeroDamage(owner, dealt);
        if (wasAlive && e.hp <= 0) {
          final killed = onEnemyKilled(world, state, e, rng);
          gold += killed.gold;
          state = killed.state;
        }
      }
    }
    for (final hero in world.heroes) {
      if (hero.channelTicksLeft <= 0) continue;
      hero.channelAcc += dt;
      if (hero.channelAcc < 0.4) continue;
      hero.channelAcc -= 0.4;
      hero.channelTicksLeft -= 1;
      if (hero.channelKind == 'heal') {
        SpatialActor? ally;
        for (final h in world.heroes) {
          if (h.id == hero.channelTargetId && h.isAlive) {
            ally = h;
            break;
          }
        }
        if (ally != null) {
          final before = ally.hp;
          ally.hp = math.min(ally.effectiveMaxHp, ally.hp + hero.channelAmount);
          final gained = ally.hp - before;
          if (gained > 0) recordHeroHeal(hero, gained);
        }
      } else {
        SpatialActor? foe;
        for (final e in world.enemies) {
          if (e.id == hero.channelTargetId && e.hp > 0 && !e.dormant) {
            foe = e;
            break;
          }
        }
        if (foe != null) {
          final wasAlive = foe.hp > 0;
          final dealt = CombatRatings.mitigateByArmor(
            rawDamage: hero.channelAmount,
            defense: foe.effectiveDefense,
            attackerAttack: hero.attack,
          );
          hurtEnemy(world, foe, dealt);
          recordHeroDamage(hero, dealt);
          if (wasAlive && foe.hp <= 0) {
            final killed = onEnemyKilled(world, state, foe, rng);
            gold += killed.gold;
            state = killed.state;
          }
        }
      }
      if (hero.channelTicksLeft <= 0) {
        hero.channelAmount = 0;
        hero.channelTargetId = '';
        hero.channelKind = '';
      }
    }
    return (state: state, gold: gold);
  }

  @visibleForTesting
  static void testTickFloaters(SpatialWorld world, double dt) {
    _tickFloaters(world, dt);
  }

  static void _tickFloaters(SpatialWorld world, double dt) {
    for (final f in world.floaters) {
      f.life -= dt;
      if (f.followActorId != null &&
          (f.placement == CombatFloaterPlacement.unitPill ||
              f.placement == CombatFloaterPlacement.payoff)) {
        final anchor = _actorById(world, f.followActorId!);
        if (anchor != null) {
          f.x = anchor.x;
          if (f.placement == CombatFloaterPlacement.unitPill) {
            f.y = anchor.y + 0.35 + f.pillStackOffset;
          }
        }
      }
      if (f.placement.isGutter ||
          f.placement == CombatFloaterPlacement.unitPill) {
        continue;
      }
      f.x += f.vx * dt;
      f.y += f.vy * dt;
      f.vx *= 0.92;
      f.vy *= 0.94;
    }
    world.floaters.removeWhere((f) => f.life <= 0);
    _stackUnitPills(world);
    for (final b in world.bursts) {
      b.life -= dt;
      if (b.vx == 0 && b.vy == 0) continue;
      b.x += b.vx * dt;
      b.y += b.vy * dt;
      b.vy += 7.5 * dt;
      b.vx *= 0.98;
    }
    world.bursts.removeWhere((b) => b.life <= 0);
    for (final g in world.groundFx) {
      g.life -= dt;
    }
    world.groundFx.removeWhere((g) => g.life <= 0);
    void tickFlash(SpatialActor a) {
      if (a.attackFlash > 0) {
        a.attackFlash = (a.attackFlash - dt).clamp(0, 1);
      }
      if (a.castFlash > 0) {
        a.castFlash = (a.castFlash - dt).clamp(0, 1);
      }
      if (a.hitFlash > 0) {
        a.hitFlash = (a.hitFlash - dt).clamp(0, 1);
      }
      if (a.poseHold > 0) a.poseTime += dt;
      final flashGone = a.attackFlash <= 0 && a.castFlash <= 0;
      final poseGone = a.poseHold <= 0 || a.poseTime >= a.poseHold;
      if (flashGone && poseGone) {
        a.animAbility = null;
        a.poseHold = 0;
      }
    }

    for (final a in world.heroes) {
      tickFlash(a);
    }
    for (final a in world.enemies) {
      tickFlash(a);
    }
    for (final a in world.pets) {
      tickFlash(a);
    }
    if (world.bossBannerTimer > 0) {
      world.bossBannerTimer = math.max(0, world.bossBannerTimer - dt);
    }
    if (world.beatCalloutTimer > 0) {
      world.beatCalloutTimer = math.max(0, world.beatCalloutTimer - dt);
    }
    SpellSparks.tick(world, dt);
  }

  /// Presentation clock only: burst life, cast flash, sparks. Combat stats
  /// stay on [step]. Tests use this so a paused frame and a 2× step are
  /// deterministic.
  static void agePresentationForTest(SpatialWorld world, double dt) {
    _tickFloaters(world, dt);
  }

  /// Fresh-floor mana so a healer's first spell is not a 10s wait from 0.
  static const double healerOpeningMana = 55;

  /// DPS mana / energy / runic so the first pack dump is not starved by a
  /// cheaper ST filler while resource ticks up from 0.
  static const double dpsOpeningResource = 28;

  static void _seedOpeningResource(SpatialActor actor, HeroSpecDef spec) {
    if (spec.isHealer) {
      actor.rage = healerOpeningMana;
      return;
    }
    if (spec.isTank) return;
    if (spec.resource == SpecResource.mana ||
        spec.resource == SpecResource.energy ||
        spec.resource == SpecResource.runic) {
      actor.rage = dpsOpeningResource;
    }
  }

  static SpatialWorld build(
    GameState state, {
    double threatScale = 1.0,
    bool? afkAssist,
    bool roleCover = false,
    bool pullFirstPack = false,
  }) {
    final room = state.currentRoom;
    final anomaly = GauntletAnomalies.forFloor(
      room.floorNumber,
      inGauntlet: state.inGauntlet,
      pact: GauntletPacts.parse(state.gauntletPact),
    );
    final fighting = state.combatHeroes;
    final map = RoomLayouts.forFloor(
      floorNumber: room.floorNumber,
      room: room,
      dungeonId: state.dungeonId,
      layoutSeed: state.layoutSeed,
      enemyCountOverride: state.enemies.length,
      ascensionLevel: state.ascensionLevel,
      keyLevel: GameLogic.layoutKeyLevel(state),
      pressureBonus: GauntletAnomalies.layoutPressureBonus(anomaly),
      extraCombatRooms: GauntletAnomalies.extraCombatRooms(anomaly),
      tightRooms: GauntletAnomalies.tightRooms(anomaly),
      partyMark: PartyFloorMark.pick(
        specs: [for (final h in fighting) h.spec],
        names: [for (final h in fighting) h.name],
        floorNumber: room.floorNumber,
      ),
    );
    final isTreasure = room.type == RoomType.treasure || state.enemies.isEmpty;

    final heroes = <SpatialActor>[];
    final party = fighting;
    final entrySpawn = map.spawnPoints.isNotEmpty
        ? map.spawnPoints.first
        : map.exitPoint;
    final entryClaims = <(double, double)>[];
    for (var i = 0; i < party.length; i++) {
      final hero = party[i];
      final pattern = _patternForHero(hero, state);
      final ranged = hero.spec.ranged;
      final preferred = hero.spec.preferredRange;
      final pos = CombatPresence.heroEntryPosition(
        map: map,
        spawnCell: entrySpawn,
        slotIndex: i,
        claimed: entryClaims,
      );
      entryClaims.add(pos);
      final actor = SpatialActor(
        id: 'hero_$i',
        name: hero.name,
        team: SpatialTeam.hero,
        x: pos.$1,
        y: pos.$2,
        hp: hero.currentHp,
        maxHp: state.effectiveHeroMaxHp(hero),
        attack: state.effectiveHeroAttack(hero),
        defense: state.effectiveHeroDefense(hero),
        moveSpeed: state.effectiveHeroMoveSpeed(hero),
        attackRange: hero.spec.attackRange,
        attackCooldown: 1.0 / state.effectiveHeroAttackSpeed(hero),
        assetIndex: i,
        heroRole: hero.gearAffinity,
        heroSpecId: hero.specId,
        partyIndex: i,
        heroLevel: hero.level,
        fireCooldown: i * 0.12,
        pattern: pattern,
        ranged: ranged,
        preferredRange: preferred,
        blockValue: _partyHeroIsTank(hero)
            ? state.effectiveHeroStrength(hero) ~/ 20
            : 0,
        spiritRegenBonus: (hero.spec.resource == SpecResource.mana)
            ? spiritManaRegenPerSec(state.effectiveHeroSpirit(hero)) +
                  state.relicManaPerSec
            : 0,
        mp5RegenBonus: mp5ManaRegenPerSec(hero.gearMp5Bonus),
      );
      _seedOpeningResource(actor, hero.spec);
      CombatPresence.seed(actor);
      _syncHeroCataStats(actor, hero, state);
      heroes.add(actor);
    }

    final firstCombat = map.chambers.length <= 1 ? 0 : 1;
    final floorPool = map.spawnableCells(combatOnly: map.chambers.length > 1);
    final overflowSpawns = List<(int, int)>.from(floorPool);
    // Stable shuffle from layout seed so overflow doesn't jitter every rebuild.
    overflowSpawns.shuffle(math.Random(state.layoutSeed ^ 0xE2E2));
    var overflowIdx = 0;
    final used = <String>{};

    (int, int) placeEnemy(int i) {
      (int, int) candidate;
      if (i < map.enemySpawns.length) {
        candidate = map.enemySpawns[i];
      } else if (overflowSpawns.isNotEmpty) {
        candidate = overflowSpawns[overflowIdx % overflowSpawns.length];
        overflowIdx++;
      } else {
        candidate = ((map.cols / 2).floor(), (map.rows / 2).floor());
      }
      var snapped = map.snapToSpawnable(candidate.$1, candidate.$2);
      // Prefer unique cells when the map has room.
      final key = '${snapped.$1},${snapped.$2}';
      if (used.contains(key) && overflowSpawns.isNotEmpty) {
        for (var k = 0; k < overflowSpawns.length; k++) {
          final alt = overflowSpawns[(overflowIdx + k) % overflowSpawns.length];
          final altSnap = map.snapToSpawnable(alt.$1, alt.$2);
          final altKey = '${altSnap.$1},${altSnap.$2}';
          if (!used.contains(altKey)) {
            snapped = altSnap;
            break;
          }
        }
      }
      used.add('${snapped.$1},${snapped.$2}');
      return snapped;
    }

    final enemies = <SpatialActor>[];
    var echoIndex = -1;
    if (GauntletAnomalies.bossEcho(anomaly) && state.enemies.isNotEmpty) {
      echoIndex = 0;
      for (var i = 0; i < state.enemies.length; i++) {
        if (state.enemies[i].role == EnemyRole.elite) echoIndex = i;
      }
      if (echoIndex == 0 && state.enemies.length > 1) {
        echoIndex = state.enemies.length - 1;
      }
    }
    for (var i = 0; i < state.enemies.length; i++) {
      final enemy = state.enemies[i];
      final spawn = placeEnemy(i);
      final ranged =
          enemy.archetype == EnemyArchetype.ranged ||
          enemy.archetype == EnemyArchetype.support ||
          (enemy.role == EnemyRole.elite &&
              enemy.archetype != EnemyArchetype.tank &&
              enemy.archetype != EnemyArchetype.brute);
      final chamberIndex = i < map.enemyChamberIndices.length
          ? map.enemyChamberIndices[i]
          : map.chamberIndexAt(spawn.$1 + 0.5, spawn.$2 + 0.5);
      final moveSpeed = switch (enemy.archetype) {
        EnemyArchetype.swarm => 3.1,
        EnemyArchetype.brute => 2.55,
        EnemyArchetype.tank => 1.85,
        EnemyArchetype.ranged => 2.35,
        EnemyArchetype.glass => 3.4,
        EnemyArchetype.support => 2.2,
      };
      final attackRange = ranged
          ? (enemy.archetype == EnemyArchetype.support ? 4.2 : 3.9)
          : (enemy.role == EnemyRole.boss ? 2.2 : 1.45);
      enemies.add(
        SpatialActor(
          id: 'enemy_$i',
          name: enemy.name,
          team: SpatialTeam.enemy,
          x: spawn.$1 + 0.5,
          y: spawn.$2 + 0.5,
          hp: math.max(1, (enemy.currentHp * threatScale).round()),
          maxHp: math.max(1, (enemy.maxHp * threatScale).round()),
          attack: math.max(1, (enemy.attack * threatScale).round()),
          defense: enemy.defense,
          moveSpeed: enemy.role == EnemyRole.boss
              ? moveSpeed * 0.85
              : moveSpeed,
          attackRange: attackRange,
          attackCooldown: enemy.role == EnemyRole.boss
              ? 1.05
              : (enemy.archetype == EnemyArchetype.glass
                    ? 0.78
                    : (enemy.archetype == EnemyArchetype.swarm ? 0.85 : 0.95)),
          assetIndex: KenneyAssets.enemySpriteCatalogIndex(
            KenneyAssets.enemySpriteFor(
              enemy,
              dungeonId: enemy.role == EnemyRole.boss && state.inGauntlet
                  ? EnemyFlavor.gauntletBossDungeonId(
                      state.currentRoom.floorNumber,
                    )
                  : state.dungeonId,
            ),
          ),
          role: enemy.role,
          archetype: enemy.archetype,
          fireCooldown: 0.35 + i * 0.12,
          pattern: ProjectilePattern.single,
          ranged: ranged,
          preferredRange: ranged ? 3.2 : 1.2,
          chamberIndex: chamberIndex,
          dormant: enemy.role == EnemyRole.boss
              ? false
              : chamberIndex > firstCombat,
          bossEcho: i == echoIndex,
        ),
      );
    }

    final pets = <SpatialActor>[];
    final pet = state.activePet;
    if (pet != null && heroes.isNotEmpty) {
      final leader = heroes.first;
      pets.add(
        SpatialActor(
          id: 'pet_${pet.id}',
          name: pet.name,
          team: SpatialTeam.hero,
          x: leader.x - 0.55,
          y: leader.y + 0.45,
          hp: _petBodyHp(leader),
          maxHp: _petBodyHp(leader),
          attack: math.max(1, pet.totalAttackBonus),
          defense: 0,
          moveSpeed: _petTravelSpeed(leader, leader),
          attackRange: 1.35,
          attackCooldown: 0.8,
          isPet: true,
          petOwnerId: leader.id,
          fireCooldown: 0.25,
        ),
      );
    }
    // Class companions (BM / Demo / Unholy) — reuse pet combat AI.
    for (final h in heroes) {
      final spec = h.heroSpecId;
      if (spec != HeroSpecId.beastMastery &&
          spec != HeroSpecId.demonology &&
          spec != HeroSpecId.unholy) {
        continue;
      }
      final label = _classCompanionLabel(spec!);
      final atkScale = _classCompanionAtkScale(spec);
      pets.add(
        SpatialActor(
          id: 'classpet_${h.id}',
          name: label,
          team: SpatialTeam.hero,
          x: h.x - 0.45,
          y: h.y + 0.4,
          hp: _petBodyHp(h),
          maxHp: _petBodyHp(h),
          attack: math.max(2, (h.attack * atkScale).round()),
          defense: 0,
          moveSpeed: _petTravelSpeed(h, h),
          attackRange: 1.4,
          attackCooldown: 0.85,
          isPet: true,
          petOwnerId: h.id,
          fireCooldown: 0.2,
        ),
      );
    }

    final groundLoot = <GroundLoot>[];
    final chestRng = math.Random(state.layoutSeed ^ 0xC7E57);
    for (var socket = 0; socket < map.lootChestPoints.length; socket++) {
      final cell = map.lootChestPoints[socket];
      final drops = GameLogic.rollRoomChestLoot(state, random: chestRng);
      for (var i = 0; i < drops.length; i++) {
        final ang = (i / math.max(1, drops.length)) * math.pi * 2;
        groundLoot.add(
          GroundLoot(
            x: cell.$1 + 0.5 + math.cos(ang) * 0.2,
            y: cell.$2 + 0.5 + math.sin(ang) * 0.2,
            drop: drops[i],
            chestSocket: socket,
          ),
        );
      }
    }

    // 1.16 (Robert-approved): the first awake pack starts a short walk from
    // the party, so a fight opens with an enemy on screen. Position only:
    // same enemies, stats, chamber and wake rules. Live fights only: the
    // offline sim keeps its old layout, so away results do not move.
    if (pullFirstPack) {
      pullFirstPackCloser(
        map: map,
        enemies: enemies,
        entry: entrySpawn,
        firstCombat: firstCombat,
        openGateIds: {
          for (final gate in map.gates)
            if (gate.opensAfterChamber <= 0) gate.id,
        },
      );
    }

    // Goblin Hideout: chests are stolen stashes — ambush guards wake nearby.
    if (HideoutStash.isHideout(state.dungeonId)) {
      var templateHp = 40;
      var templateAtk = 6;
      var templateDef = 1;
      for (final e in enemies) {
        if (e.role != EnemyRole.boss) {
          templateHp = e.maxHp;
          templateAtk = e.attack;
          templateDef = e.defense;
          break;
        }
      }
      final ambushes = HideoutStash.planAmbushes(
        map: map,
        firstCombatChamber: firstCombat,
        threatScale: threatScale,
        rng: math.Random(state.layoutSeed ^ 0x57A5A),
        templateHp: templateHp,
        templateAtk: templateAtk,
        templateDef: templateDef,
      );
      for (final a in ambushes) {
        enemies.add(
          SpatialActor(
            id: a.id,
            name: a.name,
            team: SpatialTeam.enemy,
            x: a.x,
            y: a.y,
            hp: a.hp,
            maxHp: a.hp,
            attack: a.attack,
            defense: a.defense,
            moveSpeed: a.moveSpeed,
            attackRange: 1.4,
            attackCooldown: a.attackCooldown,
            assetIndex: KenneyAssets.enemySpriteCatalogIndex(a.spritePath),
            role: EnemyRole.normal,
            archetype: a.archetype,
            fireCooldown: 0.25,
            pattern: ProjectilePattern.single,
            ranged: false,
            preferredRange: 1.15,
            chamberIndex: a.chamberIndex,
            dormant: a.dormant,
          ),
        );
      }
    }

    return SpatialWorld(
      map: map,
      heroes: heroes,
      enemies: enemies,
      projectiles: <SpatialProjectile>[],
      groundLoot: groundLoot,
      isTreasure: isTreasure,
      happeningSpent: RoomHappening.alreadyClaimed(state),
      treasureTimer: isTreasure ? SpatialWorld.treasureShowSec : 0,
      activeChamber: firstCombat,
      clearedChambers: <int>{0},
      openGateIds: {
        for (final gate in map.gates)
          if (gate.opensAfterChamber <= 0) gate.id,
      },
      pets: pets,
      afkAssist: afkAssist ?? false,
      roleCover: roleCover,
      dungeonId: state.dungeonId,
      keystoneRunAffixes: state.keystoneRunActive
          ? List<String>.from(state.keystoneRunAffixes)
          : const <String>[],
      keystoneWeekDungeonId: state.keystoneRunActive
          ? Keystone.weekCaveId(state.metaDepth.weeklyKey)
          : '',
      inWorldBoss: state.inWorldBoss,
      inGauntlet: state.inGauntlet,
      gauntletAnomaly: anomaly,
      combatFloor: state.inDungeon ? state.currentRoom.floorNumber : 1,
      affixBannerShown: false,
      petMitigateFlat: state.petMitigateFlat,
      petHealBoost: state.petHealBoost,
      bossBannerTimer: room.type == RoomType.boss ? 2.4 : 0,
      bossBannerName: room.type == RoomType.boss
          ? (enemies.isNotEmpty ? enemies.first.name : 'BOSS')
          : '',
    );
  }

  /// Temporary summons (Army of the Dead / Feral Spirit). Caps per owner.
  static void spawnTempPets(
    SpatialWorld world, {
    required SpatialActor owner,
    required int count,
    required double duration,
    required double atkScale,
    required String namePrefix,
    required String idPrefix,
  }) {
    world.pets.removeWhere(
      (p) =>
          p.petOwnerId == owner.id &&
          p.petLifeTimer > 0 &&
          p.id.startsWith('temppet_${idPrefix}_'),
    );
    final softCap = math.min(count, 5);
    for (var i = 0; i < softCap; i++) {
      final ox = (i % 3) * 0.35 - 0.35;
      final oy = (i ~/ 3) * 0.35 + 0.35;
      world.pets.add(
        SpatialActor(
          id: 'temppet_${idPrefix}_${owner.id}_$i',
          name: softCap == 1 ? namePrefix : '$namePrefix ${i + 1}',
          team: SpatialTeam.hero,
          x: owner.x - 0.4 + ox,
          y: owner.y + 0.35 + oy,
          hp: _petBodyHp(owner),
          maxHp: _petBodyHp(owner),
          attack: math.max(1, (owner.attack * atkScale).round()),
          defense: 0,
          moveSpeed: _petTravelSpeed(owner, owner),
          attackRange: 1.35,
          attackCooldown: 0.75,
          isPet: true,
          petOwnerId: owner.id,
          petLifeTimer: duration,
          fireCooldown: 0.1 + i * 0.05,
        ),
      );
    }
  }

  /// Refresh party combat stats after gear/forge/train without resetting the floor.
  static SpatialWorld syncPartyFromState(SpatialWorld world, GameState state) {
    final heroes = <SpatialActor>[];
    final party = state.combatHeroes;
    final entrySpawn = world.map.spawnPoints.isNotEmpty
        ? world.map.spawnPoints.first
        : world.map.exitPoint;
    final entryClaims = <(double, double)>[];
    for (var i = 0; i < party.length; i++) {
      final hero = party[i];
      SpatialActor? prev;
      for (final h in world.heroes) {
        if (h.partyIndex == i) {
          prev = h;
          break;
        }
      }
      final pattern = _patternForHero(hero, state);
      final ranged = hero.spec.ranged;
      final preferred = hero.spec.preferredRange;
      late final (double, double) xy;
      if (prev != null) {
        xy = (prev.x, prev.y);
      } else {
        xy = CombatPresence.heroEntryPosition(
          map: world.map,
          spawnCell: entrySpawn,
          slotIndex: i,
          claimed: entryClaims,
        );
        entryClaims.add(xy);
      }
      final maxHp = state.effectiveHeroMaxHp(hero);
      final actor = SpatialActor(
        id: prev?.id ?? 'hero_$i',
        name: hero.name,
        team: SpatialTeam.hero,
        x: xy.$1,
        y: xy.$2,
        // Prefer live spatial HP (keeps fortitude surplus), but take state HP
        // when higher so flask / hub heals are not overwritten on sync.
        hp: hero.isAlive
            ? (prev != null
                  ? (hero.currentHp > prev.hp ? hero.currentHp : prev.hp).clamp(
                      0,
                      math.max(prev.effectiveMaxHp, maxHp),
                    )
                  : hero.currentHp.clamp(0, maxHp))
            : 0,
        maxHp: maxHp,
        attack: state.effectiveHeroAttack(hero),
        defense: state.effectiveHeroDefense(hero),
        moveSpeed: state.effectiveHeroMoveSpeed(hero),
        attackRange: hero.spec.attackRange,
        attackCooldown: 1.0 / state.effectiveHeroAttackSpeed(hero),
        assetIndex: i,
        heroRole: hero.gearAffinity,
        heroSpecId: hero.specId,
        partyIndex: i,
        heroLevel: hero.level,
        fireCooldown: prev?.fireCooldown ?? (i * 0.12),
        pattern: pattern,
        ranged: ranged,
        preferredRange: preferred,
        blockValue: _partyHeroIsTank(hero)
            ? state.effectiveHeroStrength(hero) ~/ 20
            : 0,
        spiritRegenBonus: hero.spec.resource == SpecResource.mana
            ? spiritManaRegenPerSec(state.effectiveHeroSpirit(hero)) +
                  state.relicManaPerSec
            : 0,
        mp5RegenBonus: mp5ManaRegenPerSec(hero.gearMp5Bonus),
      );
      if (prev != null) {
        _copyHeroRuntime(prev, actor);
      } else {
        CombatPresence.seed(actor);
        _seedOpeningResource(actor, hero.spec);
      }
      _syncHeroCataStats(actor, hero, state);
      final setProc = GearSets.fourPieceProc(hero.equipped);
      if (setProc != null) {
        actor.setProcChance = setProc.chance;
        actor.setProcTag = setProc.tag;
        actor.setProcArgb = setProc.argb;
      } else {
        actor.setProcChance = 0;
        actor.setProcTag = null;
      }
      heroes.add(actor);
    }

    final pets = <SpatialActor>[];
    final pet = state.activePet;
    if (pet != null && heroes.isNotEmpty) {
      SpatialActor? prevPet;
      for (final p in world.pets) {
        if (p.id.startsWith('pet_')) {
          prevPet = p;
          break;
        }
      }
      final leader = heroes.firstWhere(
        (h) => h.isAlive,
        orElse: () => heroes.first,
      );
      pets.add(
        SpatialActor(
          id: 'pet_${pet.id}',
          name: pet.name,
          team: SpatialTeam.hero,
          x: prevPet?.x ?? (leader.x - 0.55),
          y: prevPet?.y ?? (leader.y + 0.45),
          hp: _keptPetHp(prevPet, leader),
          maxHp: _petBodyHp(leader),
          attack: math.max(1, pet.totalAttackBonus),
          defense: 0,
          moveSpeed: _petTravelSpeed(leader, leader),
          attackRange: 1.35,
          attackCooldown: 0.8,
          isPet: true,
          petOwnerId: leader.id,
          fireCooldown: prevPet?.fireCooldown ?? 0.25,
        ),
      );
    }
    // Rebuild class companions after gear sync.
    for (final h in heroes) {
      final spec = h.heroSpecId;
      if (spec != HeroSpecId.beastMastery &&
          spec != HeroSpecId.demonology &&
          spec != HeroSpecId.unholy) {
        continue;
      }
      SpatialActor? prevClass;
      for (final p in world.pets) {
        if (p.id == 'classpet_${h.id}') {
          prevClass = p;
          break;
        }
      }
      final label = _classCompanionLabel(spec!);
      final atkScale = _classCompanionAtkScale(spec);
      pets.add(
        SpatialActor(
          id: 'classpet_${h.id}',
          name: label,
          team: SpatialTeam.hero,
          x: prevClass?.x ?? (h.x - 0.45),
          y: prevClass?.y ?? (h.y + 0.4),
          hp: _keptPetHp(prevClass, h),
          maxHp: _petBodyHp(h),
          attack: math.max(2, (h.attack * atkScale).round()),
          defense: 0,
          moveSpeed: _petTravelSpeed(h, h),
          attackRange: 1.4,
          attackCooldown: 0.85,
          isPet: true,
          petOwnerId: h.id,
          fireCooldown: prevClass?.fireCooldown ?? 0.2,
        ),
      );
    }
    // Preserve temporary summons across sync.
    for (final p in world.pets) {
      if (p.petLifeTimer > 0 && p.id.startsWith('temppet_')) {
        pets.add(p);
      }
    }

    return SpatialWorld(
        map: world.map,
        heroes: heroes,
        enemies: world.enemies,
        projectiles: world.projectiles,
        groundLoot: world.groundLoot,
        isTreasure: world.isTreasure,
        happeningSpent: world.happeningSpent,
        treasureOpen: world.treasureOpen,
        treasureTimer: world.treasureTimer,
        awaitingExit: world.awaitingExit,
        exitWaitTimer: world.exitWaitTimer,
        exitHoldSec: world.exitHoldSec,
        guideX: world.guideX,
        guideY: world.guideY,
        guideTimer: world.guideTimer,
        godHandCooldown: world.godHandCooldown,
        mendTimer: world.mendTimer,
        activeChamber: world.activeChamber,
        openGateIds: world.openGateIds,
        clearedChambers: world.clearedChambers,
        packShoutedChambers: world.packShoutedChambers,
        pets: pets,
        pulseX: world.pulseX,
        pulseY: world.pulseY,
        pulseTimer: world.pulseTimer,
        bossBannerTimer: world.bossBannerTimer,
        bossBannerName: world.bossBannerName,
        beatCalloutTimer: world.beatCalloutTimer,
        beatCalloutLabel: world.beatCalloutLabel,
        beatCalloutShown: world.beatCalloutShown,
        afkAssist: world.afkAssist,
        roleCover: world.roleCover,
        dungeonId: world.dungeonId,
        keystoneRunAffixes: world.keystoneRunAffixes,
        keystoneWeekDungeonId: world.keystoneWeekDungeonId,
        inWorldBoss: world.inWorldBoss,
        inGauntlet: world.inGauntlet,
        gauntletAnomaly: world.gauntletAnomaly,
        combatFloor: world.combatFloor,
        affixBannerShown: world.affixBannerShown,
        combatElapsed: world.combatElapsed,
        petMitigateFlat: state.petMitigateFlat,
        petHealBoost: state.petHealBoost,
        pendingAbilityCasts: world.pendingAbilityCasts,
        pendingFeelCrits: world.pendingFeelCrits,
        pendingFeelBigHits: world.pendingFeelBigHits,
        pendingFeelLevelUps: world.pendingFeelLevelUps,
        pendingFeelKills: world.pendingFeelKills,
        pendingFeelPickups: world.pendingFeelPickups,
        pendingFeelStairs: world.pendingFeelStairs,
        pendingFeelHits: List<CombatFeelHit>.from(world.pendingFeelHits),
        pendingFeelLaunches: List<CombatFeelLaunch>.from(
          world.pendingFeelLaunches,
        ),
        pendingAudioCues: List<String>.from(world.pendingAudioCues),
        pendingVacuumLootLine: world.pendingVacuumLootLine,
        floaters: world.floaters,
        bursts: world.bursts,
        groundFx: world.groundFx,
        spellSparks: world.spellSparks,
        godHandRadius: world.godHandRadius,
        godHandArgb: world.godHandArgb,
      )
      ..packFaceX = world.packFaceX
      ..packFaceY = world.packFaceY
      ..packFaceReady = world.packFaceReady
      ..reducedVfx = world.reducedVfx
      ..spawnPersistentVfx = world.spawnPersistentVfx;
  }

  static void _copyHeroRuntime(SpatialActor from, SpatialActor to) {
    to.attackFlash = from.attackFlash;
    to.castFlash = from.castFlash;
    to.animAbility = from.animAbility;
    to.poseTime = from.poseTime;
    to.poseHold = from.poseHold;
    to.hitFlash = from.hitFlash;
    to.attackAimX = from.attackAimX;
    to.attackAimY = from.attackAimY;
    to.faceAimX = from.faceAimX;
    to.faceAimY = from.faceAimY;
    to.vx = from.vx;
    to.vy = from.vy;
    to.impatience = from.impatience;
    to.kiteMul = from.kiteMul;
    to.kiteSide = from.kiteSide;
    to.approachFocusId = from.approachFocusId;
    to.approachX = from.approachX;
    to.approachY = from.approachY;
    to.approachHeroX = from.approachHeroX;
    to.approachHeroY = from.approachHeroY;
    to.meleeRingFocusId = from.meleeRingFocusId;
    to.meleeRingSlot = from.meleeRingSlot;
    to.barkCd = from.barkCd;
    to.lowHpBarked = from.lowHpBarked;
    to.rage = from.rage;
    to.abilityCd
      ..clear()
      ..addAll(from.abilityCd);
    to.shieldBlockTimer = from.shieldBlockTimer;
    to.shieldWallTimer = from.shieldWallTimer;
    to.lastStandTimer = from.lastStandTimer;
    to.bonusMaxHp = from.bonusMaxHp;
    to.queuedShieldSlam = from.queuedShieldSlam;
    to.revengeReady = from.revengeReady;
    to.shockwaveFlash = from.shockwaveFlash;
    to.absorbShield = from.absorbShield;
    to.painSuppressionTimer = from.painSuppressionTimer;
    to.fortitudeTimer = from.fortitudeTimer;
    to.pomCharges = from.pomCharges;
    to.pomHeal = from.pomHeal;
    to.powerInfusionTimer = from.powerInfusionTimer;
    to.innerFireActive = from.innerFireActive;
    to.kitOutMul = from.kitOutMul;
    to.kitInMul = from.kitInMul;
    to.kitHealMul = from.kitHealMul;
    to.kitHasteMul = from.kitHasteMul;
    to.kitRootBonus = from.kitRootBonus;
    to.setProcChance = from.setProcChance;
    to.setProcTag = from.setProcTag;
    to.setProcArgb = from.setProcArgb;
    to.combustionTimer = from.combustionTimer;
    to.iceBlockTimer = from.iceBlockTimer;
    to.livingBombArmed = from.livingBombArmed;
    to.hotStreakStack = from.hotStreakStack;
    to.hotStreakReady = from.hotStreakReady;
    to.arcaneCharges = from.arcaneCharges;
    to.beaconTargetId = from.beaconTargetId;
    to.beaconTimer = from.beaconTimer;
    to.comboPoints = from.comboPoints;
    to.sliceAndDiceTimer = from.sliceAndDiceTimer;
    to.bladeFlurryTimer = from.bladeFlurryTimer;
    to.sprintTimer = from.sprintTimer;
    to.vanishTimer = from.vanishTimer;
    to.killingSpreeTimer = from.killingSpreeTimer;
    to.forcedTargetId = from.forcedTargetId;
    to.forcedTargetTimer = from.forcedTargetTimer;
    to.focusEnemyId = from.focusEnemyId;
    to.focusLockTimer = from.focusLockTimer;
    to.attackSlowTimer = from.attackSlowTimer;
    to.enrageTimer = from.enrageTimer;
    to.specialCd = from.specialCd;
    to.telegraphTimer = from.telegraphTimer;
    to.telegraphSlam = from.telegraphSlam;
    to.sunderStacks = from.sunderStacks;
    to.sunderTimer = from.sunderTimer;
    to.demoShoutTimer = from.demoShoutTimer;
    to.livingBombTimer = from.livingBombTimer;
    to.livingBombDps = from.livingBombDps;
    to.livingBombAcc = from.livingBombAcc;
    to.livingBombCasterId = from.livingBombCasterId;
    to.bleedTimer = from.bleedTimer;
    to.bleedDps = from.bleedDps;
    to.bleedAcc = from.bleedAcc;
    to.bleedCasterId = from.bleedCasterId;
    to.bleedAbilityId = from.bleedAbilityId;
    to.hotHps = from.hotHps;
    to.hotAcc = from.hotAcc;
    to.hotCasterId = from.hotCasterId;
    to.rootTimer = from.rootTimer;
    to.spellCrit = from.spellCrit;
    to.stunTimer = from.stunTimer;
    to.channelTicksLeft = from.channelTicksLeft;
    to.channelAcc = from.channelAcc;
    to.channelAmount = from.channelAmount;
    to.channelTargetId = from.channelTargetId;
    to.channelKind = from.channelKind;
    to.ccRootDrLevel = from.ccRootDrLevel;
    to.castingTimer = from.castingTimer;
    to.castingDuration = from.castingDuration;
    to.pendingCastDef = from.pendingCastDef;
    to.spiritRegenPaused = from.spiritRegenPaused;
    to.physicalAttack = from.physicalAttack;
    to.spellPower = from.spellPower;
    to.dodgePercent = from.dodgePercent;
    to.parryPercent = from.parryPercent;
    to.blockChance = from.blockChance;
    to.masteryPoints = from.masteryPoints;
    to.uncrittable = from.uncrittable;
    to.damageDealt = from.damageDealt;
    to.healingDone = from.healingDone;
    to.damageTaken = from.damageTaken;
    to.meleeDamageTaken = from.meleeDamageTaken;
    to.rangedOrSpellDamageTaken = from.rangedOrSpellDamageTaken;
    to.buffTimers
      ..clear()
      ..addAll(from.buffTimers);
  }

  static ProjectilePattern _patternForHero(PartyHero hero, GameState state) {
    // Casters / ranged kits: one bolt per auto.
    if (hero.spec.ranged) {
      return ProjectilePattern.single;
    }
    return hero.weaponPattern;
  }

  /// Visual bolt style for a hero's auto-attack / default spell look.
  static SpellBoltStyle boltStyleForHero(SpatialActor hero) {
    final id = hero.heroSpecId;
    if (id == null) {
      return switch (hero.heroRole) {
        HeroRole.mage => SpellBoltStyle.fire,
        HeroRole.healer => SpellBoltStyle.holy,
        HeroRole.rogue =>
          hero.ranged ? SpellBoltStyle.arrow : SpellBoltStyle.weapon,
        _ => SpellBoltStyle.weapon,
      };
    }
    return boltStyleForSpec(id);
  }

  static SpellBoltStyle boltStyleForSpec(HeroSpecId id) {
    final def = HeroSpecs.def(id);
    return switch (def.classId) {
      HeroClassId.hunter => SpellBoltStyle.arrow,
      HeroClassId.warlock => switch (id) {
        HeroSpecId.demonology => SpellBoltStyle.demon,
        _ => SpellBoltStyle.shadow,
      },
      HeroClassId.mage => switch (id) {
        HeroSpecId.frostMage => SpellBoltStyle.frost,
        HeroSpecId.arcane => SpellBoltStyle.arcane,
        _ => SpellBoltStyle.fire,
      },
      HeroClassId.shaman => SpellBoltStyle.lightning,
      HeroClassId.druid => SpellBoltStyle.nature,
      HeroClassId.priest => switch (id) {
        HeroSpecId.shadow => SpellBoltStyle.shadow,
        _ => SpellBoltStyle.holy,
      },
      HeroClassId.paladin => SpellBoltStyle.holy,
      _ => SpellBoltStyle.weapon,
    };
  }

  /// Visual style for a cast. Prefer [def] (id + full name); [label] is fallback
  /// for auto-attack tags. Truncated shortLabels alone are not enough.
  static SpellBoltStyle boltStyleForAbility(
    SpatialActor hero, {
    String? label,
    ClassAbilityDef? def,
  }) {
    final fromVfx = def?.vfx?.boltStyle ?? def?.boltStyle;
    if (fromVfx != null) return fromVfx;

    final classId = hero.heroSpecId != null
        ? HeroSpecs.def(hero.heroSpecId!).classId
        : null;
    final byId = def == null ? null : _boltStyleForAbilityId(def.id);
    if (byId != null) return byId;

    final key = [
      ?def?.id.name,
      ?def?.name,
      ?def?.shortLabel,
      ?label,
    ].join(' ').toLowerCase();

    // Abbreviated shortLabels + full names.
    if (_keyHasAny(key, const [
          'lava',
          'fire',
          'pyro',
          'immolate',
          'immo',
          'incinerate',
          'incin',
          'chaos',
          'conflag',
          'scorch',
          'blast wave',
          'flamestrike',
          'combust',
        ]) ||
        (key.contains('nova') &&
            (key.contains('fire') || classId == HeroClassId.shaman))) {
      return SpellBoltStyle.fire;
    }
    if (_keyHasAny(key, const [
          'frost',
          'fshock',
          'ice',
          'rime',
          'glace',
          'howl',
          'cone of cold',
          'icy',
        ]) ||
        (key.contains('nova') &&
            (classId == HeroClassId.mage ||
                key.contains('frost') ||
                key.contains('ice')))) {
      return SpellBoltStyle.frost;
    }
    if (_keyHasAny(key, const ['arcane', 'prism']) &&
        !key.contains('arcane shot')) {
      return SpellBoltStyle.arcane;
    }
    if (_keyHasAny(key, const [
      'shadow',
      'haunt',
      'drain',
      'corrupt',
      'afflict',
      'umbral',
      'mind',
      'shadowfury',
    ])) {
      return SpellBoltStyle.shadow;
    }
    if (_keyHasAny(key, const [
      'fel',
      'demon',
      'metamorph',
      'guldan',
      'doomguard',
      'felguard',
    ])) {
      return SpellBoltStyle.demon;
    }
    if (_keyHasAny(key, const [
      'poison',
      'venom',
      'envenom',
      'garrote',
      'rupture',
      'serpent sting',
      'deadly poison',
    ])) {
      return SpellBoltStyle.poison;
    }
    if (_keyHasAny(key, const [
          'holy',
          'smite',
          'penance',
          'flash',
          'light',
          'consecrat',
          'exorcism',
          'divine',
          'hammer of wrath',
        ]) ||
        // 'heal' → holy only for priest/paladin (shaman/druid stay nature).
        (_keyHasAny(key, const ['heal']) &&
            (classId == HeroClassId.priest ||
                classId == HeroClassId.paladin)) ||
        (key.contains('nova') && classId == HeroClassId.priest) ||
        (key.contains('wrath') && classId == HeroClassId.paladin) ||
        (key.contains('storm') && classId == HeroClassId.paladin)) {
      return SpellBoltStyle.holy;
    }
    if (_keyHasAny(key, const [
          'star',
          'insect',
          'moon',
          'hurricane',
          'typhoon',
          'rejuve',
          'regrowth',
          'nourish',
          'riptide',
          'chain heal',
          'healing rain',
          'wild growth',
          'tranquility',
          'lifebloom',
        ]) ||
        (key.contains('wrath') && classId == HeroClassId.druid) ||
        (key.contains('heal') &&
            (classId == HeroClassId.shaman || classId == HeroClassId.druid))) {
      return SpellBoltStyle.nature;
    }
    // Hunter shots / traps — avoid matching rogue *Shot / killingSpree.
    if (classId == HeroClassId.hunter ||
        _keyHasAny(key, const [
          'arrow',
          'aimed',
          'multi',
          'steady',
          'chimera',
          'chim',
          'serpent',
          'kill command',
          'black arrow',
        ]) ||
        (key.contains('shot') &&
            !key.contains('cheap') &&
            !key.contains('kidney') &&
            (classId == HeroClassId.hunter ||
                key.contains('arcane shot') ||
                key.contains('aimed') ||
                key.contains('multi') ||
                key.contains('steady') ||
                key.contains('chimera') ||
                key.contains('scatter') ||
                key.contains('explosive')))) {
      return SpellBoltStyle.arrow;
    }
    if (_keyHasAny(key, const [
          'lightning',
          'chain',
          'thunder',
          'stormstrike',
          'earth shock',
        ]) ||
        (key.contains('storm') && classId == HeroClassId.shaman) ||
        (key.contains('clap') && key.contains('thunder')) ||
        (key.contains('bolt') && classId == HeroClassId.shaman)) {
      return SpellBoltStyle.lightning;
    }
    // Melee "storm" (Bladestorm) and generic bolt → class default.
    if (key.contains('bolt') && classId == HeroClassId.hunter) {
      return SpellBoltStyle.arrow;
    }
    return boltStyleForHero(hero);
  }

  static SpellBoltStyle? _boltStyleForAbilityId(AbilityId id) =>
      spellBoltStyleForAbilityId(id);

  /// Lasting ground disc defaults for signature AOEs (life seconds).
  static double? groundDiscLifeFor(AbilityId id) => spellGroundDiscLifeFor(id);

  static bool _keyHasAny(String key, List<String> parts) {
    for (final p in parts) {
      if (key.contains(p)) return true;
    }
    return false;
  }

  static void recordHeroDamage(SpatialActor hero, int dealt) {
    if (dealt <= 0 || hero.isPet || hero.team != SpatialTeam.hero) return;
    hero.damageDealt += dealt;
  }

  /// Apply damage to an enemy and flash the sprite so hits read on phone.
  static int hurtEnemy(
    SpatialWorld world,
    SpatialActor enemy,
    int dealt, {
    bool soft = false,
    bool isCrit = false,
    int typicalDealt = 0,
  }) => combatHurtEnemy(
    world,
    enemy,
    dealt,
    soft: soft,
    isCrit: isCrit,
    typicalDealt: typicalDealt,
  );

  /// Spawn floater when Full VFX, or priority (crit/heal/block) on Lite.
  static bool _allowFloater(VfxQuality quality, {required int priority}) {
    if (quality == VfxQuality.full) return true;
    if (quality == VfxQuality.minimal) return false;
    return priority >= 2 && quality.showPriorityFloaters;
  }

  static void recordHeroHeal(SpatialActor? healer, int gained) {
    if (healer == null ||
        gained <= 0 ||
        healer.isPet ||
        healer.team != SpatialTeam.hero) {
      return;
    }
    healer.healingDone += gained;
  }

  static void _recordHeroTaken(
    SpatialActor hero,
    int taken, {
    required bool isMelee,
  }) {
    if (taken <= 0 || hero.isPet || hero.team != SpatialTeam.hero) return;
    hero.damageTaken += taken;
    if (isMelee) {
      hero.meleeDamageTaken += taken;
    } else {
      hero.rangedOrSpellDamageTaken += taken;
    }
  }

  static SpatialActor? _heroById(SpatialWorld world, String? id) {
    if (id == null) return null;
    for (final h in world.heroes) {
      if (h.id == id) return h;
    }
    return null;
  }

  static SpatialActor? _actorById(SpatialWorld world, String id) {
    for (final h in world.heroes) {
      if (h.id == id) return h;
    }
    for (final e in world.enemies) {
      if (e.id == id) return e;
    }
    for (final p in world.pets) {
      if (p.id == id) return p;
    }
    return null;
  }

  static SpatialStepResult _stepResult(
    SpatialWorld world,
    GameState state, {
    bool roomCleared = false,
    bool partyWiped = false,
    int goldFromKills = 0,
  }) {
    final casts = world.pendingAbilityCasts;
    world.pendingAbilityCasts = 0;
    final crits = world.pendingFeelCrits;
    world.pendingFeelCrits = 0;
    final bigHits = world.pendingFeelBigHits;
    world.pendingFeelBigHits = 0;
    final levels = world.pendingFeelLevelUps;
    world.pendingFeelLevelUps = 0;
    final kills = world.pendingFeelKills;
    world.pendingFeelKills = 0;
    final pickups = world.pendingFeelPickups;
    world.pendingFeelPickups = 0;
    final stairs = world.pendingFeelStairs;
    world.pendingFeelStairs = 0;
    final feelHits = List<CombatFeelHit>.from(world.pendingFeelHits);
    world.pendingFeelHits.clear();
    final feelLaunches = <String>[];
    world.pendingFeelLaunches.removeWhere((launch) {
      if (launch.delay > 0) return false;
      feelLaunches.add(launch.id);
      return true;
    });
    final audioCues = List<String>.from(world.pendingAudioCues);
    world.pendingAudioCues.clear();
    final vacuumLine = world.pendingVacuumLootLine;
    world.pendingVacuumLootLine = null;
    return SpatialStepResult(
      world: world,
      state: state,
      roomCleared: roomCleared,
      partyWiped: partyWiped,
      goldFromKills: goldFromKills,
      kills: kills,
      abilityCasts: casts,
      critHits: crits,
      bigHits: bigHits,
      heroLevelUps: levels,
      lootPickups: pickups,
      stairsOpened: stairs > 0,
      vacuumLootLine: vacuumLine,
      feelHits: feelHits,
      feelLaunches: feelLaunches,
      audioCues: audioCues,
    );
  }

  static void _noteFeelCrit(SpatialWorld world) {
    world.pendingFeelCrits++;
  }

  /// Big outgoing damage — one short screen punch per step max.
  static void noteFeelBigHit(SpatialWorld world) {
    if (world.pendingFeelBigHits > 0) return;
    world.pendingFeelBigHits++;
  }

  static void _noteFeelLevelUp(SpatialWorld world) {
    world.pendingFeelLevelUps++;
  }

  static void _noteFeelKill(SpatialWorld world) {
    world.pendingFeelKills++;
  }

  static void _noteFeelPickup(SpatialWorld world) {
    world.pendingFeelPickups++;
  }

  /// Queue one combat-hit feel event for this step (audio mixer rate-limits).
  static void noteFeelHit(
    SpatialWorld world,
    String sfxId, {
    required SpatialActor target,
    bool heavy = false,
  }) {
    if (sfxId.isEmpty) return;
    var cx = 0.0;
    var cy = 0.0;
    var n = 0;
    for (final h in world.heroes) {
      if (!h.isAlive) continue;
      cx += h.x;
      cy += h.y;
      n++;
    }
    if (n > 0) {
      cx /= n;
      cy /= n;
    } else {
      cx = target.x;
      cy = target.y;
    }
    final dx = target.x - cx;
    final dy = target.y - cy;
    final dist = math.sqrt(dx * dx + dy * dy);
    final panBias = (dx / 6.0).clamp(-1.0, 1.0);
    final isSpell = sfxId.startsWith('spell_');
    world.pendingFeelHits.add(
      CombatFeelHit(
        impactId: sfxId,
        distance: dist,
        panBias: panBias,
        material: CombatFeel.materialFor(target.archetype),
        heavy: heavy,
        withSwish: !isSpell && sfxId != 'hit_bow',
      ),
    );
  }

  /// Resolve weapon / spell SFX for a hero hit.
  static String combatHitSfxFor({
    required SpatialActor hero,
    GameState? state,
    SpellBoltStyle? style,
  }) {
    WeaponType? weaponType;
    if (state != null &&
        hero.assetIndex >= 0 &&
        hero.assetIndex < state.heroes.length) {
      weaponType = state.heroes[hero.assetIndex]
          .itemIn(EquipmentSlot.weapon)
          ?.weaponType;
    }
    return AudioAssets.combatHitId(
      weaponType: weaponType,
      style: style,
      ranged: hero.ranged,
    );
  }

  /// Phone combat text: loot / level-up / gold read larger than damage ticks.
  static double floaterReadScale(int priority) {
    if (priority >= 2) return 1.75;
    if (priority >= 1) return 1.35;
    return 1.0;
  }

  static void _pollBeatCallouts(SpatialWorld world) {
    if (world.bossBannerTimer > 0 || world.beatCalloutTimer > 0) return;
    if (world.heroes.isEmpty) return;
    final hero = world.heroes.firstWhere(
      (h) => h.hp > 0,
      orElse: () => world.heroes.first,
    );
    RoomBeatCallout.poll(
      map: world.map,
      heroX: hero.x,
      heroY: hero.y,
      dungeonId: world.dungeonId,
      shown: world.beatCalloutShown,
      onShow: (label) {
        world.beatCalloutLabel = label;
        world.beatCalloutTimer = 2.4;
      },
    );
  }

  /// Advances spatial combat by [dt] seconds and syncs HP into [state].
  static SpatialStepResult step(
    SpatialWorld world,
    GameState state, {
    required double dt,
  }) {
    if (world.hitStopSec > 0) {
      final slice = math.min(dt, world.hitStopSec);
      world.hitStopSec = math.max(0, world.hitStopSec - dt);
      _tickFloaters(world, slice);
      return _stepResult(world, state);
    }
    if (world.slowMoSec > 0) {
      final slow = BossFinale.slice(dt, world.slowMoSec);
      world.slowMoSec = slow.slowLeft;
      dt = slow.simDt;
    }
    CombatAudioFeel.tick(world, dt);
    world.relicBossDamageMul = state.relicBossDamageMul;
    world.relicLowHpDr = state.relicLowHpDr;
    world.earlyWipeMercy = GameLogic.earlyWipeDamageMul(state);
    var nextState = state;
    var goldFromKills = 0;
    final rng = GameLogic.random;

    world.godHandCooldown = math.max(0, world.godHandCooldown - dt);
    world.bagFullFloaterCooldown = math.max(
      0,
      world.bagFullFloaterCooldown - dt,
    );
    world.pulseTimer = math.max(0, world.pulseTimer - dt);
    world.guideTimer = math.max(0, world.guideTimer - dt);
    world.reducedVfx = state.reducedVfx;
    world.vfxQuality = state.vfxQuality;
    world.combatPace = state.combatPace <= 0
        ? 1.0
        : state.combatPace.toDouble();
    CombatPayoffFeel.tickChain(world, dt);
    world.spawnPersistentVfx = state.spawnPersistentVfx;
    _updateChambers(world, reducedVfx: state.reducedVfx, softLock: false);
    _pollBeatCallouts(world);

    final inFight =
        !world.awaitingExit &&
        !world.isTreasure &&
        world.enemies.any((e) => e.hp > 0 && !e.dormant);
    if (inFight) {
      if (!world.affixBannerShown) {
        showAffixBanners(world, reducedVfx: state.reducedVfx);
        world.affixBannerShown = true;
      }
      world.combatElapsed += dt;
    }

    if (world.isTreasure) {
      world.treasureTimer -= dt;
      if (world.treasureTimer <= 0) {
        world.treasureOpen = true;
        final cell = world.map.lootChestPoints.isEmpty
            ? world.map.exitPoint
            : world.map.lootChestPoints.first;
        spawnBurst(
          world,
          x: cell.$1 + 0.5,
          y: cell.$2 + 0.5,
          argb: 0xFFFFE08A,
          radius: 0.7,
          life: 0.4,
        );
        if (!state.reducedVfx) {
          // Loot flies out of the chest in a ring of gold and violet sparks.
          for (var i = 0; i < 8; i++) {
            final a = i * math.pi / 4 + 0.2;
            spawnBurst(
              world,
              x: cell.$1 + 0.5,
              y: cell.$2 + 0.4,
              argb: i.isEven ? 0xFFFFE08A : 0xFFCC77FF,
              radius: 0.22,
              life: 0.5,
              vx: math.cos(a) * 3.2,
              vy: math.sin(a) * 3.2 - 1.5,
            );
          }
        }
        world.pendingFeelPickups += 1;
        // Chest gold paid once in completeCurrentRoom via treasureGoldBudget.
        return _stepResult(
          world,
          nextState,
          roomCleared: true,
          goldFromKills: 0,
        );
      }
      return _stepResult(world, nextState);
    }

    // Cleared: walk to exit. ONE living hero on the stairs clears the floor.
    // (Requiring the full party in a tight cluster soft-locks when someone jams.)
    if (world.awaitingExit) {
      // Epic pictures keep counting while the party walks to the stairs.
      combatTickLootPictures(world, state, dt);
      // Ensure every gate is open so the exit path can't soft-lock.
      for (final gate in world.map.gates) {
        world.openGateIds.add(gate.id);
      }
      if (world.exitHoldSec > 0) {
        world.exitHoldSec = math.max(0, world.exitHoldSec - dt);
        nextState = _syncHp(nextState, world);
        return _stepResult(world, nextState);
      }
      world.exitWaitTimer += dt;
      final exitX = world.map.exitPoint.$1 + 0.5;
      final exitY = world.map.exitPoint.$2 + 0.5;
      final guiding =
          world.guideTimer > 0 && world.guideX != null && world.guideY != null;
      const approachSlots = <(double, double)>[
        (0.0, 0.0),
        (-0.85, 0.35),
        (0.85, 0.35),
        (0.0, -0.85),
        (-0.7, -0.55),
        (0.7, -0.55),
      ];
      var slot = 0;
      var anyOnStairs = false;
      final livingHeroes = _scratchLivingHeroes..clear();
      for (final h in world.heroes) {
        if (h.isAlive) livingHeroes.add(h);
      }
      for (final hero in livingHeroes) {
        late final double tx;
        late final double ty;
        if (guiding) {
          tx = world.guideX!;
          ty = world.guideY!;
        } else {
          final dNow = distPoint(hero.x, hero.y, exitX, exitY);
          if (dNow > 3.8) {
            // Far stragglers head straight to the stairs (not a side slot).
            tx = exitX;
            ty = exitY;
          } else {
            final offset = approachSlots[slot % approachSlots.length];
            slot++;
            tx = exitX + offset.$1;
            ty = exitY + offset.$2;
          }
        }
        final snapped = snapToWalkable(world.map, world.openGateIds, tx, ty);
        _steerActor(
          hero,
          snapped.$1,
          snapped.$2,
          hero.moveSpeed * 1.65,
          world,
          dt: dt,
          holdDistance: guiding ? 0.35 : 0.18,
          separateFrom: livingHeroes,
          separationRadius: 0.45,
          separationWeight: 0.28,
        );
        if (distPoint(hero.x, hero.y, exitX, exitY) < 1.55) {
          anyOnStairs = true;
        }
      }

      // Failsafe: warp stragglers once someone is on stairs (or after a short wait).
      if (anyOnStairs && world.exitWaitTimer > 1.4) {
        for (final hero in livingHeroes) {
          if (distPoint(hero.x, hero.y, exitX, exitY) > 3.0) {
            final pad = snapToWalkable(
              world.map,
              world.openGateIds,
              exitX,
              exitY,
            );
            hero.x = pad.$1;
            hero.y = pad.$2;
          }
        }
      }

      final living = livingHeroes.length;
      // Live soft-locks feel bad if pathing jams; keep AFK snappy.
      final forceClear =
          living > 0 && world.exitWaitTimer > (world.afkAssist ? 2.2 : 3.2);
      if (living > 0 && (anyOnStairs || forceClear)) {
        if (forceClear && !anyOnStairs) {
          for (final hero in livingHeroes) {
            final pad = snapToWalkable(
              world.map,
              world.openGateIds,
              exitX,
              exitY,
            );
            hero.x = pad.$1;
            hero.y = pad.$2;
          }
        }
        nextState = _vacuumGroundLoot(world, nextState, endPictures: true);
        final gold = goldFromKills;
        return _stepResult(
          world,
          nextState,
          roomCleared: true,
          goldFromKills: gold,
        );
      }
      nextState = _syncHp(nextState, world);
      return _stepResult(world, nextState);
    }

    final guiding =
        world.guideTimer > 0 && world.guideX != null && world.guideY != null;

    _tickCombatBuffs(world, dt);

    // The healer's mend is independent of attacks and only runs while alive.
    world.mendTimer -= dt;
    while (world.mendTimer <= 0) {
      final healerAlive = world.heroes.any((h) => h.hp > 0 && actorIsHealer(h));
      if (healerAlive) {
        final mend = nextState.healerMendAmount;
        for (final hero in world.heroes) {
          if (hero.hp > 0) {
            final before = hero.hp;
            hero.hp = math.min(hero.effectiveMaxHp, hero.hp + mend);
            final gained = hero.hp - before;
            if (gained > 0) {
              SpatialActor? mendHealer;
              for (final h in world.heroes) {
                if (h.isAlive && actorIsHealer(h)) {
                  mendHealer = h;
                  break;
                }
              }
              mendHealer ??= hero;
              spawnFloater(
                world,
                x: hero.x,
                y: hero.y - 0.35,
                text: '+$gained',
                argb: floaterHeal,
                life: 0.5,
                priority: 2,
                onActor: hero,
                creditActor: mendHealer,
              );
            }
          }
        }
      }
      world.mendTimer += 1.0;
    }

    final party = _stepHeroes(
      world,
      nextState,
      dt: dt,
      rng: rng,
      guiding: guiding,
      reducedVfx: state.reducedVfx,
    );
    nextState = party.state;
    goldFromKills += party.gold;
    nextState = roomHappeningTick(world, nextState);

    // Pets follow their owner (meta pet / class pet) when set, else party leader.
    final pets = _stepPets(
      world,
      nextState,
      dt: dt,
      rng: rng,
      reducedVfx: state.reducedVfx,
    );
    nextState = pets.state;
    goldFromKills += pets.gold;

    final foes = _stepEnemies(
      world,
      nextState,
      dt: dt,
      rng: rng,
      reducedVfx: state.reducedVfx,
    );
    nextState = foes.state;
    goldFromKills += foes.gold;

    // Projectiles
    final shots = _stepProjectiles(
      world,
      nextState,
      dt: dt,
      rng: rng,
      reducedVfx: state.reducedVfx,
    );
    nextState = shots.state;
    goldFromKills += shots.gold;

    // Loot becomes real state only when collected (or after its grace period).
    nextState = _stepGroundLoot(world, nextState, dt);

    _tickFloaters(world, dt);
    final burns = _tickBurningGround(world, nextState, dt: dt, rng: rng);
    nextState = burns.state;
    goldFromKills += burns.gold;

    nextState = _syncHp(nextState, world);

    if (world.allHeroesDead) {
      return _stepResult(
        world,
        nextState,
        partyWiped: true,
        goldFromKills: goldFromKills,
      );
    }

    _updateChambers(world, reducedVfx: state.reducedVfx, softLock: true);
    nextState = _wakeAndFinishFloor(
      world,
      nextState,
      reducedVfx: state.reducedVfx,
    );

    return _stepResult(world, nextState, goldFromKills: goldFromKills);
  }

  /// Enemies: prefer the tank, kite if ranged, path around walls.
  static ({GameState state, int gold}) _stepEnemies(
    SpatialWorld world,
    GameState state, {
    required double dt,
    required math.Random rng,
    required bool reducedVfx,
  }) {
    var nextState = state;
    var goldFromKills = 0;
    shoutAwakePacks(world, reducedVfx: reducedVfx);
    // Enemies: prefer the tank, kite if ranged, path around walls.
    for (final enemy in world.enemies) {
      if (enemy.hp <= 0 || enemy.dormant) continue;
      // Living Bomb ticks + splash explode when the fuse ends.
      if (enemy.livingBombTimer > 0 && enemy.livingBombDps > 0) {
        enemy.livingBombAcc += enemy.livingBombDps * dt;
        if (enemy.livingBombAcc >= 1) {
          final tick = enemy.livingBombAcc.floor();
          enemy.livingBombAcc -= tick;
          final caster = _heroById(world, enemy.livingBombCasterId);
          var tickDmg = tick;
          if (caster != null) {
            tickDmg = math.max(
              1,
              (tick * SpecMastery.dotTickMul(masteryView(caster))).round(),
            );
          }
          final wasAlive = enemy.hp > 0;
          hurtEnemy(world, enemy, tickDmg, soft: true);
          if (caster != null) recordHeroDamage(caster, tickDmg);
          if (!reducedVfx) {
            spawnFloater(
              world,
              x: enemy.x,
              y: enemy.y - 0.25,
              text: '$tickDmg',
              argb: 0xFFFF6030,
              life: 0.4,
              onActor: enemy,
              creditActor: caster,
            );
          }
          if (wasAlive && enemy.hp <= 0) {
            final killed = onEnemyKilled(world, nextState, enemy, rng);
            goldFromKills += killed.gold;
            nextState = killed.state;
          }
        }
        if (enemy.livingBombTimer <= dt && enemy.hp > 0) {
          // Explode for splash.
          final boom = math.max(4, (enemy.livingBombDps * 3).round());
          final caster = _heroById(world, enemy.livingBombCasterId);
          for (final e in world.enemies) {
            if (e.hp <= 0 || e.dormant) continue;
            if (actorDist(enemy, e) > 2.2) continue;
            final wasAlive = e.hp > 0;
            final dealt = CombatRatings.mitigateByArmor(
              rawDamage: boom,
              defense: e.effectiveDefense,
              attackerAttack: caster?.attack ?? boom,
            );
            hurtEnemy(world, e, dealt);
            if (caster != null) recordHeroDamage(caster, dealt);
            if (!reducedVfx) {
              spawnFloater(
                world,
                x: e.x,
                y: e.y - 0.2,
                text: '$dealt',
                argb: 0xFFFF5020,
                life: 0.45,
                onActor: e,
                creditActor: caster,
              );
            }
            if (wasAlive && e.hp <= 0) {
              final killed = onEnemyKilled(world, nextState, e, rng);
              goldFromKills += killed.gold;
              nextState = killed.state;
            }
          }
          if (!reducedVfx) {
            spawnBurst(
              world,
              x: enemy.x,
              y: enemy.y,
              argb: 0xFFFF4010,
              radius: 1.4,
              life: 0.35,
            );
            spawnRing(
              world,
              x: enemy.x,
              y: enemy.y,
              argb: 0xFFFF6020,
              radius: 1.8,
              life: 0.45,
            );
          }
        }
      }
      // Bleed DoT ticks (Rip / Rake / Rend).
      if (enemy.bleedTimer > 0 && enemy.bleedDps > 0 && enemy.hp > 0) {
        enemy.bleedAcc += enemy.bleedDps * dt;
        if (enemy.bleedAcc >= 1) {
          final tick = enemy.bleedAcc.floor();
          enemy.bleedAcc -= tick;
          final caster = _heroById(world, enemy.bleedCasterId);
          var tickDmg = tick;
          if (caster != null) {
            tickDmg = math.max(
              1,
              (tick * SpecMastery.dotTickMul(masteryView(caster))).round(),
            );
          }
          final wasAlive = enemy.hp > 0;
          hurtEnemy(world, enemy, tickDmg, soft: true);
          if (caster != null) recordHeroDamage(caster, tickDmg);
          if (!reducedVfx) {
            spawnFloater(
              world,
              x: enemy.x,
              y: enemy.y - 0.2,
              text: '$tickDmg',
              argb: 0xFFC05050,
              life: 0.4,
              onActor: enemy,
              creditActor: caster,
            );
          }
          if (wasAlive && enemy.hp <= 0) {
            final killed = onEnemyKilled(world, nextState, enemy, rng);
            goldFromKills += killed.gold;
            nextState = killed.state;
          }
        }
      }
      // A DoT that just killed this foe ends the turn. A corpse does not swing.
      if (enemy.hp <= 0) continue;
      final target = _focusHero(
        enemy,
        world.heroes,
        pets: world.pets,
        casterCover: world.roleCover,
        world: world,
      );
      if (target == null) continue;

      if (enemy.stunTimer > 0) {
        _steerActor(
          enemy,
          enemy.x,
          enemy.y,
          0,
          world,
          dt: dt,
          holdDistance: 0,
          separateFrom: world.enemies,
        );
        continue;
      }

      // Enemy specials (heal / enrage / unique boss tell). A melee wind-up
      // plants the body so the cave word shows before the chip.
      tickEnemySpecials(world, enemy, target, rng: rng, reducedVfx: reducedVfx);
      if (enemy.telegraphTimer > 0) continue;

      final goal = CombatPresence.enemyMoveGoal(enemy, target, world);
      _steerActor(
        enemy,
        goal.x,
        goal.y,
        enemy.moveSpeed * enemy.moveSpeedMul,
        world,
        dt: dt,
        holdDistance: goal.hold,
        separateFrom: world.enemies,
        separationRadius: goal.separation,
      );

      final slowRate = enemy.attackSlowTimer > 0 ? 0.8 : 1.0;
      enemy.fireCooldown -= dt * slowRate;

      final afterDist = actorDist(enemy, target);
      if (enemy.fireCooldown <= 0 &&
          afterDist <= enemy.attackRange &&
          canShoot(world, enemy.x, enemy.y, target.x, target.y)) {
        enemy.fireCooldown = enemy.attackCooldown;
        // Armor matters as a percent — more DEF always helps, never immune.
        var raw = CombatRatings.mitigateByArmor(
          rawDamage: enemy.effectiveAttack,
          defense: target.effectiveDefense,
          attackerAttack: enemy.effectiveAttack,
        );
        // Glass execute: bonus damage vs low-HP heroes.
        final glassExecute =
            enemy.archetype == EnemyArchetype.glass &&
            target.hp < target.effectiveMaxHp * 0.3;
        final keyGlass =
            world.keystoneRunAffixes.contains('glass') &&
            target.hp < target.effectiveMaxHp * 0.35;
        if (glassExecute || keyGlass) {
          raw = math.max(1, (raw * (glassExecute ? 1.35 : 1.2)).round());
          if (!reducedVfx || world.spawnPersistentVfx) {
            final flavor = world.keystoneWeekDungeonId.isNotEmpty
                ? world.keystoneWeekDungeonId
                : world.dungeonId;
            spawnFloater(
              world,
              x: target.x,
              y: target.y - 0.5,
              text: glassExecute ? EnemyFlavor.glassTell(flavor) : 'EXECUTE',
              argb: 0xFFB0E0FF,
              life: 0.75,
              priority: 2,
            );
          }
        }
        if (world.afkAssist) {
          raw = math.max(1, (raw * 0.45).round());
        }
        if (enemy.ranged) {
          enemy.attackFlash = 0.12;
          SpatialCombat._addProjectiles(
            world,
            _firePattern(
              from: enemy,
              to: target,
              damage: raw,
              pattern: ProjectilePattern.single,
            ),
          );
          // Ranged hits apply attack-speed slow.
          target.attackSlowTimer = math.max(target.attackSlowTimer, 1.6);
        } else {
          enemy.attackFlash = 0.16;
          final dmg = applyHeroIncomingDamage(
            world,
            target,
            raw,
            reducedVfx: reducedVfx,
            rng: rng,
            isMelee: true,
          );
          if (!reducedVfx) {
            spawnSlash(world, from: enemy, to: target, isCrit: false);
          }
          if (dmg > 0) {
            spawnFloater(
              world,
              x: target.x,
              y: target.y - 0.25,
              text: '$dmg',
              argb: floaterDamage,
              life: 0.65,
              onActor: target,
              creditActor: enemy,
            );
            CombatPresence.onPulledAggro(world, target, reducedVfx: reducedVfx);
          }
        }
      }
    }
    return (state: nextState, gold: goldFromKills);
  }

  /// Heroes: formation + role ranges + optional God Hand steering.
  static ({GameState state, int gold}) _stepHeroes(
    SpatialWorld world,
    GameState state, {
    required double dt,
    required math.Random rng,
    required bool guiding,
    required bool reducedVfx,
  }) {
    var nextState = state;
    var goldFromKills = 0;
    // Heroes: formation + role ranges + optional God Hand steering.
    final leader = world.leader;
    SpatialActor? tankAnchor;
    for (final h in world.heroes) {
      if (h.isAlive && actorIsTank(h)) {
        tankAnchor = h;
        break;
      }
    }
    final packAnchor = tankAnchor ?? leader;
    if (!guiding && packAnchor != null) {
      CombatPresence.refreshPackFacing(world, packAnchor, dt);
    }
    world.fightClaims.clear();
    // A body clipped into a wall has no tile a swing can see, so the
    // whole party piles onto that one point. Put them back on a floor.
    for (final hero in world.heroes) {
      if (hero.isAlive) _pullOutOfWall(hero, world);
    }
    for (final enemy in world.enemies) {
      if (enemy.hp > 0) _pullOutOfWall(enemy, world);
    }

    for (var i = 0; i < world.heroes.length; i++) {
      final hero = world.heroes[i];
      if (!hero.isAlive) continue;
      final target = pickSmartFocus(hero, world);
      var tx = hero.x;
      var ty = hero.y;
      var hold = 0.0;
      final isHealer = CombatPresence.isHealerRole(hero);

      if (guiding) {
        // God Hand: tap pulls the party toward the point.
        tx = world.guideX!;
        ty = world.guideY!;
        hold = 0.35;
      } else if (target != null) {
        var preferred = CombatPresence.preferredFightRange(
          hero,
          hero.preferredRange ?? (hero.attackRange * 0.7),
        );
        if (isHealer) {
          preferred = math.max(preferred, hero.attackRange * 0.92);
        }
        final hasLos = hasClearCorridor(
          world.map,
          world.openGateIds,
          hero.x.floor(),
          hero.y.floor(),
          target.x.floor(),
          target.y.floor(),
        );
        final goal = CombatPresence.heroFightGoal(
          hero: hero,
          target: target,
          world: world,
          packAnchor: packAnchor,
          index: i,
          preferred: preferred,
          hasLos: hasLos,
        );
        tx = goal.x;
        ty = goal.y;
        hold = goal.hold;
      } else if (packAnchor != null && hero.id != packAnchor.id) {
        final goal = CombatPresence.idleSlot(
          hero: hero,
          anchor: packAnchor,
          world: world,
          index: i,
        );
        tx = goal.x;
        ty = goal.y;
        hold = 0.45;
      }

      var speedMul = hero.moveSpeedMul;
      final place = roomPlaceWordAt(world.map.chambers, hero.x, hero.y);
      if (place == 'CHOKE') {
        speedMul *= 0.62;
      }
      if (shrineBlessesHero(world.map.chambers, hero.x, hero.y) &&
          hero.team == SpatialTeam.hero &&
          !hero.isPet &&
          (hero.buffTimers['shrine'] ?? 0) <= 0) {
        hero.buffTimers['shrine'] = 14;
        final heal = math.max(4, (hero.maxHp * 0.08).round());
        final before = hero.hp;
        hero.hp = math.min(hero.effectiveMaxHp, hero.hp + heal);
        final gained = hero.hp - before;
        spawnFloater(
          world,
          x: hero.x,
          y: hero.y - 0.7,
          text: gained > 0 ? 'BLESSED +$gained' : 'BLESSED',
          argb: 0xFF70E0A0,
          life: 1.2,
          priority: 2,
        );
      }
      // Low HP: limp toward healer / behind the tank instead of holding the line.
      if (!guiding) {
        CombatPresence.tryEmergencyRetreat(
          hero,
          world,
          packAnchor: packAnchor,
          setGoal: (rtx, rty, rhold, limp) {
            tx = rtx;
            ty = rty;
            hold = rhold;
            speedMul *= limp;
          },
        );
      }

      // Keep melee DPS from racing a chamber ahead of the tank.
      // A body beside the tank on the fight line is not ahead.
      if (packAnchor != null &&
          hero.id != packAnchor.id &&
          actorIsMeleeDps(hero) &&
          target != null) {
        final toTarget = actorDist(hero, target);
        if (toTarget <= hero.attackRange * 0.97) {
          // On the arc in range — do not queue behind the tank.
        } else {
          final dx = hero.x - packAnchor.x;
          final dy = hero.y - packAnchor.y;
          final fwd = CombatPresence.fightForward(
            fromX: packAnchor.x,
            fromY: packAnchor.y,
            toX: target.x,
            toY: target.y,
          );
          final ahead = dx * fwd.$1 + dy * fwd.$2;
          if (ahead > CombatPresence.packLeash(hero)) {
            final march = CombatPresence.idleSlot(
              hero: hero,
              anchor: packAnchor,
              world: world,
              index: i,
            );
            tx = march.x;
            ty = march.y;
            hold = 0.45;
          }
        }
      }

      // Casters and healers stay behind the tank on the way in. A long
      // shot used to let the mage walk the corner first while the front
      // line shoved itself into the wall. Once the tank is in the fight,
      // the rank stands.
      if (!guiding &&
          target != null &&
          packAnchor != null &&
          hero.id != packAnchor.id &&
          CombatPresence.isBackliner(hero)) {
        final heroD = actorDist(hero, target);
        final tankD = actorDist(packAnchor, target);
        if (tankD > 2.2 && heroD + 1.45 < tankD) {
          final march = CombatPresence.idleSlot(
            hero: hero,
            anchor: packAnchor,
            world: world,
            index: i,
          );
          tx = march.x;
          ty = march.y;
          hold = 0.4;
        }
      }

      // Healers that lost the tank around a corner, or drifted off, close
      // back in. A straight offset behind the tank is often the hallway.
      if (packAnchor != null && isHealer && hero.id != packAnchor.id) {
        final blindToTank = !hasClearCorridor(
          world.map,
          world.openGateIds,
          hero.x.floor(),
          hero.y.floor(),
          packAnchor.x.floor(),
          packAnchor.y.floor(),
        );
        if (blindToTank || actorDist(hero, packAnchor) > 3.2) {
          final march = CombatPresence.idleSlot(
            hero: hero,
            anchor: packAnchor,
            world: world,
            index: i,
          );
          tx = march.x;
          ty = march.y;
          hold = blindToTank ? 0.4 : 0.75;
        }
      }

      if (!guiding && target != null) {
        final stood = CombatPresence.keepApart(
          world: world,
          hero: hero,
          target: target,
          x: tx,
          y: ty,
          claimed: world.fightClaims,
        );
        tx = stood.$1;
        ty = stood.$2;
        world.fightClaims.add((tx, ty));
      }

      _steerActor(
        hero,
        tx,
        ty,
        hero.moveSpeed * speedMul,
        world,
        dt: dt,
        holdDistance: hold,
        separateFrom: world.heroes,
      );
      _keepApproachGap(hero, world);

      if (hero.heroRole != null) {
        final partyHero =
            hero.assetIndex >= 0 && hero.assetIndex < nextState.heroes.length
            ? nextState.heroes[hero.assetIndex]
            : null;
        final offHand = partyHero?.itemIn(EquipmentSlot.offHand);
        final hasShield = offHand?.offHandKind == OffHandKind.shield;
        AbilityEffectRunner.spellcraftMul = AbilityMastery.damageMul(nextState);
        AbilityEffectRunner.tick(
          world,
          hero,
          nextState,
          dt: dt,
          rng: rng,
          reducedVfx: reducedVfx,
          hasShield: hasShield,
        );
        nextState = AbilityEffectRunner.takeState(nextState);
        goldFromKills += AbilityEffectRunner.takeGold();
      }

      if (target == null) continue;
      final dist = actorDist(hero, target);
      hero.fireCooldown -=
          dt * hero.attackSpeedMul * (hero.attackSlowTimer > 0 ? 0.65 : 1.0);
      if (hero.fireCooldown <= 0 &&
          dist <= hero.attackRange &&
          canShoot(world, hero.x, hero.y, target.x, target.y)) {
        hero.fireCooldown = hero.attackCooldown;
        final partyHero =
            hero.assetIndex >= 0 && hero.assetIndex < nextState.heroes.length
            ? nextState.heroes[hero.assetIndex]
            : null;
        final executeBonus =
            hero.heroSpecId == HeroSpecId.combat &&
            target.hp / target.maxHp < 0.35;
        final critChance = partyHero == null
            ? 5
            : nextState.effectiveHeroCrit(partyHero);
        final isCrit = rng.nextInt(100) < critChance;
        var damage = executeBonus ? (hero.attack * 1.15).round() : hero.attack;
        String? abilityTag;
        var abilityTagArgb = floaterDamage;
        final mods = _classAttackMods(world, hero, damage, rng: rng);
        damage = mods.damage;
        abilityTag = mods.tag;
        abilityTagArgb = mods.tagArgb;
        var mitigatedTypical = damage;
        if (target.role == EnemyRole.boss) {
          mitigatedTypical =
              (mitigatedTypical * BlessingConstellation.bossAtkMul(nextState))
                  .round();
        }
        if (isCrit) {
          damage = (damage * 1.75).round();
        }
        if (target.role == EnemyRole.boss) {
          damage = (damage * BlessingConstellation.bossAtkMul(nextState))
              .round();
        }
        if (!reducedVfx &&
            (abilityTag == 'SWING' ||
                abilityTag == 'WILD QUIVER' ||
                abilityTag == 'MAIN GAUCHE')) {
          spawnFloater(
            world,
            x: target.x,
            y: target.y - 0.55,
            text: abilityTag!,
            argb: abilityTagArgb,
            life: 0.55,
            priority: 1,
          );
        }
        // Melee and point-blank resolve on the spot. A blocked shot does not
        // reach this branch — the wall check above already refused it.
        final useDirect = !hero.ranged || dist <= 1.35;
        if (useDirect) {
          final wasAlive = target.hp > 0;
          var hitDmg = damage;
          if (world.afkAssist) hitDmg = (hitDmg * 2.4).round();
          final dealt = CombatRatings.mitigateByArmor(
            rawDamage: hitDmg,
            defense: target.effectiveDefense,
            attackerAttack: hero.attack,
          );
          final typicalDealt = isCrit
              ? CombatRatings.mitigateByArmor(
                  rawDamage: mitigatedTypical,
                  defense: target.effectiveDefense,
                  attackerAttack: hero.attack,
                )
              : dealt;
          hurtEnemy(
            world,
            target,
            dealt,
            isCrit: isCrit,
            typicalDealt: typicalDealt,
          );
          recordHeroDamage(hero, dealt);
          if (dealt > 0) {
            final hitStyle = abilityTag != null
                ? boltStyleForAbility(hero, label: abilityTag)
                : null;
            noteFeelHit(
              world,
              combatHitSfxFor(hero: hero, state: nextState, style: hitStyle),
              target: target,
              heavy: isCrit && dealt > 0,
            );
          }
          if (isCrit && dealt > 0) {
            _noteFeelCrit(world);
            CombatPresence.onCrit(
              world,
              hero,
              reducedVfx: reducedVfx,
              rng: rng,
            );
          }
          final resource = _actorResource(hero);
          if (actorIsTank(hero)) {
            gainRage(hero, 4 + dealt * 0.15);
            applyTankSoftThreat(hero, target);
          } else if (resource == SpecResource.rage) {
            gainRage(hero, 4 + dealt * 0.15);
          }
          if (actorIsHealer(hero)) {
            healLowestAlly(
              world,
              math.max(1, (dealt * 0.35).round()),
              reducedVfx: reducedVfx,
              healer: hero,
            );
            gainRage(hero, 3);
          }
          _grantCombatResource(hero, dealt: dealt, skipRageTank: true);
          if (hero.bladeFlurryTimer > 0) {
            var extras = 0;
            final maxExtras = switch (hero.heroSpecId) {
              // Cata Blade Flurry / Sweeping Strikes: one extra target.
              HeroSpecId.combat || HeroSpecId.arms => 1,
              _ => 99,
            };
            for (final e in world.enemies) {
              if (e.id == target.id || e.hp <= 0 || e.dormant) continue;
              if (actorDist(hero, e) > 2.2) continue;
              if (!canShoot(world, hero.x, hero.y, e.x, e.y)) continue;
              final frac = switch (hero.heroSpecId) {
                HeroSpecId.combat => 0.40,
                HeroSpecId.arms => 0.38,
                _ => 0.30,
              };
              final cleave = math.max(1, (dealt * frac).round());
              hurtEnemy(world, e, cleave, soft: true);
              recordHeroDamage(hero, cleave);
              extras++;
              if (extras >= maxExtras) break;
              // No per-cleave number — pack swings already shout on the main hit.
            }
          }
          setAttackAnim(
            hero,
            target,
            actorIsTank(hero)
                ? (isCrit || abilityTag != null ? 0.32 : 0.26)
                : 0.18,
          );
          if (!reducedVfx) {
            spawnSlash(
              world,
              from: hero,
              to: target,
              isCrit: isCrit || abilityTag != null,
            );
          }
          if (_allowFloater(
                nextState.vfxQuality,
                priority: isCrit ? 2 : (abilityTag != null ? 1 : 0),
              ) ||
              !reducedVfx) {
            _spawnHitFloater(
              world,
              x: target.x + (rng.nextDouble() - 0.5) * 0.25,
              y: target.y - 0.3,
              dealt: dealt,
              isCrit: isCrit,
              abilityArgb: abilityTag != null ? abilityTagArgb : null,
              rng: rng,
              attackerId: hero.id,
              attackerName: hero.name,
              targetId: target.id,
            );
          }
          if (wasAlive && target.hp <= 0) {
            final killed = onEnemyKilled(world, nextState, target, rng);
            goldFromKills += killed.gold;
            nextState = killed.state;
            if (!reducedVfx) {
              spawnBurst(
                world,
                x: target.x,
                y: target.y,
                argb: _floaterGold,
                radius: 0.75,
              );
            }
          }
        } else {
          hero.attackFlash = 0.12;
          SpatialCombat._addProjectiles(
            world,
            _firePattern(
              from: hero,
              to: target,
              damage: damage,
              pattern: hero.pattern,
              forcePierce: partyHero?.gearHasPierce ?? false,
              isCrit: isCrit,
              style: abilityTag != null
                  ? boltStyleForAbility(hero, label: abilityTag)
                  : boltStyleForHero(hero),
              label: abilityTag,
              labelArgb: abilityTagArgb,
            ),
          );
        }
        final ls = partyHero?.gearLifestealPercent ?? 0;
        if (ls > 0) {
          final heal = math.max(1, (damage * ls) ~/ 100);
          final before = hero.hp;
          hero.hp = math.min(hero.effectiveMaxHp, hero.hp + heal);
          final gained = hero.hp - before;
          if (gained > 0) {
            spawnFloater(
              world,
              x: hero.x,
              y: hero.y - 0.4,
              text: '+$gained',
              argb: floaterHeal,
              life: 0.55,
              priority: 2,
            );
          }
        }
      }
    }
    return (state: nextState, gold: goldFromKills);
  }

  /// Proximity wake + floor-clear gate: nothing may stay dormant forever.
  /// When the pack is dead, bank ground loot immediately and open the exit.
  static GameState _wakeAndFinishFloor(
    SpatialWorld world,
    GameState state, {
    required bool reducedVfx,
  }) {
    var nextState = state;
    // Proximity wake: don't leave later chambers forever dormant.
    for (final enemy in world.enemies) {
      if (!enemy.dormant || enemy.hp <= 0) continue;
      for (final hero in world.heroes) {
        if (!hero.isAlive) continue;
        if (actorDist(hero, enemy) < 11.0) {
          enemy.dormant = false;
          break;
        }
      }
    }
    if (world.allEnemiesDead && !world.awaitingExit) {
      // Instant vacuum — no idle shuffle while loot ages out on the floor.
      nextState = _vacuumGroundLoot(world, nextState);
      world.awaitingExit = true;
      world.exitWaitTimer = 0;
      world.pendingFeelStairs++;
      if (!reducedVfx || world.spawnPersistentVfx) {
        final ex = world.map.exitPoint.$1 + 0.5;
        final ey = world.map.exitPoint.$2 + 0.5;
        spawnRing(
          world,
          x: ex,
          y: ey,
          argb: 0xFF70E0A0,
          radius: 1.4,
          life: 0.65,
        );
        spawnBurst(
          world,
          x: ex,
          y: ey,
          argb: 0x88A0FFC0,
          radius: 0.7,
          life: 0.4,
        );
        // No "GO" floater — CLEAR corner + HOLD already say what's next.
      }
    }
    return nextState;
  }

  /// Loot on the floor: magnet toward heroes, then bank it.
  ///
  /// Mid-fight pickups still use proximity / a short grace period. Once the
  /// pack is dead, [_wakeAndFinishFloor] vacuums everything immediately.
  static GameState _stepGroundLoot(
    SpatialWorld world,
    GameState state,
    double dt,
  ) {
    var nextState = state;
    var write = 0;
    final lootList = world.groundLoot;
    for (var i = 0; i < lootList.length; i++) {
      final loot = lootList[i];
      if (loot.banked) {
        loot.age += dt;
        loot.visualLinger -= dt;
        if (loot.visualLinger > 0) {
          lootList[write++] = loot;
        } else {
          combatFinishLootPicture(
            world,
            loot,
            reducedVfx: nextState.reducedVfx,
          );
        }
        continue;
      }
      loot.age += dt;
      final nearHero = world.heroes.any(
        (h) => h.hp > 0 && distPoint(loot.x, loot.y, h.x, h.y) < 2.35,
      );
      // Magnet: pull loot toward nearest living hero.
      if (!nearHero && loot.age > 0.35) {
        SpatialActor? closest;
        var best = 9.0;
        for (final h in world.heroes) {
          if (h.hp <= 0) continue;
          final d = distPoint(loot.x, loot.y, h.x, h.y);
          if (d < best) {
            best = d;
            closest = h;
          }
        }
        if (closest != null && best < 4.5) {
          final pull = math.min(4.2 * dt, best);
          final dx = closest.x - loot.x;
          final dy = closest.y - loot.y;
          final len = math.sqrt(dx * dx + dy * dy);
          if (len > 0.01) {
            loot.x += dx / len * pull;
            loot.y += dy / len * pull;
          }
        }
      }
      if (nearHero || loot.age > 4.5) {
        final applied = GameLogic.applyLootDrops(nextState, [loot.drop]);
        nextState = applied.state;
        final resolved = applied.resolved.isEmpty
            ? null
            : applied.resolved.first;
        final keptInBag =
            resolved != null &&
            resolved.outcome == LootOutcome.stashed &&
            resolved.essenceGained == 0;
        // Credit is this tick. The picture stays; the spark waits 1.5s.
        if (keptInBag && combatLootWantsPicture(world, loot)) {
          combatBeginLootPicture(world, loot);
          _noteFeelPickup(world);
          lootList[write++] = loot;
          continue;
        }
        final salvaged =
            resolved != null &&
            resolved.outcome == LootOutcome.stashed &&
            resolved.essenceGained > 0;
        final goldPickup = resolved?.outcome == LootOutcome.gold;
        final item = loot.drop.equipment;
        final label = salvaged
            ? 'Bag full · +${resolved.essenceGained}e'
            : (item != null
                  ? item.combatPopLabel
                  : (goldPickup || loot.kind == GroundLootKind.gold
                        ? '+${loot.drop.amount}g'
                        : '+essence'));
        _noteFeelPickup(world);
        if (!nextState.reducedVfx) {
          spawnSpark(
            world,
            x: loot.x,
            y: loot.y,
            argb: salvaged
                ? _floaterEssence
                : (loot.drop.isEquipment ? _floaterGear : _floaterGold),
            radius: loot.drop.isEquipment ? 0.42 : 0.28,
          );
        }
        final showFloater = !salvaged || world.bagFullFloaterCooldown <= 0;
        if (salvaged) {
          world.bagFullFloaterCooldown = 2.0;
        }
        if (showFloater) {
          var skipGearPop = false;
          if (item != null && !salvaged) {
            var gearPops = 0;
            for (final f in world.floaters) {
              if (f.argb == _floaterGear) gearPops++;
            }
            skipGearPop = gearPops >= 2;
          }
          if (!skipGearPop) {
            spawnFloater(
              world,
              x: loot.x,
              y: item != null ? loot.y - 1.45 : loot.y - 0.2,
              text: item != null ? label : _shortFloaterLabel(label),
              argb: salvaged
                  ? _floaterEssence
                  : (item != null
                        ? _floaterGear
                        : (goldPickup || loot.kind == GroundLootKind.gold
                              ? _floaterGold
                              : _floaterEssence)),
              life: item != null ? 0.42 : (salvaged ? 1.4 : 1.15),
              priority: salvaged || item != null ? 2 : 1,
            );
          }
        }
      } else {
        lootList[write++] = loot;
      }
    }
    if (write < lootList.length) {
      lootList.removeRange(write, lootList.length);
    }
    return nextState;
  }

  /// Every bolt, arrow and thrown weapon in flight this frame.
  static ({GameState state, int gold}) _stepProjectiles(
    SpatialWorld world,
    GameState state, {
    required double dt,
    required math.Random rng,
    required bool reducedVfx,
  }) {
    var nextState = state;
    var goldFromKills = 0;
    final cols = world.map.cols;
    // Bin living actors by tile so bolts don't scan every foe.
    _CombatPathing.clearActorCells();
    for (final e in world.enemies) {
      if (e.hp <= 0 || e.dormant) continue;
      _CombatPathing.binActor(e, cols);
    }
    for (final h in world.heroes) {
      if (h.hp <= 0) continue;
      _CombatPathing.binActor(h, cols);
    }

    final remaining = _scratchProjectiles..clear();
    for (final p in world.projectiles) {
      if (p.delay > 0) {
        p.delay -= dt;
        remaining.add(p);
        continue;
      }
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.life -= dt;
      if (!reducedVfx) SpellSparks.trail(world, p);
      if (p.life <= 0 ||
          p.x < -1 ||
          p.y < -1 ||
          p.x > world.cols + 1 ||
          p.y > world.rows + 1 ||
          !_projectileCanTravel(world, p.x, p.y)) {
        continue;
      }

      final hitR = 0.55 + p.radius;
      final hitR2 = hitR * hitR;
      final cx = p.x.floor();
      final cy = p.y.floor();
      var hit = false;
      for (var oy = -1; oy <= 1 && !hit; oy++) {
        for (var ox = -1; ox <= 1 && !hit; ox++) {
          final cell = _CombatPathing.actorsInCell(cx + ox, cy + oy, cols);
          if (cell == null) continue;
          for (final v in cell) {
            if (v.team == p.team) continue;
            if (v.hp <= 0 || (v.team == SpatialTeam.enemy && v.dormant)) {
              continue;
            }
            final dx = p.x - v.x;
            final dy = p.y - v.y;
            if (dx * dx + dy * dy >= hitR2) continue;
            if (!canShoot(world, p.x, p.y, v.x, v.y)) continue;
            final wasAlive = v.hp > 0;
            final int dealt;
            if (v.team == SpatialTeam.hero) {
              // Enemy shots already bake DEF at fire time.
              dealt = applyHeroIncomingDamage(
                world,
                v,
                p.damage,
                reducedVfx: reducedVfx,
                rng: rng,
                isMelee: false,
              );
            } else {
              var hitDmg = p.damage;
              if (world.afkAssist) hitDmg = (hitDmg * 2.4).round();
              final caster = _heroById(world, p.casterId);
              dealt = CombatRatings.mitigateByArmor(
                rawDamage: hitDmg,
                defense: v.effectiveDefense,
                attackerAttack: caster?.attack ?? hitDmg,
              );
              final typicalDealt = p.isCrit
                  ? CombatRatings.mitigateByArmor(
                      rawDamage: (hitDmg / 1.75).round(),
                      defense: v.effectiveDefense,
                      attackerAttack: caster?.attack ?? hitDmg,
                    )
                  : dealt;
              hurtEnemy(
                world,
                v,
                dealt,
                isCrit: p.isCrit,
                typicalDealt: typicalDealt,
              );
              if (caster != null) {
                recordHeroDamage(caster, dealt);
                applyTankSoftThreat(caster, v);
                // Ranged autos/abilities use projectiles — grant resource like
                // melee direct hits so casters/hunters aren't passive-only.
                if (dealt > 0) {
                  _grantCombatResource(caster, dealt: dealt);
                  noteFeelHit(
                    world,
                    combatHitSfxFor(
                      hero: caster,
                      state: nextState,
                      style: p.style,
                    ),
                    target: v,
                    heavy: p.isCrit,
                  );
                }
              }
            }
            if (dealt > 0 && p.isCrit) {
              _noteFeelCrit(world);
              final caster = _heroById(world, p.casterId);
              if (caster != null) {
                CombatPresence.onCrit(
                  world,
                  caster,
                  reducedVfx: reducedVfx,
                  rng: rng,
                );
              }
            }
            if (dealt > 0 &&
                (_allowFloater(
                      nextState.vfxQuality,
                      priority: p.isCrit ? 2 : (p.labelArgb != null ? 1 : 0),
                    ) ||
                    !reducedVfx)) {
              final caster = _heroById(world, p.casterId);
              _spawnHitFloater(
                world,
                x: v.x + (rng.nextDouble() - 0.5) * 0.25,
                y: v.y - 0.3,
                dealt: dealt,
                isCrit: p.isCrit,
                abilityArgb: p.labelArgb,
                rng: rng,
                attackerId: p.casterId,
                attackerName: caster?.name,
                targetId: v.id,
              );
            }
            if (p.onHitHealCaster && p.casterId != null && dealt > 0) {
              for (final h in world.heroes) {
                if (h.id == p.casterId && h.isAlive) {
                  healLowestAlly(
                    world,
                    math.max(1, (dealt * 0.4).round()),
                    reducedVfx: reducedVfx,
                    healer: h,
                  );
                  gainRage(h, 2);
                  break;
                }
              }
            }
            if (!reducedVfx && p.label == 'PYRO') {
              SpellVfx.spawnImpact(
                world,
                x: v.x,
                y: v.y,
                style: p.style,
                id: AbilityId.pyroblast,
                radius: 0.7,
              );
            } else if (p.isCrit && !reducedVfx) {
              spawnBurst(
                world,
                x: v.x,
                y: v.y,
                argb: _floaterCrit,
                radius: 0.7,
              );
            } else if (!reducedVfx) {
              final hitArgb = switch (p.style) {
                SpellBoltStyle.fire => 0xFFFF6030,
                SpellBoltStyle.holy => 0xFFFFE080,
                SpellBoltStyle.frost => 0xFF80D0FF,
                SpellBoltStyle.arcane => 0xFFC070FF,
                SpellBoltStyle.shadow => 0xFFB060E0,
                SpellBoltStyle.demon => 0xFF70FF40,
                SpellBoltStyle.nature => 0xFF70D070,
                SpellBoltStyle.poison => 0xFF90D040,
                SpellBoltStyle.lightning => 0xFFA0E8FF,
                SpellBoltStyle.arrow => 0xFFE8D080,
                SpellBoltStyle.weapon =>
                  p.team == SpatialTeam.hero ? 0xFFFFE08A : 0xFFFF6A4A,
              };
              spawnBurst(
                world,
                x: v.x,
                y: v.y,
                argb: hitArgb,
                radius: p.style == SpellBoltStyle.fire
                    ? 0.65
                    : (p.style == SpellBoltStyle.arrow ? 0.28 : 0.35),
                life: 0.2,
              );
              if (p.style != SpellBoltStyle.weapon &&
                  p.style != SpellBoltStyle.arrow) {
                SpellSparks.puff(
                  world,
                  x: v.x,
                  y: v.y,
                  style: p.style,
                  count: 4,
                );
              }
            }
            hit = true;
            p.hitsRemaining -= 1;
            if (wasAlive && v.hp <= 0 && v.team == SpatialTeam.enemy) {
              final killed = onEnemyKilled(world, nextState, v, rng);
              goldFromKills += killed.gold;
              nextState = killed.state;
              if (!reducedVfx) {
                spawnBurst(
                  world,
                  x: v.x,
                  y: v.y,
                  argb: _floaterGold,
                  radius: 0.85,
                );
              }
            }
            if (!p.pierce || p.hitsRemaining <= 0) {
              break;
            }
          }
        }
      }
      if (!hit || (p.pierce && p.hitsRemaining > 0)) {
        if (!(hit && (!p.pierce || p.hitsRemaining <= 0))) {
          remaining.add(p);
        }
      }
    }
    world.projectiles
      ..clear()
      ..addAll(remaining);
    return (state: nextState, gold: goldFromKills);
  }

  static int _petBodyHp(SpatialActor owner) =>
      math.max(12, (owner.maxHp * 0.35).round());

  static int _keptPetHp(SpatialActor? prev, SpatialActor owner) {
    final body = _petBodyHp(owner);
    if (prev == null || prev.maxHp <= 1) return body;
    if (prev.hp <= 0) return 0;
    return math.min(prev.hp, body);
  }

  /// Owner's forged move speed, plus catch-up when the pet has fallen behind.
  /// Roots on the owner do not freeze the pet.
  static double _petTravelSpeed(SpatialActor pet, SpatialActor owner) {
    final rooted = owner.rootTimer > 0 || owner.iceBlockTimer > 0;
    final stat = owner.moveSpeed * (rooted ? 1.0 : owner.moveSpeedMul);
    final pace = math.sqrt(owner.vx * owner.vx + owner.vy * owner.vy);
    final gap = distPoint(pet.x, pet.y, owner.x, owner.y);
    final catchUp = gap > 2.4 ? 1.35 : (gap > 1.15 ? 1.12 : 1.0);
    return math.max(stat, pace) * catchUp;
  }

  /// Pets: follow their owner, then hit whatever the party is hitting.
  static ({GameState state, int gold}) _stepPets(
    SpatialWorld world,
    GameState state, {
    required double dt,
    required math.Random rng,
    required bool reducedVfx,
  }) {
    var nextState = state;
    var goldFromKills = 0;
    final petLeader = world.leader;
    // The default pet list is const and empty. Expiry needs a real list.
    if (world.pets.isNotEmpty) {
      world.pets.removeWhere((p) {
        if (p.petLifeTimer <= 0) return false;
        p.petLifeTimer -= dt;
        return p.petLifeTimer <= 0;
      });
    }
    final allies = _scratchAllies
      ..clear()
      ..addAll(world.heroes)
      ..addAll(world.pets);
    for (final pet in world.pets) {
      if (petLeader == null) break;
      final leashOwner = _heroById(world, pet.petOwnerId) ?? petLeader;
      pet.moveSpeed = _petTravelSpeed(pet, leashOwner);
      final ownerFocus = HeroFocus.stickyEnemy(leashOwner, world);
      final target = ownerFocus ?? nearestActiveEnemy(pet, world.enemies);
      if (target == null) {
        final heel = CombatPresence.heelPoint(leashOwner, world);
        _steerActor(
          pet,
          heel.$1,
          heel.$2,
          pet.moveSpeed,
          world,
          dt: dt,
          holdDistance: 0.35,
          separateFrom: allies,
        );
        continue;
      }
      final fwd = CombatPresence.fightForward(
        fromX: leashOwner.x,
        fromY: leashOwner.y,
        toX: target.x,
        toY: target.y,
      );
      final spot = CombatPresence.walkableRing(
        world: world,
        cx: target.x,
        cy: target.y,
        front: (-fwd.$1, -fwd.$2),
        index: 2,
        radius: math.min(0.85, pet.attackRange * 0.55),
        fallbackX: leashOwner.x,
        fallbackY: leashOwner.y,
      );
      _steerActor(
        pet,
        spot.$1,
        spot.$2,
        pet.moveSpeed,
        world,
        dt: dt,
        holdDistance: 0.2,
        separateFrom: allies,
      );
      pet.fireCooldown -= dt;
      if (pet.fireCooldown <= 0 &&
          actorDist(pet, target) <= pet.attackRange &&
          canShoot(world, pet.x, pet.y, target.x, target.y)) {
        pet.fireCooldown = pet.attackCooldown;
        final wasAlive = target.hp > 0;
        final petHit = CombatRatings.mitigateByArmor(
          rawDamage: pet.attack,
          defense: target.effectiveDefense,
          attackerAttack: pet.attack,
        );
        hurtEnemy(world, target, petHit);
        pet.attackFlash = 0.14;
        final owner =
            _heroById(world, pet.petOwnerId) ??
            (pet.id.startsWith('classpet_')
                ? _heroById(world, pet.id.replaceFirst('classpet_', ''))
                : null);
        if (owner != null) {
          recordHeroDamage(owner, petHit);
        }
        if (!reducedVfx) {
          spawnSlash(world, from: pet, to: target, isCrit: false);
        }
        spawnFloater(
          world,
          x: target.x,
          y: target.y - 0.25,
          text: '$petHit',
          argb: _floaterPet,
          life: 0.6,
          onActor: target,
          creditActor: pet,
        );
        if (wasAlive && target.hp <= 0) {
          final killed = onEnemyKilled(world, nextState, target, rng);
          goldFromKills += killed.gold;
          nextState = killed.state;
        }
      }
    }
    return (state: nextState, gold: goldFromKills);
  }

  /// God Hand: AOE damage + brief party guidance toward the tap.
  static SpatialStepResult godHand(
    SpatialWorld world,
    GameState state, {
    required double tileX,
    required double tileY,
    int? baseDamage,
  }) {
    if (world.godHandCooldown > 0) {
      return SpatialStepResult(world: world, state: state);
    }
    world.guideX = tileX;
    world.guideY = tileY;
    world.guideTimer = 1.35;
    world.godHandCooldown = state.godHandCooldownSeconds;
    world.pulseX = tileX;
    world.pulseY = tileY;
    world.pulseTimer = 0.55;
    final damage = state.godHandSmashDamage(baseDamage: baseDamage);
    final radius = state.godHandSmashRadius;
    world.godHandRadius = radius;
    final reduced = state.reducedVfx;
    final styleArgb = switch (state.metaDepth.godHandStyle) {
      1 => 0xFFFF9040, // FOCUS — hot orange
      2 => 0xFF90D8FF, // WIDE — cool blue
      _ => 0xFFFFE080, // BAL — gold
    };
    world.godHandArgb = styleArgb;
    // Smash must read even on Minimal — one short ring, no extra floaters.
    if (state.vfxQuality == VfxQuality.minimal) {
      spawnRing(
        world,
        x: tileX,
        y: tileY,
        argb: styleArgb,
        radius: radius * 0.9,
        life: 0.28,
      );
    } else {
      spawnRing(
        world,
        x: tileX,
        y: tileY,
        argb: styleArgb,
        radius: radius * 0.95,
        life: 0.55,
      );
      spawnRing(
        world,
        x: tileX,
        y: tileY,
        argb: 0x88FFFFFF,
        radius: radius * 0.45,
        life: 0.32,
      );
      spawnBurst(
        world,
        x: tileX,
        y: tileY,
        argb: styleArgb,
        radius: radius * 0.5,
        life: 0.35,
        kind: SpatialBurstKind.ring,
      );
      spawnSpark(world, x: tileX, y: tileY, argb: 0xFFFFF8D0, radius: 0.7);
    }
    var gold = 0;
    var nextState = state;
    final rng = GameLogic.random;
    for (final enemy in world.enemies) {
      if (enemy.hp <= 0 || enemy.dormant) continue;
      if (distPoint(tileX, tileY, enemy.x, enemy.y) <= radius &&
          canShoot(world, tileX, tileY, enemy.x, enemy.y)) {
        final wasAlive = enemy.hp > 0;
        hurtEnemy(world, enemy, damage);
        if (state.vfxQuality != VfxQuality.minimal) {
          spawnFloater(
            world,
            x: enemy.x,
            y: enemy.y - 0.35,
            text: '$damage',
            argb: styleArgb,
            life: 0.75,
            priority: 2,
            onActor: enemy,
          );
        }
        if (wasAlive && enemy.hp <= 0) {
          final killed = onEnemyKilled(world, nextState, enemy, rng);
          gold += killed.gold;
          nextState = killed.state;
        }
      }
    }
    _updateChambers(world, reducedVfx: reduced, softLock: true);
    final synced = _syncHp(nextState, world);
    return _stepResult(world, synced, goldFromKills: gold);
  }

  /// Live wipe revive: same floor, heroes at 50% max HP in world + state.
  static GameState revivePartyHalf(SpatialWorld world, GameState state) {
    final fighting = state.combatHeroes;
    for (var i = 0; i < world.heroes.length && i < fighting.length; i++) {
      if (world.heroes[i].isPet) continue;
      final hero = fighting[i];
      final cap = state.effectiveHeroMaxHp(hero);
      world.heroes[i].hp = math.max(1, (cap * 0.5).round()).clamp(0, cap);
    }
    return _syncHp(state, world);
  }

  static GameState _syncHp(GameState state, SpatialWorld world) {
    final fighting = state.combatHeroes;
    final hpById = <String, int>{};
    var heroesDirty = false;
    for (var i = 0; i < fighting.length; i++) {
      final h = fighting[i];
      final spatial = i < world.heroes.length ? world.heroes[i] : null;
      final baseMax = state.effectiveHeroMaxHp(h);
      final nextHp = spatial?.hp.clamp(0, baseMax) ?? 0;
      hpById[h.id] = nextHp;
      if (nextHp != h.currentHp) heroesDirty = true;
    }
    var enemiesDirty = false;
    for (var i = 0; i < state.enemies.length; i++) {
      final e = state.enemies[i];
      final spatial = i < world.enemies.length ? world.enemies[i] : null;
      final nextHp = spatial?.hp.clamp(0, e.maxHp) ?? 0;
      if (nextHp != e.currentHp) {
        enemiesDirty = true;
        break;
      }
    }
    if (!heroesDirty && !enemiesDirty) return state;

    List<PartyHero>? heroes;
    if (heroesDirty) {
      // Keep full active party membership; Tiny only fights a subset.
      heroes = [
        for (final h in state.heroes)
          if (hpById.containsKey(h.id))
            h.copyWith(currentHp: hpById[h.id])
          else
            h,
      ];
    }
    List<EnemyUnit>? enemies;
    if (enemiesDirty) {
      enemies = <EnemyUnit>[];
      for (var i = 0; i < state.enemies.length; i++) {
        final e = state.enemies[i];
        final spatial = i < world.enemies.length ? world.enemies[i] : null;
        enemies.add(e.copyWith(currentHp: spatial?.hp.clamp(0, e.maxHp) ?? 0));
      }
    }
    return state.copyWith(heroes: heroes, enemies: enemies);
  }

  static void _updateChambers(
    SpatialWorld world, {
    bool reducedVfx = false,
    bool softLock = true,
  }) => combatUpdateChambers(world, reducedVfx: reducedVfx, softLock: softLock);

  static void _openAllGatesAndWake(SpatialWorld world) =>
      combatOpenAllGatesAndWake(world);

  /// Opens remaining gates when any *active* living enemy is unreachable.
  /// One flood-fill from the party — not heroes×enemies BFS.
  static void _unlockIfEnemiesUnreachable(SpatialWorld world) =>
      combatUnlockIfEnemiesUnreachable(world);

  /// Projectiles die on walls. An open corner (both shoulders are floor)
  /// still lets a diagonal bolt pass so it is not eaten by the tile edge.
  static bool _projectileCanTravel(SpatialWorld world, double x, double y) {
    if (world.canWalk(x, y)) return true;
    final fx = x.floor();
    final fy = y.floor();
    final lx = x - fx;
    final ly = y - fy;
    if (lx < 0.2 || lx > 0.8 || ly < 0.2 || ly > 0.8) {
      final ox = lx < 0.5 ? fx - 1 : fx + 1;
      final oy = ly < 0.5 ? fy - 1 : fy + 1;
      final sideX = world.canWalkTile(ox, fy);
      final sideY = world.canWalkTile(fx, oy);
      if (sideX && sideY) return true;
    }
    return false;
  }

  /// A shot, swing, or bolt connects only when the straight step does not
  /// cross a wall, including a diagonal corner. A body clipped into a wall
  /// is hit from the adjacent floor tile.
  static bool canShoot(
    SpatialWorld world,
    double x0,
    double y0,
    double x1,
    double y1,
  ) {
    final x1i = x1.floor();
    final y1i = y1.floor();
    if (hasClearCorridor(
      world.map,
      world.openGateIds,
      x0.floor(),
      y0.floor(),
      x1i,
      y1i,
      tight: true,
    )) {
      return true;
    }
    if (world.map.at(x1i, y1i) != TileKind.wall) return false;
    const dirs = <(int, int)>[(1, 0), (-1, 0), (0, 1), (0, -1)];
    for (final dir in dirs) {
      final nx = x1i + dir.$1;
      final ny = y1i + dir.$2;
      if (!world.canWalkTile(nx, ny)) continue;
      if (hasClearCorridor(
        world.map,
        world.openGateIds,
        x0.floor(),
        y0.floor(),
        nx,
        ny,
        tight: true,
      )) {
        return true;
      }
    }
    return false;
  }

  /// Moves a body whose tile is a wall onto the nearest floor tile.
  static void _pullOutOfWall(SpatialActor a, SpatialWorld world) {
    if (world.map.at(a.x.floor(), a.y.floor()) != TileKind.wall) return;
    final fx = a.x.floor();
    final fy = a.y.floor();
    (double, double)? best;
    var bestD = double.infinity;
    for (var r = 1; r <= 3; r++) {
      for (var dy = -r; dy <= r; dy++) {
        for (var dx = -r; dx <= r; dx++) {
          if (dx.abs() != r && dy.abs() != r) continue;
          final x = fx + dx + 0.5;
          final y = fy + dy + 0.5;
          if (!world.canWalk(x, y)) continue;
          final d = distPoint(a.x, a.y, x, y);
          if (d >= bestD) continue;
          bestD = d;
          best = (x, y);
        }
      }
      if (best != null) break;
    }
    if (best == null) return;
    a.x = best.$1;
    a.y = best.$2;
    a.vx = 0;
    a.vy = 0;
  }

  /// Apply any remaining ground loot into state and clear the pile.
  /// Used when exit starts early (AFK) or right before roomCleared.
  static GameState _vacuumGroundLoot(
    SpatialWorld world,
    GameState state, {
    bool endPictures = false,
  }) => combatVacuumGroundLoot(world, state, endPictures: endPictures);

  static ({int gold, GameState state}) onEnemyKilled(
    SpatialWorld world,
    GameState state,
    SpatialActor enemy,
    math.Random rng,
  ) {
    // Clear Living Bomb HUD if this was the armed target.
    final bombCasterId = enemy.livingBombCasterId;
    if (enemy.livingBombTimer > 0 || bombCasterId != null) {
      enemy.livingBombTimer = 0;
      enemy.livingBombDps = 0;
      enemy.livingBombAcc = 0;
      enemy.livingBombCasterId = null;
      if (bombCasterId != null) {
        final caster = _heroById(world, bombCasterId);
        if (caster != null) caster.livingBombArmed = 0;
      }
    }
    if (filmCaptureActive && enemy.role == EnemyRole.boss) {
      FilmRuntime.bossKills++;
    }
    final index = world.enemies.indexOf(enemy);
    final unit = index >= 0 && index < state.enemies.length
        ? state.enemies[index]
        : null;
    final payout = LootPipeline.killPayout(
      state: state,
      enemyRole: enemy.role,
      unit: unit,
    );
    final rewardGold = payout.gold;
    _noteFeelKill(world);
    CombatPayoffFeel.onEnemyKilled(world, enemy);
    combatNoteAudioCue(world, combatEnemyDieCue(enemy));
    final quietDeath = state.vfxQuality == VfxQuality.minimal;
    if (!quietDeath && enemy.role == EnemyRole.boss) {
      spawnFloater(
        world,
        x: enemy.x,
        y: enemy.y - 0.85,
        text: 'BOSS DOWN',
        argb: _floaterCrit,
        life: 1.55,
        priority: 3,
      );
    } else if (!quietDeath && enemy.role == EnemyRole.elite) {
      spawnFloater(
        world,
        x: enemy.x,
        y: enemy.y - 0.7,
        text: 'ELITE DOWN',
        argb: _floaterGold,
        life: 1.15,
        priority: 2,
      );
    }
    if (!state.reducedVfx) {
      if (enemy.role == EnemyRole.boss) {
        spawnRing(
          world,
          x: enemy.x,
          y: enemy.y,
          argb: _floaterCrit,
          radius: 1.35,
          life: 0.48,
        );
        spawnBurst(
          world,
          x: enemy.x,
          y: enemy.y,
          argb: 0xAAFFF0A0,
          radius: 0.85,
          life: 0.38,
        );
        spawnBossLootFountain(world, enemy.x, enemy.y);
        spawnBossGoldRain(world, enemy.x, enemy.y);
      } else if (enemy.role == EnemyRole.elite) {
        spawnRing(
          world,
          x: enemy.x,
          y: enemy.y,
          argb: _floaterGold,
          radius: 0.95,
          life: 0.36,
        );
      } else {
        spawnBurst(
          world,
          x: enemy.x,
          y: enemy.y,
          argb: 0xAAFFE8A0,
          radius: 0.55,
          life: 0.28,
        );
      }
    }
    var drops = payout.drops;
    // Shorts: the armed burst lands on the boss, the payoff the clip cuts on.
    if (filmCaptureActive && enemy.role == EnemyRole.boss) {
      final burst = FilmRuntime.takeBurstDrops(
        battleNumber: state.battleNumber,
        ascensionLevel: state.ascensionLevel,
        dungeonId: state.dungeonId,
        party: state.heroes,
        roll: LootPipeline.filmForcedGearDrops,
      );
      if (burst.isNotEmpty) {
        drops = [...drops, ...burst];
      }
    }
    String? bestGear;
    var bestRarity = -1;
    var upgradeFind = false;
    for (var i = 0; i < drops.length; i++) {
      final drop = drops[i];
      final angle = (i / math.max(1, drops.length)) * math.pi * 2;
      world.groundLoot.add(
        GroundLoot(
          x: enemy.x + math.cos(angle) * 0.35 * (0.6 + i * 0.15),
          y: enemy.y + math.sin(angle) * 0.35 * (0.6 + i * 0.15),
          drop: drop,
        ),
      );
      final item = drop.equipment;
      if (item != null && item.rarity.index >= bestRarity) {
        bestRarity = item.rarity.index;
        final name = item.combatPopLabel;
        bestGear = name.isEmpty ? item.name : name;
      }
      // C2: a find that beats what someone wears gets its own beat.
      if (item != null &&
          !upgradeFind &&
          FindUpgrade.forAnyHero(state, item)) {
        upgradeFind = true;
        final name = item.combatPopLabel;
        bestGear = name.isEmpty ? item.name : name;
        bestRarity = math.max(bestRarity, item.rarity.index);
      }
    }
    if (upgradeFind) world.pendingUpgradeFinds++;
    final nameRarity = bestRarity >= LootRarity.epic.index;
    final payoff = <String>[
      if (rewardGold > 0) '+${rewardGold}g',
      if (unit != null && payout.xp > 0) '+${payout.xp}xp',
    ];
    if (bestGear != null && bestGear.isNotEmpty) {
      // Loot label lane north of the party — not on bodies mid-fight.
      var lx = enemy.x;
      var ly = enemy.y - 1.45;
      if (world.heroes.isNotEmpty) {
        var hx = 0.0;
        var hy = 0.0;
        for (final h in world.heroes) {
          hx += h.x;
          hy += h.y;
        }
        final n = world.heroes.length;
        lx = hx / n;
        ly = hy / n - 1.55;
      }
      spawnFloater(
        world,
        x: lx,
        y: ly,
        text: upgradeFind ? FindUpgrade.line(bestGear) : bestGear,
        argb: nameRarity
            ? combatLootLabelArgb(LootRarity.values[bestRarity])
            : _floaterGear,
        life: upgradeFind
            ? math.max(FindUpgrade.labelSeconds, combatLootPictureSec)
            : (nameRarity ? combatLootPictureSec : 0.42),
        priority: upgradeFind || nameRarity ? 3 : 2,
      );
      if (upgradeFind && !state.reducedVfx) {
        spawnRing(
          world,
          x: enemy.x,
          y: enemy.y,
          argb: _floaterGear,
          radius: 0.8,
          life: 0.5,
        );
      }
    }
    if (payoff.isNotEmpty) {
      spawnFloater(
        world,
        x: enemy.x,
        y: enemy.y - 0.55,
        text: payoff.join(' · '),
        argb: bestGear != null ? _floaterGear : _floaterGold,
        life: 1.15,
        priority: bestRarity >= LootRarity.epic.index ? 3 : 1,
      );
    }
    final next = payout.state;
    if (unit != null) {
      var leveledFloater = false;
      for (final i in payout.leveled) {
        if (!leveledFloater) {
          leveledFloater = true;
          _noteFeelLevelUp(world);
          spawnFloater(
            world,
            x: world.heroes.length > i ? world.heroes[i].x : enemy.x,
            y: (world.heroes.length > i ? world.heroes[i].y : enemy.y) - 0.9,
            text: payout.leveled.length > 1
                ? 'LEVEL UP ×${payout.leveled.length}'
                : 'LEVEL UP!',
            argb: _floaterXp,
            life: 1.45,
            priority: 2,
          );
        }
        // C2: every hero who leveled gets a lift — a ring and rising sparks.
        if (!state.reducedVfx && i < world.heroes.length) {
          spawnLevelUpLift(world, world.heroes[i].x, world.heroes[i].y);
        }
        if (i < world.heroes.length) {
          final h = next.heroes[i];
          final a = world.heroes[i];
          final newMax = next.effectiveHeroMaxHp(h);
          final delta = newMax - a.maxHp;
          a.maxHp = newMax;
          if (a.hp > 0 && delta > 0) {
            a.hp = math.min(a.effectiveMaxHp, a.hp + delta);
          }
          a.attack = next.effectiveHeroAttack(h);
          a.defense = next.effectiveHeroDefense(h);
          a.heroLevel = h.level;
          a.moveSpeed = next.effectiveHeroMoveSpeed(h);
          a.attackCooldown = 1.0 / next.effectiveHeroAttackSpeed(h);
        }
      }
    }
    return (gold: rewardGold, state: next);
  }

  static SpatialActor? nearestActiveEnemy(
    SpatialActor self,
    List<SpatialActor> enemies,
  ) => HeroFocus.nearestActiveEnemy(self, enemies);

  /// Role-aware focus: peel extras off tank, sticky lock, boss/execute bias.
  static SpatialActor? pickSmartFocus(SpatialActor self, SpatialWorld world) {
    return HeroFocus.pickSmartFocus(self, world);
  }

  /// Test hook for peel / sticky focus scoring.
  static SpatialActor? pickSmartFocusForTest(
    SpatialActor self,
    SpatialWorld world,
  ) => HeroFocus.pickSmartFocus(self, world);

  /// Who [enemy] would strike. Pass [world] so a wall blocks the shot.
  /// Distance cover is not a wall: it only compares distances.
  static SpatialActor? enemyFocusForTest(
    SpatialActor enemy,
    List<SpatialActor> heroes, {
    SpatialWorld? world,
    bool casterCover = true,
  }) => _focusHero(enemy, heroes, casterCover: casterCover, world: world);

  /// Test hook: tank taunt + CombatPresence bark path.
  static bool testTauntForPresence(SpatialWorld world, SpatialActor tank) {
    return tauntLooseEnemies(world, tank, reducedVfx: false);
  }

  static int countNearbyEnemies(
    SpatialActor self,
    SpatialWorld world, {
    double radius = 3.2,
  }) {
    var n = 0;
    for (final e in world.enemies) {
      if (e.hp <= 0 || e.dormant) continue;
      if (actorDist(self, e) <= radius) n++;
    }
    return n;
  }

  static void applyTankSoftThreat(SpatialActor tank, SpatialActor enemy) {
    if (!actorIsTank(tank) || enemy.hp <= 0) return;
    if (enemy.forcedTargetTimer < 1.2) {
      enemy.forcedTargetId = tank.id;
      enemy.forcedTargetTimer = math.max(enemy.forcedTargetTimer, 1.4);
    }
  }

  /// Pull the nearest loose enemy (attacking an ally) onto [tank].
  /// Returns true when at least one enemy was taunted.
  static bool tauntLooseEnemies(
    SpatialWorld world,
    SpatialActor tank, {
    required bool reducedVfx,
  }) {
    SpatialActor? loose;
    var best = double.infinity;
    for (final e in world.enemies) {
      if (e.hp <= 0 || e.dormant) continue;
      if (e.forcedTargetTimer > 0) continue;
      final focus = _focusHero(
        e,
        world.heroes,
        pets: world.pets,
        casterCover: world.roleCover,
        world: world,
      );
      if (focus == null || focus.id == tank.id) continue;
      final d = actorDist(tank, e);
      if (d < best && d <= 5.5) {
        best = d;
        loose = e;
      }
    }
    if (loose == null) return false;
    loose.forcedTargetId = tank.id;
    loose.forcedTargetTimer = 4.0;
    if (!reducedVfx) {
      spawnFloater(
        world,
        x: loose.x,
        y: loose.y - 0.45,
        text: 'TAUNT',
        argb: 0xFFFFAA55,
        life: 0.7,
      );
      CombatPresence.onTaunt(world, tank, reducedVfx: reducedVfx);
    }
    return true;
  }

  /// Who this enemy walks toward and swings at.
  ///
  /// A live fight ([casterCover]) uses a clear shot. The anchor is the
  /// nearest living tank the swing can reach, not the last tank in the
  /// list. A hero behind a wall is not chosen while a tank has a clear
  /// shot. Distance cover is separate: a caster skips a non-tank who is
  /// simply farther than that tank, even when both shots are open.
  ///
  /// Away fights leave this on the older leash. That keeps a long return
  /// on the same credited kills.
  static SpatialActor? _focusHero(
    SpatialActor enemy,
    List<SpatialActor> heroes, {
    List<SpatialActor> pets = const [],
    bool casterCover = false,
    SpatialWorld? world,
  }) {
    if (enemy.forcedTargetTimer > 0 && enemy.forcedTargetId != null) {
      for (final h in heroes) {
        if (h.isAlive && h.id == enemy.forcedTargetId) return h;
      }
    }
    if (!casterCover) {
      SpatialActor? tank;
      SpatialActor? nearest;
      var bestD = double.infinity;
      for (final h in heroes) {
        if (!h.isAlive || h.vanishTimer > 0) continue;
        final d = actorDist(enemy, h);
        if (actorIsTank(h)) tank = h;
        if (d < bestD) {
          bestD = d;
          nearest = h;
        }
      }
      final leash = tank != null ? 4.0 : 2.5;
      final hero = tank != null && actorDist(enemy, tank) < bestD + leash
          ? tank
          : nearest;
      if (hero == null) return null;
      for (final p in pets) {
        if (p.hp <= 0 || p.dormant || p.vanishTimer > 0) continue;
        if (actorDist(enemy, p) + 0.2 < actorDist(enemy, hero)) return p;
      }
      return hero;
    }

    bool legal(SpatialActor h) => h.isAlive && h.vanishTimer <= 0;

    bool clearShot(SpatialActor h) {
      if (world == null) return true;
      return canShoot(world, enemy.x, enemy.y, h.x, h.y);
    }

    SpatialActor? nearestWhere(bool Function(SpatialActor h) ok) {
      SpatialActor? best;
      var bestD = double.infinity;
      for (final h in heroes) {
        if (!legal(h) || !ok(h)) continue;
        final d = actorDist(enemy, h);
        final closer = best == null || d < bestD - 0.0001;
        final tie = best != null && (d - bestD).abs() <= 0.0001;
        if (closer || (tie && h.id.compareTo(best.id) < 0)) {
          best = h;
          bestD = d;
        }
      }
      return best;
    }

    final openTank = nearestWhere((h) => actorIsTank(h) && clearShot(h));
    final anyTank = nearestWhere(actorIsTank);
    final anchor = openTank ?? anyTank;
    final ranged =
        enemy.archetype == EnemyArchetype.ranged ||
        enemy.archetype == EnemyArchetype.support;
    final SpatialActor? hero;
    if (!ranged) {
      final open = nearestWhere(clearShot);
      if (anchor != null &&
          clearShot(anchor) &&
          (open == null ||
              actorDist(enemy, anchor) < actorDist(enemy, open) + 4.0)) {
        hero = anchor;
      } else {
        hero = open ?? anchor ?? nearestWhere((h) => true);
      }
    } else {
      final tankD = anchor == null ? double.infinity : actorDist(enemy, anchor);
      final exposed = nearestWhere((h) {
        if (actorIsTank(h) || !clearShot(h)) return false;
        if (anchor != null &&
            clearShot(anchor) &&
            actorDist(enemy, h) > tankD + 1.6) {
          return false;
        }
        return true;
      });
      hero =
          exposed ??
          (anchor != null && clearShot(anchor) ? anchor : null) ??
          nearestWhere(clearShot) ??
          nearestWhere((h) => true);
    }
    if (hero == null) return null;
    for (final p in pets) {
      if (p.hp <= 0 || p.dormant || p.vanishTimer > 0) continue;
      if (!clearShot(p) && world != null) continue;
      if (actorDist(enemy, p) + 0.2 < actorDist(enemy, hero)) return p;
    }
    return hero;
  }

  static double actorDist(SpatialActor a, SpatialActor b) =>
      distPoint(a.x, a.y, b.x, b.y);

  static double distPoint(double x1, double y1, double x2, double y2) {
    final dx = x1 - x2;
    final dy = y1 - y2;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// Steering: path around walls, hold preferred range, separate from allies.
  /// Soft inertia + idle jitter so holds don't look robotic.
  /// A later hero does not finish a step on the body in front. A blocked
  /// side uses the other direction. A slide that would hide the shot stays
  /// put, so a pinched corner can still keep its caster in the room.
  static void _keepApproachGap(SpatialActor hero, SpatialWorld world) {
    if (!hero.isAlive || hero.isPet) return;
    SpatialActor? foe;
    var nearest = double.infinity;
    for (final e in world.enemies) {
      if (!e.isAlive) continue;
      final d = distPoint(hero.x, hero.y, e.x, e.y);
      if (d < nearest) {
        nearest = d;
        foe = e;
      }
    }
    final inFight = nearest <= 2.2;
    final hadShot =
        foe != null &&
        hasClearCorridor(
          world.map,
          world.openGateIds,
          hero.x.floor(),
          hero.y.floor(),
          foe.x.floor(),
          foe.y.floor(),
          tight: true,
        );
    for (final other in world.heroes) {
      if (identical(other, hero) || !other.isAlive || other.isPet) continue;
      final mine = hero.partyIndex;
      final theirs = other.partyIndex;
      if (mine == null || theirs == null || theirs >= mine) continue;
      final dx = hero.x - other.x;
      final dy = hero.y - other.y;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d >= CombatPresence.partyBodyGap - 0.02) continue;
      final need = CombatPresence.partyBodyGap - d;
      final ux = d < 0.05 ? 1.0 : dx / d;
      final uy = d < 0.05 ? 0.0 : dy / d;
      bool slide(double sx, double sy) {
        final nx = hero.x + sx;
        final ny = hero.y + sy;
        if (!world.canWalk(nx, ny)) return false;
        if (inFight &&
            hadShot &&
            foe != null &&
            !hasClearCorridor(
              world.map,
              world.openGateIds,
              nx.floor(),
              ny.floor(),
              foe.x.floor(),
              foe.y.floor(),
              tight: true,
            )) {
          return false;
        }
        hero.x = nx;
        hero.y = ny;
        return true;
      }

      if (slide(ux * need, uy * need)) continue;
      if (slide(-ux * need, -uy * need)) continue;
      if (slide(ux * need, 0) || slide(0, uy * need)) continue;
      slide(-ux * need, 0) || slide(0, -uy * need);
    }
  }

  static void _steerActor(
    SpatialActor a,
    double tx,
    double ty,
    double speed,
    SpatialWorld world, {
    required double dt,
    double holdDistance = 0,
    List<SpatialActor>? separateFrom,
    double separationRadius = 0.95,
    double separationWeight = 1.4,
  }) {
    if (speed <= 0 || dt <= 0) return;
    final dist = distPoint(a.x, a.y, tx, ty);
    if (holdDistance > 0 && dist <= holdDistance) {
      CombatPresence.applyIdlePresence(
        a,
        world,
        dt,
        separateFrom: separateFrom,
        separationRadius: separationRadius,
        separationWeight: separationWeight,
        stepBudget: speed * dt * 0.55,
      );
      CombatPresence.updateFacing(a, tx, ty, dt);
      return;
    }

    final waypoint = _nextWaypoint(
      world.map,
      world.openGateIds,
      a.x,
      a.y,
      tx,
      ty,
    );
    // No full path (closed gate / disconnected): still greedy-slide so God Hand
    // and corridor approaches make progress instead of freezing.
    final wx = waypoint?.$1 ?? tx;
    final wy = waypoint?.$2 ?? ty;
    final pathDx = wx - a.x;
    final pathDy = wy - a.y;
    var dx = pathDx;
    var dy = pathDy;

    if (separateFrom != null) {
      var sx = 0.0;
      var sy = 0.0;
      for (final o in separateFrom) {
        if (identical(o, a) || !o.isAlive) continue;
        final d = distPoint(a.x, a.y, o.x, o.y);
        if (d < 0.01 || d > separationRadius) continue;
        final push = (separationRadius - d) / separationRadius;
        sx += (a.x - o.x) / d * push;
        sy += (a.y - o.y) / d * push;
      }
      dx += sx * separationWeight;
      dy += sy * separationWeight;
    }

    final len = math.sqrt(dx * dx + dy * dy);
    if (len < 0.001) {
      CombatPresence.applyIdlePresence(
        a,
        world,
        dt,
        separateFrom: separateFrom,
        separationRadius: separationRadius,
        separationWeight: separationWeight,
        stepBudget: speed * dt * 0.4,
      );
      return;
    }
    var desiredVx = dx / len * speed;
    var desiredVy = dy / len * speed;
    if (_stepIsPinned(world, a, desiredVx, desiredVy, dt)) {
      // Ally push into a wall was cancelling the path. Walk the waypoint.
      final pLen = math.sqrt(pathDx * pathDx + pathDy * pathDy);
      if (pLen > 0.001) {
        desiredVx = pathDx / pLen * speed;
        desiredVy = pathDy / pLen * speed;
      }
      if (_stepIsPinned(world, a, desiredVx, desiredVy, dt)) {
        if (pathDx.abs() >= pathDy.abs()) {
          desiredVx = pathDx.sign * speed;
          desiredVy = 0;
        } else {
          desiredVx = 0;
          desiredVy = pathDy.sign * speed;
        }
      }
      a.vx = desiredVx;
      a.vy = desiredVy;
    }
    // Short remaining distance: ease so we don't overshoot the hold ring.
    if (dist < speed * 0.2) {
      final ease = (dist / math.max(0.05, speed * 0.2)).clamp(0.15, 1.0);
      desiredVx *= ease;
      desiredVy *= ease;
    }
    CombatPresence.applyVelocityMove(
      a,
      world,
      desiredVx: desiredVx,
      desiredVy: desiredVy,
      dt: dt,
      maxSpeed: speed,
    );
    CombatPresence.updateFacing(a, tx, ty, dt);
  }

  static void _applySeparation(
    SpatialActor a,
    SpatialWorld world,
    List<SpatialActor>? others,
    double step, {
    double radius = 0.95,
    double weight = 1.0,
  }) {
    if (others == null || step <= 0) return;
    final radiusSq = radius * radius;
    var sx = 0.0;
    var sy = 0.0;
    for (final o in others) {
      if (identical(o, a) || !o.isAlive) continue;
      final dx = a.x - o.x;
      final dy = a.y - o.y;
      final dSq = dx * dx + dy * dy;
      if (dSq > radiusSq) continue;
      // Overlapping / identical spawn: push with a fixed epsilon so actors
      // do not stay glued forever (old path skipped d < 0.01 entirely).
      if (dSq < 0.0001) {
        sx += weight;
        sy += weight * 0.37;
        continue;
      }
      final d = math.sqrt(dSq);
      final push = (radius - d) / radius;
      sx += dx / d * push * weight;
      sy += dy / d * push * weight;
    }
    final len = math.sqrt(sx * sx + sy * sy);
    if (len < 0.001) return;
    final nx = a.x + sx / len * step;
    final ny = a.y + sy / len * step;
    if (world.canWalk(nx, a.y)) a.x = nx;
    if (world.canWalk(a.x, ny)) a.y = ny;
  }

  /// Snap a world point onto the nearest walkable tile center.
  static (double, double) snapToWalkable(
    TileMap map,
    Set<int> openGateIds,
    double tx,
    double ty,
  ) {
    final tile = _nearestWalkableTile(
      map,
      openGateIds,
      tx.floor().clamp(0, map.cols - 1),
      ty.floor().clamp(0, map.rows - 1),
    );
    return (tile.$1 + 0.5, tile.$2 + 0.5);
  }

  static (int, int) _nearestWalkableTile(
    TileMap map,
    Set<int> openGateIds,
    int gx,
    int gy,
  ) {
    if (map.isWalkable(gx, gy, openGateIds: openGateIds)) return (gx, gy);
    const dirs = <(int, int)>[(1, 0), (-1, 0), (0, 1), (0, -1)];
    final q = <(int, int)>[(gx, gy)];
    final seen = <int>{_key(gx, gy, map.cols)};
    var head = 0;
    while (head < q.length) {
      final cur = q[head++];
      for (final d in dirs) {
        final nx = cur.$1 + d.$1;
        final ny = cur.$2 + d.$2;
        if (!map.inBounds(nx, ny)) continue;
        final k = _key(nx, ny, map.cols);
        if (!seen.add(k)) continue;
        if (map.isWalkable(nx, ny, openGateIds: openGateIds)) {
          return (nx, ny);
        }
        q.add((nx, ny));
      }
      if (seen.length > 64) break;
    }
    // Last resort: exit / spawn.
    final ex = map.exitPoint;
    if (map.isWalkable(ex.$1, ex.$2, openGateIds: openGateIds)) {
      return ex;
    }
    if (map.spawnPoints.isNotEmpty) return map.spawnPoints.first;
    return (gx.clamp(0, map.cols - 1), gy.clamp(0, map.rows - 1));
  }

  /// First step toward goal via BFS when walls block a straight line.
  /// Returns null when the goal is unreachable with current open gates.
  static (double, double)? _nextWaypoint(
    TileMap map,
    Set<int> openGateIds,
    double fx,
    double fy,
    double tx,
    double ty,
  ) {
    final sx = fx.floor().clamp(0, map.cols - 1);
    final sy = fy.floor().clamp(0, map.rows - 1);
    var gx = tx.floor().clamp(0, map.cols - 1);
    var gy = ty.floor().clamp(0, map.rows - 1);
    // Approach offsets can land on walls ? path to nearest walkable instead.
    final goal = _nearestWalkableTile(map, openGateIds, gx, gy);
    gx = goal.$1;
    gy = goal.$2;
    return WaypointCache.take(
      map: map,
      openGateIds: openGateIds,
      sx: sx.toInt(),
      sy: sy.toInt(),
      gx: gx.toInt(),
      gy: gy.toInt(),
      compute: () => _nextWaypointUncached(
        map,
        openGateIds,
        sx.toInt(),
        sy.toInt(),
        gx.toInt(),
        gy.toInt(),
      ),
    );
  }

  /// Tests the cached step. Same tiles and gates must not search again.
  static (double, double)? debugNextWaypoint(
    TileMap map,
    Set<int> openGateIds,
    double fx,
    double fy,
    double tx,
    double ty,
  ) => _nextWaypoint(map, openGateIds, fx, fy, tx, ty);

  static int get debugWaypointComputes => WaypointCache.computes;

  static void debugClearWaypointCache() => WaypointCache.clear();

  static (double, double)? _nextWaypointUncached(
    TileMap map,
    Set<int> openGateIds,
    int sx,
    int sy,
    int gx,
    int gy,
  ) {
    if (sx == gx && sy == gy) return (gx + 0.5, gy + 0.5);

    if (hasClearCorridor(map, openGateIds, sx, sy, gx, gy, tight: true)) {
      return (gx + 0.5, gy + 0.5);
    }

    final came = <int, int>{};
    final q = <(int, int)>[(sx, sy)];
    var head = 0;
    came[_key(sx, sy, map.cols)] = _key(sx, sy, map.cols);
    const dirs = <(int, int)>[(1, 0), (-1, 0), (0, 1), (0, -1)];
    var found = false;
    while (head < q.length) {
      final cur = q[head++];
      if (cur.$1 == gx && cur.$2 == gy) {
        found = true;
        break;
      }
      for (final d in dirs) {
        final nx = cur.$1 + d.$1;
        final ny = cur.$2 + d.$2;
        final k = _key(nx, ny, map.cols);
        if (came.containsKey(k)) continue;
        if (!map.isWalkable(nx, ny, openGateIds: openGateIds)) continue;
        came[k] = _key(cur.$1, cur.$2, map.cols);
        q.add((nx, ny));
      }
      if (came.length > map.cols * map.rows) break;
    }
    if (!found) return null;

    // Walk back one step from goal toward start; return next tile from start.
    var ck = _key(gx, gy, map.cols);
    final startKey = _key(sx, sy, map.cols);
    var guard = 0;
    while (came[ck] != startKey && came[ck] != null && guard++ < 400) {
      ck = came[ck]!;
    }
    final nextX = ck % map.cols;
    final nextY = ck ~/ map.cols;
    return (nextX + 0.5, nextY + 0.5);
  }

  static int _key(int x, int y, int cols) => y * cols + x;

  /// [tight] rejects a diagonal step unless both shoulder tiles are open.
  /// A loose line still "sees" through that corner and pins walkers on it.
  static bool hasClearCorridor(
    TileMap map,
    Set<int> openGateIds,
    int x0,
    int y0,
    int x1,
    int y1, {
    bool tight = false,
  }) {
    var x = x0;
    var y = y0;
    final dx = (x1 - x0).abs();
    final dy = (y1 - y0).abs();
    final sx = x0 < x1 ? 1 : -1;
    final sy = y0 < y1 ? 1 : -1;
    var err = dx - dy;
    var guard = 0;
    while (guard++ < 512) {
      if (!map.isWalkable(x, y, openGateIds: openGateIds)) return false;
      if (x == x1 && y == y1) return true;
      final e2 = 2 * err;
      final prevX = x;
      final prevY = y;
      var steppedX = false;
      var steppedY = false;
      if (e2 > -dy) {
        err -= dy;
        x += sx;
        steppedX = true;
      }
      if (e2 < dx) {
        err += dx;
        y += sy;
        steppedY = true;
      }
      if (!steppedX && !steppedY) return false;
      if (tight && steppedX && steppedY) {
        final shoulderX = map.isWalkable(x, prevY, openGateIds: openGateIds);
        final shoulderY = map.isWalkable(prevX, y, openGateIds: openGateIds);
        // Either wall shoulder blocks a body. Cutting it pins the walker.
        if (!shoulderX || !shoulderY) return false;
      }
    }
    return false;
  }

  /// Landing for Charge / Blink. Stops at the last tile that does not
  /// cross a wall, including a diagonal corner.
  static (double, double) clampAlongWalk(
    TileMap map,
    Set<int> openGateIds,
    double x0,
    double y0,
    double x1,
    double y1,
  ) {
    bool clear(double x, double y) {
      if (!map.isWalkableWorld(x, y, openGateIds: openGateIds)) return false;
      return hasClearCorridor(
        map,
        openGateIds,
        x0.floor(),
        y0.floor(),
        x.floor(),
        y.floor(),
        tight: true,
      );
    }

    if (clear(x1, y1)) {
      return snapToWalkable(map, openGateIds, x1, y1);
    }
    var bestX = x0;
    var bestY = y0;
    const steps = 8;
    for (var i = 1; i <= steps; i++) {
      final t = i / steps;
      final x = x0 + (x1 - x0) * t;
      final y = y0 + (y1 - y0) * t;
      if (!clear(x, y)) break;
      bestX = x;
      bestY = y;
    }
    return (bestX, bestY);
  }

  static bool _stepIsPinned(
    SpatialWorld world,
    SpatialActor a,
    double vx,
    double vy,
    double dt,
  ) {
    if (dt <= 0) return false;
    final nx = a.x + vx * dt;
    final ny = a.y + vy * dt;
    if (world.canWalk(nx, ny)) return false;
    if (world.canWalk(nx, a.y)) return false;
    if (world.canWalk(a.x, ny)) return false;
    return true;
  }

  static List<SpatialProjectile> _firePattern({
    required SpatialActor from,
    required SpatialActor to,
    required int damage,
    required ProjectilePattern pattern,
    bool forcePierce = false,
    bool isCrit = false,
    SpellBoltStyle style = SpellBoltStyle.weapon,
    String? label,
    int? labelArgb,
  }) {
    final dx = to.x - from.x;
    final dy = to.y - from.y;
    final len = math.sqrt(dx * dx + dy * dy).clamp(0.001, 999);
    final ux = dx / len;
    final uy = dy / len;
    final speed = switch (style) {
      SpellBoltStyle.fire => 6.2,
      SpellBoltStyle.holy => 8.5,
      SpellBoltStyle.frost => 7.0,
      SpellBoltStyle.arcane => 8.0,
      SpellBoltStyle.shadow => 6.8,
      SpellBoltStyle.demon => 6.4,
      SpellBoltStyle.nature => 7.2,
      SpellBoltStyle.poison => 6.9,
      SpellBoltStyle.lightning => 9.0,
      SpellBoltStyle.arrow => 11.0,
      SpellBoltStyle.weapon => 7.5,
    };
    final pierce = forcePierce || pattern == ProjectilePattern.pierce;
    final radius = switch (style) {
      SpellBoltStyle.fire => label == 'PYRO' ? 0.28 : 0.2,
      SpellBoltStyle.holy => 0.14,
      SpellBoltStyle.arcane => 0.16,
      SpellBoltStyle.frost => 0.18,
      SpellBoltStyle.shadow => 0.16,
      SpellBoltStyle.demon => 0.17,
      SpellBoltStyle.nature => 0.17,
      SpellBoltStyle.poison => 0.16,
      SpellBoltStyle.lightning => 0.13,
      SpellBoltStyle.arrow => 0.1,
      _ => 0.12,
    };

    SpatialProjectile shot(
      double angleOffset, {
      double life = 1.6,
      double delay = 0,
    }) {
      final cos = math.cos(angleOffset);
      final sin = math.sin(angleOffset);
      final vx = (ux * cos - uy * sin) * speed;
      final vy = (ux * sin + uy * cos) * speed;
      return SpatialProjectile(
        x: from.x,
        y: from.y,
        vx: vx,
        vy: vy,
        damage: damage,
        team: from.team,
        life: life + delay,
        pierce: pierce,
        hitsRemaining: pierce ? 3 : 1,
        isCrit: isCrit,
        style: style,
        label: label,
        labelArgb: labelArgb,
        radius: radius,
        delay: delay,
        onHitHealCaster: from.heroRole == HeroRole.healer,
        casterId: from.id,
      );
    }

    return switch (pattern) {
      ProjectilePattern.single || ProjectilePattern.pierce => [shot(0)],
      ProjectilePattern.spread => [shot(-0.28), shot(0), shot(0.28)],
      ProjectilePattern.arc => [
        shot(-0.45, life: 1.3),
        shot(-0.15, life: 1.4),
        shot(0.15, life: 1.4),
        shot(0.45, life: 1.3),
      ],
    };
  }

  /// WoW-style single spell bolt (Fireball, Penance tick, etc.).
  static SpatialProjectile spellBolt({
    required SpatialActor from,
    required SpatialActor to,
    required int damage,
    required SpellBoltStyle style,
    String? label,
    int? labelArgb,
    double delay = 0,
    bool isCrit = false,
  }) {
    final bolt = _firePattern(
      from: from,
      to: to,
      damage: damage,
      pattern: ProjectilePattern.single,
      isCrit: isCrit,
      style: style,
      label: label,
      labelArgb: labelArgb,
    ).first;
    bolt.delay = delay;
    return bolt;
  }

  /// Bolt between arbitrary points (chain lightning hops, etc.).
  static SpatialProjectile spellBoltBetween({
    required double x0,
    required double y0,
    required double x1,
    required double y1,
    required int damage,
    required SpellBoltStyle style,
    required SpatialTeam team,
    String? casterId,
    String? label,
    int? labelArgb,
    double delay = 0,
    bool isCrit = false,
  }) {
    final dx = x1 - x0;
    final dy = y1 - y0;
    final len = math.sqrt(dx * dx + dy * dy).clamp(0.001, 999);
    final speed = switch (style) {
      SpellBoltStyle.fire => 6.2,
      SpellBoltStyle.holy => 8.5,
      SpellBoltStyle.frost => 7.0,
      SpellBoltStyle.arcane => 8.0,
      SpellBoltStyle.shadow => 6.8,
      SpellBoltStyle.demon => 6.4,
      SpellBoltStyle.nature => 7.2,
      SpellBoltStyle.poison => 6.9,
      SpellBoltStyle.lightning => 10.5,
      SpellBoltStyle.arrow => 11.0,
      SpellBoltStyle.weapon => 7.5,
    };
    final radius = switch (style) {
      SpellBoltStyle.fire => 0.2,
      SpellBoltStyle.lightning => 0.14,
      SpellBoltStyle.arrow => 0.1,
      SpellBoltStyle.frost => 0.18,
      _ => 0.14,
    };
    return SpatialProjectile(
      x: x0,
      y: y0,
      vx: (dx / len) * speed,
      vy: (dy / len) * speed,
      damage: damage,
      team: team,
      life: 1.4 + delay,
      pierce: false,
      hitsRemaining: 1,
      isCrit: isCrit,
      style: style,
      label: label,
      labelArgb: labelArgb,
      radius: radius,
      delay: delay,
      casterId: casterId,
    );
  }

  static int burstArgbForStyle(SpellBoltStyle style) => switch (style) {
    SpellBoltStyle.fire => 0xFFFF6030,
    SpellBoltStyle.holy => 0xFFFFE080,
    SpellBoltStyle.frost => 0xFF80D0FF,
    SpellBoltStyle.arcane => 0xFFC070FF,
    SpellBoltStyle.shadow => 0xFFB060E0,
    SpellBoltStyle.demon => 0xFF70FF40,
    SpellBoltStyle.nature => 0xFF70D070,
    SpellBoltStyle.poison => 0xFF90D040,
    SpellBoltStyle.lightning => 0xFFA0E8FF,
    SpellBoltStyle.arrow => 0xFFE8D080,
    SpellBoltStyle.weapon => 0xFFFFE08A,
  };

  static void announceCast(
    SpatialWorld world,
    SpatialActor caster, {
    required String text,
    required int argb,
    bool reducedVfx = false,
    int? burstArgb,
    double burstRadius = 0.7,
    bool showText = false,
  }) {
    final tint = burstArgb ?? argb;
    if (reducedVfx) {
      // Lite and Minimal skip routine cast pops. Offline is Minimal and
      // does not paint bursts.
      return;
    }
    // Ability-name floaters clutter the stage — default to burst-only.
    if (showText) {
      spawnFloater(
        world,
        x: caster.x,
        y: caster.y - 0.55,
        text: text,
        argb: argb,
        life: 0.5,
        priority: 1,
      );
    }
    spawnBurst(
      world,
      x: caster.x,
      y: caster.y,
      argb: tint,
      radius: burstRadius,
      life: 0.28,
    );
  }
}
