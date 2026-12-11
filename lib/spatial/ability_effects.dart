import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/game_state.dart';
import '../models/class_ability.dart';
import '../models/combat_ratings.dart';
import '../models/enemy.dart';
import '../models/hero_spec.dart';
import '../models/spec_mastery.dart';
import 'spatial_combat.dart';

/// Dispatches class-kit casts for live spatial combat.
///
/// Every [HeroSpecId] runs the shared data-driven path: kit passives feed the
/// sticky `kit*Mul` fields, [contextOk] decides when a row may fire, and
/// [_resolveEffect] applies it. White-hit riders (Revenge / Shield Slam /
/// Eviscerate / Living Bomb ticks / Prayer of Mending bounce) still live in
/// [SpatialCombat] because they hang off swings, not casts.
abstract final class AbilityEffectRunner {
  static GameState? stateOut;
  static int goldOut = 0;
  static double spellcraftMul = 1.0;

  /// Last [GameState] produced by ability kills (warrior legacy / spec kits).
  static GameState takeState(GameState fallback) {
    final s = stateOut ?? fallback;
    stateOut = null;
    return s;
  }

  static int takeGold() {
    final g = goldOut;
    goldOut = 0;
    return g;
  }

  /// Pack storms stop at this many bodies so a 20-clump does not 3× Combat.
  static const int _aoeHitCap = 8;

  static bool _burningGround(AbilityId id) {
    return id == AbilityId.blizzard ||
        id == AbilityId.rainOfFire ||
        id == AbilityId.deathAndDecayBlood ||
        id == AbilityId.deathAndDecayUnholy ||
        id == AbilityId.hurricane ||
        id == AbilityId.mindSear ||
        id == AbilityId.flamestrike ||
        id == AbilityId.consecration ||
        id == AbilityId.consecrationHoly ||
        id == AbilityId.earthquake ||
        id == AbilityId.magmaTotem ||
        id == AbilityId.hellfire ||
        id == AbilityId.starfall ||
        id == AbilityId.handOfGuldan ||
        id == AbilityId.feralThrash;
  }

  static int _abilityPower(SpatialActor hero, ClassAbilityDef def) {
    if (ClassAbilityDef.inferUsesSpellPower(def)) {
      return hero.spellPower > 0 ? hero.spellPower : hero.attack;
    }
    return hero.physicalAttack > 0 ? hero.physicalAttack : hero.attack;
  }

  static int _healPower(SpatialActor hero) {
    return hero.spellPower >= hero.physicalAttack
        ? (hero.spellPower > 0 ? hero.spellPower : hero.attack)
        : (hero.physicalAttack > 0 ? hero.physicalAttack : hero.attack);
  }

  static double _castDelaySeconds(SpatialActor hero, ClassAbilityDef def) {
    if (def.castDelaySeconds <= 0) return 0;
    final haste = math.max(0.45, hero.kitHasteMul * hero.attackSpeedMul);
    return def.castDelaySeconds / haste;
  }

  /// Apply cast lockout for named casts that bypass [castDamage].
  static void applyCastDelay(SpatialActor hero, ClassAbilityDef def) {
    final delay = _castDelaySeconds(hero, def);
    if (delay <= 0) return;
    if (delay >= hero.castingTimer) {
      hero.castingDuration = delay;
    }
    hero.castingTimer = math.max(hero.castingTimer, delay);
    hero.pendingCastDef = def.id.name;
    hero.castFlash = math.max(hero.castFlash, math.min(0.35, delay));
    hero.animAbility = def.id;
  }

  /// Returns ability cast count this tick (also increments
  /// [SpatialWorld.pendingAbilityCasts] via [startAbilityCd]).
  static int tick(
    SpatialWorld world,
    SpatialActor hero,
    GameState state, {
    required double dt,
    required math.Random rng,
    required bool reducedVfx,
    required bool hasShield,
  }) {
    stateOut = state;
    goldOut = 0;
    if (!hero.isAlive) return 0;

    final before = world.pendingAbilityCasts;
    final role = hero.heroRole;
    // Saves from before specs existed only carry a role — read the kit off it.
    final specId =
        hero.heroSpecId ??
        (role == null ? null : HeroSpecs.fromGearAffinity(role));
    final focus = SpatialCombat.pickSmartFocus(hero, world);

    if (specId != null) {
      _tickSpecKit(
        world,
        hero,
        focus,
        specId,
        dt: dt,
        rng: rng,
        reducedVfx: reducedVfx,
        hasShield: hasShield,
      );
    }

    return world.pendingAbilityCasts - before;
  }

  static void _tickSpecKit(
    SpatialWorld world,
    SpatialActor hero,
    SpatialActor? focus,
    HeroSpecId specId, {
    required double dt,
    required math.Random rng,
    required bool reducedVfx,
    required bool hasShield,
  }) {
    final def = HeroSpecs.def(specId);
    // Passive resource while near combat. Healers also tick without a
    // target so the first heal is not gated on picking a focus.
    if (focus != null || def.isHealer) {
      final rate = _resourceRate(specId, def.resource);
      SpatialCombat.gainRage(hero, rate * dt);
      // Combat Rogue floods energy during Killing Spree.
      if (specId == HeroSpecId.combat && hero.killingSpreeTimer > 0) {
        SpatialCombat.gainRage(hero, 6 * dt);
      }
    }
    if (def.resource == SpecResource.mana) {
      var spiritMul = 1.0;
      if (hero.spiritRegenPaused > 0) {
        spiritMul = 0.15;
      } else if (focus != null) {
        spiritMul = 0.55;
      }
      SpatialCombat.gainRage(
        hero,
        (hero.spiritRegenBonus * spiritMul + hero.mp5RegenBonus) * dt,
      );
    }

    final unlocked = ClassKits.unlockedAtSpec(specId, hero.heroLevel);
    // Sticky kit passives — always-on multipliers matching AbilityId flavor.
    hero.kitOutMul = 1.0;
    hero.kitInMul = 1.0;
    hero.kitHealMul = 1.0;
    hero.kitHasteMul = 1.0;
    hero.kitRootBonus = 0.0;
    hero.innerFireActive = false;
    for (final d in unlocked) {
      if (d.effect != AbilityEffectKind.passive) continue;
      _applyPassive(hero, d);
    }
    if ((hero.buffTimers['favor'] ?? 0) > 0) {
      hero.kitHealMul *= 1.35;
    }

    final castable = unlocked
        .where((d) => d.runnerMayCast)
        .toList(growable: false);
    if (castable.isEmpty) return;

    final hpFrac = hero.effectiveMaxHp <= 0
        ? 0.0
        : hero.hp / hero.effectiveMaxHp;
    final low = hpFrac <= 0.35;
    final allyLow = _lowestAlly(world, hero);
    final allyFrac = allyLow == null || allyLow.effectiveMaxHp <= 0
        ? 1.0
        : allyLow.hp / allyLow.effectiveMaxHp;

    bool can(ClassAbilityDef d) {
      if (!ClassKits.isUnlocked(d.id, hero.heroLevel)) return false;
      if (d.requiresShield && !hasShield) return false;
      if (hero.castingTimer > 0) return false;
      if (SpatialCombat.abilityCdLeft(hero, d.id) > 0) return false;
      final freePyro = d.id == AbilityId.pyroblast && hero.hotStreakReady;
      if (!freePyro && hero.rage + 0.001 < d.resourceCost) return false;
      return true;
    }

    final nearby = SpatialCombat.countNearbyEnemies(hero, world);
    final aroundFocus = focus == null
        ? 0
        : SpatialCombat.countNearbyEnemies(focus, world);
    // Disc hits can see a clump the 3.2 bubble misses. Signature choice keeps
    // the bubble, so a ground spell does not steal the turn from a nuke.
    final aimedHits =
        AoeAim.bestDisc(
          world: world,
          hero: hero,
          focus: focus,
          radius: 2.8,
        )?.hits ??
        0;
    final pack = math.max(nearby, aroundFocus);
    final fightPack = math.max(pack, aimedHits);
    final focusHpFrac = focus == null || focus.maxHp <= 0
        ? 1.0
        : focus.hp / focus.maxHp;
    final focusElite =
        focus != null &&
        (focus.role == EnemyRole.boss || focus.role == EnemyRole.elite);

    bool contextOk(ClassAbilityDef d) {
      final g = d.gate;
      final dist = focus == null ? 999.0 : SpatialCombat.actorDist(hero, focus);

      if (g.requireFocus && (focus == null || focus.hp <= 0 || focus.dormant)) {
        return false;
      }
      if (g.notQueued && hero.queuedShieldSlam) return false;
      if (g.casterHpMax != null && hpFrac > g.casterHpMax!) return false;
      if (g.comboMin > 0 && hero.comboPoints < g.comboMin) return false;
      if (g.arcaneChargesMin > 0 && hero.arcaneCharges < g.arcaneChargesMin) {
        return false;
      }
      if (g.sliceAndDiceMin > 0 && hero.sliceAndDiceTimer < g.sliceAndDiceMin) {
        return false;
      }
      if (g.focusRootMax != null &&
          (focus == null || focus.rootTimer >= g.focusRootMax!)) {
        return false;
      }
      if (g.hotStreakOnly && !hero.hotStreakReady) return false;
      if (g.hotStreakBlocks &&
          hero.hotStreakReady &&
          KitNamedCasts.pyroblastReady(hero)) {
        return false;
      }

      var maxR = g.maxRange ?? 0.0;
      if (g.maxRangePad != null) {
        maxR = hero.attackRange + g.maxRangePad!;
      }
      if (g.maxRangeMul != null) {
        maxR = (hero.preferredRange ?? 3) * g.maxRangeMul!;
      }
      if (maxR > 0 && dist > maxR) return false;

      var minR = g.minRange ?? 0.0;
      if (g.minRangeMul != null) {
        minR = hero.attackRange * g.minRangeMul!;
      }
      if (minR > 0 && dist < minR) return false;

      if (g.needClearCorridor) {
        if (focus == null) return false;
        if (!SpatialCombat.hasClearCorridor(
          world.map,
          world.openGateIds,
          hero.x.floor(),
          hero.y.floor(),
          focus.x.floor(),
          focus.y.floor(),
        )) {
          return false;
        }
      }
      if (g.nearPackLeader) {
        final leader = KitNamedCasts.packLeader(world, hero);
        final nearPack =
            leader == null || SpatialCombat.actorDist(hero, leader) < 2.5;
        if (!nearPack) return false;
      }

      if (g.peelRange != null) {
        final scan = g.peelScanRange;
        final near = [
          for (final e in world.enemies)
            if (e.hp > 0 &&
                !e.dormant &&
                SpatialCombat.actorDist(hero, e) <= scan)
              e,
        ];
        final peel = near.any(
          (e) => SpatialCombat.actorDist(hero, e) <= g.peelRange!,
        );
        final need = g.packMin > 0 ? g.packMin : 2;
        if (near.length < need && !peel) return false;
      } else if (g.anyCombatWindow) {
        final packOk =
            pack >= math.max(g.packMin, 2) || (pack == 1 && focusElite);
        final execOk =
            g.executeHpFrac != null && focusHpFrac <= g.executeHpFrac!;
        if (!packOk && !execOk && !focusElite) return false;
      } else if (g.packMin > 0) {
        if (fightPack < g.packMin &&
            !(g.packMin <= 2 && fightPack == 1 && focusElite)) {
          return false;
        }
      } else if (d.effect == AbilityEffectKind.aoe) {
        if (fightPack < 2 && !(fightPack == 1 && focusElite)) return false;
      }

      // Ground, rain, and self-novas wait until the spell would actually hit.
      // anyCombatWindow already allows a wounded or elite single target.
      if (d.effect == AbilityEffectKind.aoe &&
          !g.anyCombatWindow &&
          !_aoeWouldLand(world, hero, focus, d, focusElite: focusElite)) {
        return false;
      }

      if (g.executeHpFrac != null &&
          !g.anyCombatWindow &&
          focusHpFrac > g.executeHpFrac!) {
        return false;
      }

      final hold =
          g.holdLongCdOnTrash ??
          (d.tier == AbilityCastTier.signature && d.cooldown >= 30);
      // A ground or rain signature cares about the clump, not the caster's feet.
      final holdCount =
          d.effect == AbilityEffectKind.aoe &&
              (_shapeOf(d) == AbilityAoeShape.ground ||
                  _shapeOf(d) == AbilityAoeShape.rain)
          ? fightPack
          : nearby;
      if (hold && !focusElite && holdCount < 3 && focusHpFrac > 0.4) {
        return false;
      }

      if (g.maintainDot &&
          focus != null &&
          focus.bleedTimer > 3.5 &&
          focus.bleedAbilityId == d.id.name) {
        // Pack dumps still recast Howling / Blood Boil; ST keeps the refresh skip.
        if (fightPack < 3 || d.effect != AbilityEffectKind.aoe) {
          return false;
        }
      }
      if (g.skipIfBleedAbove != null &&
          focus != null &&
          focus.bleedTimer > g.skipIfBleedAbove!) {
        return false;
      }
      if (g.skipIfBeaconAbove != null &&
          hero.beaconTimer > g.skipIfBeaconAbove!) {
        return false;
      }
      if (g.sunderRefresh &&
          focus != null &&
          focus.sunderStacks >= 5 &&
          focus.sunderTimer >= 4) {
        return false;
      }
      if (g.livingBombRefresh && focus != null && focus.livingBombTimer >= 2) {
        return false;
      }
      if (g.sliceAndDiceRefresh && hero.sliceAndDiceTimer >= 2) {
        return false;
      }
      if (g.fortitudeRefresh &&
          !world.heroes.any((h) => h.isAlive && h.fortitudeTimer < 2)) {
        return false;
      }
      if (g.atkShoutRefresh && (hero.buffTimers['atkShout'] ?? 0) >= 2) {
        return false;
      }
      if (g.nearbyRadius != null) {
        final r = g.nearbyRadius!;
        if (!world.enemies.any(
          (e) =>
              e.hp > 0 && !e.dormant && SpatialCombat.actorDist(hero, e) <= r,
        )) {
          return false;
        }
      }
      if (g.needsPomTarget && KitNamedCasts.pomTarget(world) == null) {
        return false;
      }
      if (g.needsPiTarget) {
        if (!KitNamedCasts.partyStable(world) ||
            KitNamedCasts.powerInfusionTarget(world) == null) {
          return false;
        }
      }
      if (g.needsPainTarget &&
          KitNamedCasts.painSuppressionTarget(world) == null) {
        return false;
      }
      if (g.needsPenance) {
        final heal = KitNamedCasts.penanceHealTarget(world) != null;
        final burn =
            focus != null &&
            focus.hp > 0 &&
            SpatialCombat.actorDist(hero, focus) <= hero.attackRange + 1.5;
        if (!heal && !burn) return false;
      }
      return true;
    }

    bool tryCast(ClassAbilityDef d) {
      if (!can(d) || !contextOk(d)) return false;
      return _resolveEffect(
        world,
        hero,
        focus,
        d,
        rng: rng,
        reducedVfx: reducedVfx,
      );
    }

    // 1) Emergencies when self or ally is critically low.
    if (low || allyFrac <= 0.32) {
      for (final d in castable) {
        if (d.tier != AbilityCastTier.emergency) continue;
        if (d.effect == AbilityEffectKind.emergencyHeal ||
            d.effect == AbilityEffectKind.heal ||
            d.effect == AbilityEffectKind.absorb ||
            d.effect == AbilityEffectKind.emergencyDefend) {
          if (tryCast(d)) break;
        }
      }
    }

    // 1.5) Kit tanks: hard-taunt before signature/filler DPS.
    if (actorIsTank(hero) && focus != null) {
      for (final d in castable) {
        if (d.effect != AbilityEffectKind.taunt) continue;
        if (tryCast(d)) break;
      }
    }

    // 2) Signature when fighting — prefer the priciest ready signature so
    // big spenders beat cheap utility buffs when both are up.
    if (focus != null) {
      final sigs = <ClassAbilityDef>[
        for (final d in castable)
          if (d.tier == AbilityCastTier.signature &&
              d.effect != AbilityEffectKind.taunt &&
              can(d) &&
              contextOk(d))
            d,
      ];
      sigs.sort((a, b) {
        final byCost = b.resourceCost.compareTo(a.resourceCost);
        if (byCost != 0) return byCost;
        return b.coeff.compareTo(a.coeff);
      });
      for (final d in sigs) {
        // Packs: let AoE fillers play instead of ST nukes (Chaos Bolt, Aimed).
        if (pack >= 3 &&
            d.effect == AbilityEffectKind.damage &&
            d.gate.executeHpFrac == null) {
          continue;
        }
        if (tryCast(d)) break;
      }
    }

    // 3) One filler — prefer highest-cost ready ability so cheap openers
    // don't starve the rest of the kit (Arms Overpower, Steady Shot, etc.).
    if (focus != null || def.isHealer) {
      final fillers = <ClassAbilityDef>[
        for (final d in castable)
          if (d.tier == AbilityCastTier.filler &&
              d.effect != AbilityEffectKind.taunt &&
              can(d) &&
              contextOk(d))
            d,
      ];
      fillers.sort((a, b) {
        // Positioning first: their gates already say "you are out of place",
        // so they must not lose the single filler slot to a big spender.
        final aMove = _isPositioningAbility(a);
        final bMove = _isPositioningAbility(b);
        if (aMove != bMove) return aMove ? -1 : 1;
        // Healers: prefer party/ST heals over enemy AoE when someone is hurt.
        if (def.isHealer && _partyNeedsHeal(world)) {
          final aHeal =
              a.effect == AbilityEffectKind.heal ||
              a.effect == AbilityEffectKind.absorb;
          final bHeal =
              b.effect == AbilityEffectKind.heal ||
              b.effect == AbilityEffectKind.absorb;
          if (aHeal != bHeal) return aHeal ? -1 : 1;
        }
        // DoT maintain on ST. Packs dump AoE instead of refreshing one DoT.
        if (fightPack < 3 && focus != null && focus.bleedTimer < 2.0) {
          final aDot = a.gate.maintainDot;
          final bDot = b.gate.maintainDot;
          if (aDot != bDot) return aDot ? -1 : 1;
        }
        // Prefer AoE in packs, ST otherwise — before combo dumps / ST builders.
        final aAoe = a.effect == AbilityEffectKind.aoe;
        final bAoe = b.effect == AbilityEffectKind.aoe;
        if (fightPack >= 2 && aAoe != bAoe) return aAoe ? -1 : 1;
        if (fightPack < 2 && aAoe != bAoe) return aAoe ? 1 : -1;
        // Arcane: packs dump Explosion; ST builds Blast, then Missiles.
        if (hero.heroSpecId == HeroSpecId.arcane) {
          if (fightPack >= 2) {
            final aAe = a.id == AbilityId.arcaneExplosion;
            final bAe = b.id == AbilityId.arcaneExplosion;
            if (aAe != bAe) return aAe ? -1 : 1;
          } else if (hero.arcaneCharges >= 3) {
            final aDump = a.id == AbilityId.arcaneMissiles;
            final bDump = b.id == AbilityId.arcaneMissiles;
            if (aDump != bDump) return aDump ? -1 : 1;
          } else {
            final aBuild = a.id == AbilityId.arcaneBlast;
            final bBuild = b.id == AbilityId.arcaneBlast;
            if (aBuild != bBuild) return aBuild ? -1 : 1;
          }
        }
        // Frost: dump Blizzard/Cone in packs instead of locking into Frostbolt.
        if (hero.heroSpecId == HeroSpecId.frostMage && fightPack >= 2) {
          final aPack =
              a.id == AbilityId.blizzard || a.id == AbilityId.coneOfCold;
          final bPack =
              b.id == AbilityId.blizzard || b.id == AbilityId.coneOfCold;
          if (aPack != bPack) return aPack ? -1 : 1;
        }
        // Destruction: Rain / Shadowfury instead of Incinerate in packs.
        if (hero.heroSpecId == HeroSpecId.destruction && fightPack >= 2) {
          final aPack =
              a.id == AbilityId.rainOfFire || a.id == AbilityId.shadowfury;
          final bPack =
              b.id == AbilityId.rainOfFire || b.id == AbilityId.shadowfury;
          if (aPack != bPack) return aPack ? -1 : 1;
        }
        // Assassin / Feral finishers are ST — packs already picked AoE above.
        if (fightPack < 2 &&
            hero.heroSpecId == HeroSpecId.assassination &&
            hero.comboPoints >= 4) {
          final aEnv = a.id == AbilityId.envenom;
          final bEnv = b.id == AbilityId.envenom;
          if (aEnv != bEnv) return aEnv ? -1 : 1;
        }
        if (fightPack < 2 &&
            hero.heroSpecId == HeroSpecId.feral &&
            hero.comboPoints >= 3) {
          final aBite = a.id == AbilityId.ferociousBite;
          final bBite = b.id == AbilityId.ferociousBite;
          if (aBite != bBite) return aBite ? -1 : 1;
        }
        final byCost = b.resourceCost.compareTo(a.resourceCost);
        if (byCost != 0) return byCost;
        final byCoeff = b.coeff.compareTo(a.coeff);
        if (byCoeff != 0) return byCoeff;
        return b.unlockLevel.compareTo(a.unlockLevel);
      });
      for (final d in fillers) {
        if (tryCast(d)) break;
      }
    }
  }

  /// Resource per second while a focus is up. The four kits that used to run
  /// dedicated tickers keep their old rates so pacing did not shift on migrate.
  static double _resourceRate(HeroSpecId specId, SpecResource resource) {
    switch (specId) {
      case HeroSpecId.protection:
        return 6.0;
      case HeroSpecId.discipline:
        return 7.0;
      case HeroSpecId.fire:
        return 8.0;
      case HeroSpecId.combat:
        return 11.0;
      default:
        // Rage/mana bumped so mid-kit spenders can fire between openers.
        return switch (resource) {
          SpecResource.rage => 8.0,
          SpecResource.mana => 9.0,
          SpecResource.energy => 11.0,
          SpecResource.runic => 9.0,
        };
    }
  }

  static AbilityAoeShape _shapeOf(ClassAbilityDef def) {
    return def.aoeShape ??
        (def.vfx?.groundDisc == true
            ? AbilityAoeShape.ground
            : AbilityAoeShape.nova);
  }

  /// Same radii the cast uses, so the gate and the landing agree.
  static double _impactRadius(SpatialActor hero, ClassAbilityDef def) {
    final style = SpatialCombat.boltStyleForAbility(hero, def: def);
    return switch (_shapeOf(def)) {
      AbilityAoeShape.rain => style == SpellBoltStyle.lightning ? 3.2 : 2.9,
      AbilityAoeShape.ground =>
        def.vfx?.groundRadius ??
            (style == SpellBoltStyle.lightning ? 3.0 : 2.7),
      AbilityAoeShape.nova => style == SpellBoltStyle.lightning ? 3.0 : 2.6,
      AbilityAoeShape.fan || AbilityAoeShape.chain => 2.8,
    };
  }

  static bool _aoeWouldLand(
    SpatialWorld world,
    SpatialActor hero,
    SpatialActor? focus,
    ClassAbilityDef def, {
    required bool focusElite,
  }) {
    final shape = _shapeOf(def);
    final radius = _impactRadius(hero, def);
    final need = math.max(def.gate.packMin, 2);
    switch (shape) {
      case AbilityAoeShape.nova:
        final hits = AoeAim.novaHits(world, hero, radius);
        if (hits >= need) return true;
        return focusElite && hits >= 1;
      case AbilityAoeShape.ground:
      case AbilityAoeShape.rain:
        final hits =
            AoeAim.bestDisc(
              world: world,
              hero: hero,
              focus: focus,
              radius: radius,
            )?.hits ??
            0;
        if (hits >= need) return true;
        return focusElite && hits >= 1 && def.gate.packMin <= 2;
      case AbilityAoeShape.fan:
      case AbilityAoeShape.chain:
        return true;
    }
  }

  /// Gap-closers / kites whose gate already means "you are out of position".
  static bool _isPositioningAbility(ClassAbilityDef d) => switch (d.id) {
    AbilityId.charge || AbilityId.blink || AbilityId.sprint => true,
    _ => false,
  };

  static bool _isStackingDot(ClassAbilityDef d) => switch (d.id) {
    AbilityId.corruption ||
    AbilityId.unstableAffliction ||
    AbilityId.curseOfAgony ||
    AbilityId.shadowWordPain ||
    AbilityId.vampiricTouch ||
    AbilityId.devouringPlague ||
    AbilityId.bloodBoil ||
    AbilityId.bloodBoilUnholy ||
    AbilityId.howlingBlast ||
    AbilityId.scourgeStrike ||
    AbilityId.heartStrike => true,
    _ => false,
  };

  /// Applies always-on kit passive bonuses from [ability] data fields.
  /// Magnitudes are mild so stacking with GameState auras stays sane.
  static void _applyPassive(SpatialActor hero, ClassAbilityDef ability) {
    hero.kitOutMul *= ability.passiveOutMul;
    hero.kitInMul *= ability.passiveInMul;
    hero.kitHealMul *= ability.passiveHealMul;
    hero.kitHasteMul *= ability.passiveHasteMul;
    hero.kitRootBonus += ability.passiveRootBonus;
    if (ability.innerFire) {
      hero.innerFireActive = true;
    }
  }

  /// Temp-pet summons from [ClassAbilityDef.summonCount] data.
  static bool _resolveSummon(
    SpatialWorld world,
    SpatialActor hero,
    SpatialActor? focus,
    ClassAbilityDef def, {
    required math.Random rng,
    required bool reducedVfx,
  }) {
    spendAndCd(world, hero, def);
    SpatialCombat.spawnTempPets(
      world,
      owner: hero,
      count: def.summonCount,
      duration: def.summonDuration,
      atkScale: def.summonAtkScale,
      namePrefix: def.summonName,
      idPrefix: def.summonIdPrefix,
    );
    if (def.summonHasteSeconds > 0) {
      hero.powerInfusionTimer = math.max(
        hero.powerInfusionTimer,
        def.summonHasteSeconds,
      );
    }
    if (def.effect == AbilityEffectKind.aoe) {
      castAoe(world, hero, focus, def, rng, reducedVfx: reducedVfx);
      return true;
    }
    final argb = SpatialCombat.burstArgbForStyle(
      SpatialCombat.boltStyleForAbility(hero, def: def),
    );
    announce(world, hero, def.shortLabel, argb, reducedVfx);
    if (!reducedVfx) {
      SpatialCombat.spawnRing(
        world,
        x: hero.x,
        y: hero.y,
        argb: argb,
        radius: 1.0,
        life: 0.45,
      );
    }
    return true;
  }

  static bool _resolveEffect(
    SpatialWorld world,
    SpatialActor hero,
    SpatialActor? focus,
    ClassAbilityDef def, {
    required math.Random rng,
    required bool reducedVfx,
  }) {
    if (def.summonCount > 0) {
      return _resolveSummon(
        world,
        hero,
        focus,
        def,
        rng: rng,
        reducedVfx: reducedVfx,
      );
    }
    if (def.customId != AbilityCustomId.none) {
      return KitNamedCasts.run(
        world,
        hero,
        focus,
        def,
        rng: rng,
        reducedVfx: reducedVfx,
      );
    }

    switch (def.effect) {
      case AbilityEffectKind.passive:
        return false;
      case AbilityEffectKind.damage:
        if (focus == null || focus.hp <= 0) return false;
        if (def.gate.maxRange != null &&
            SpatialCombat.actorDist(hero, focus) > def.gate.maxRange!) {
          return false;
        }
        spendAndCd(world, hero, def);
        castDamage(world, hero, focus, def, rng, reducedVfx: reducedVfx);
        if (def.id == AbilityId.bloodthirst) {
          SpatialCombat.gainRage(hero, 10);
        }
        return true;
      case AbilityEffectKind.aoe:
        spendAndCd(world, hero, def);
        castAoe(world, hero, focus, def, rng, reducedVfx: reducedVfx);
        return true;
      case AbilityEffectKind.heal:
        // Blood Rune Tap / Guardian FR are self-sustain, not party triage.
        if (def.id == AbilityId.runeTap) {
          if (!_allyNeedsHeal(hero)) return false;
          spendAndCd(world, hero, def);
          final dumped = hero.rage;
          hero.rage = 0;
          _healLowest(
            world,
            hero,
            hero,
            def.coeff * (1 + dumped / 45),
            def.shortLabel,
            healCritRng(world, hero),
          );
          return true;
        }
        if (def.id == AbilityId.frenziedRegen) {
          if (!_allyNeedsHeal(hero)) return false;
          spendAndCd(world, hero, def);
          _castHeal(world, hero, hero, def, reducedVfx: reducedVfx);
          return true;
        }
        // Holy Shock: heal if someone is hurt, otherwise smite the focus.
        if (def.id == AbilityId.holyShock) {
          if (_partyNeedsHeal(world)) {
            final ally = _lowestAlly(world, hero);
            if (ally == null) return false;
            spendAndCd(world, hero, def);
            _castHeal(world, hero, ally, def, reducedVfx: reducedVfx);
            return true;
          }
          if (focus == null || focus.hp <= 0) return false;
          spendAndCd(world, hero, def);
          castDamage(world, hero, focus, def, rng, reducedVfx: reducedVfx);
          return true;
        }
        if (_isPartyHeal(def)) {
          if (!_partyNeedsHeal(world)) return false;
          spendAndCd(world, hero, def);
          _castPartyHeal(world, hero, def, reducedVfx: reducedVfx);
          return true;
        }
        final ally = _lowestAlly(world, hero);
        if (ally == null) return false;
        // Skip overheal when nobody is meaningfully hurt (Disc-style triage).
        if (!_allyNeedsHeal(ally)) return false;
        spendAndCd(world, hero, def);
        _castHeal(world, hero, ally, def, reducedVfx: reducedVfx);
        return true;
      case AbilityEffectKind.emergencyHeal:
        if (_isPartyHeal(def)) {
          spendAndCd(world, hero, def);
          _castPartyHeal(world, hero, def, reducedVfx: reducedVfx);
          CombatPresence.onEmergencyHeal(world, hero, reducedVfx: reducedVfx);
          return true;
        }
        final ally = def.id == AbilityId.desperatePrayer
            ? hero
            : _lowestAlly(world, hero);
        if (ally == null) return false;
        spendAndCd(world, hero, def);
        _castHeal(world, hero, ally, def, reducedVfx: reducedVfx);
        CombatPresence.onEmergencyHeal(world, hero, reducedVfx: reducedVfx);
        return true;
      case AbilityEffectKind.absorb:
        // Unholy AMS / Blood Bone Shield are self shells — not party bubbles.
        final ally =
            def.id == AbilityId.antiMagicShell || def.id == AbilityId.boneShield
            ? hero
            : _lowestAlly(world, hero);
        if (ally == null) return false;
        if (!_allyNeedsAbsorb(ally)) return false;
        spendAndCd(world, hero, def);
        _castAbsorb(world, hero, ally, def, reducedVfx: reducedVfx);
        return true;
      case AbilityEffectKind.selfBuff:
        if (def.id == AbilityId.beaconOfLight) {
          final mark = _beaconMarkTarget(world, hero);
          hero.beaconTargetId = mark.id;
          hero.beaconTimer = 18;
          spendAndCd(world, hero, def);
          announce(world, hero, def.shortLabel, 0xFFFFF0A8, reducedVfx);
          if (world.spawnPersistentVfx) {
            SpatialCombat.spawnRing(
              world,
              x: mark.x,
              y: mark.y,
              argb: 0xFFFFF0A8,
              radius: 0.9,
              life: 0.4,
            );
          }
          return true;
        }
        spendAndCd(world, hero, def);
        if ((def.id == AbilityId.shadowstep ||
                def.id == AbilityId.demonCharge) &&
            focus != null &&
            focus.hp > 0) {
          final dx = focus.x - hero.x;
          final dy = focus.y - hero.y;
          final len = math.sqrt(dx * dx + dy * dy);
          if (len > 0.2) {
            final stop = math.max(0.7, hero.attackRange * 0.8);
            final fromX = hero.x;
            final fromY = hero.y;
            final snapped = SpatialCombat.clampAlongWalk(
              world.map,
              world.openGateIds,
              hero.x,
              hero.y,
              focus.x - (dx / len) * stop,
              focus.y - (dy / len) * stop,
            );
            hero.x = snapped.$1;
            hero.y = snapped.$2;
            hero.beginPictureRush(fromX, fromY);
          }
        }
        final buffStyle = SpatialCombat.boltStyleForAbility(hero, def: def);
        final buffTint =
            def.vfx?.castArgb ?? SpatialCombat.burstArgbForStyle(buffStyle);
        _selfBuff(hero, def);
        announce(world, hero, def.shortLabel, buffTint, reducedVfx);
        if (!reducedVfx && def.vfx != null) {
          SpellVfx.spawnCast(
            world,
            hero: hero,
            style: buffStyle,
            id: def.id,
            radius: 0.85,
          );
        }
        if (world.spawnPersistentVfx) {
          SpatialCombat.spawnRing(
            world,
            x: hero.x,
            y: hero.y,
            argb: buffTint,
            radius: 0.85,
            life: 0.35,
          );
        }
        if (!reducedVfx &&
            (def.id == AbilityId.holyShield || def.id == AbilityId.zealotry)) {
          _spawnAbilityCastGlint(world, hero, def, reducedVfx);
        }
        return true;
      case AbilityEffectKind.root:
        if (def.id == AbilityId.slow) {
          if (focus == null || focus.hp <= 0) return false;
          spendAndCd(world, hero, def);
          focus.attackSlowTimer = math.max(
            focus.attackSlowTimer,
            4.0 + hero.kitRootBonus,
          );
          hero.attackFlash = 0.12;
          announce(world, hero, def.shortLabel, 0xFFB090FF, reducedVfx);
          if (!reducedVfx) {
            SpatialCombat.spawnRing(
              world,
              x: focus.x,
              y: focus.y,
              argb: 0xAAB090FF,
              radius: 0.7,
              life: 0.4,
            );
          }
          return true;
        }
        if (def.id == AbilityId.frostNovaMage ||
            def.id == AbilityId.psychicScream ||
            def.id == AbilityId.hungeringCold) {
          final nearby = [
            for (final e in world.enemies)
              if (e.hp > 0 &&
                  !e.dormant &&
                  SpatialCombat.actorDist(hero, e) <= 2.5)
                e,
          ];
          if (nearby.isEmpty) return false;
          spendAndCd(world, hero, def);
          final rootDur = 2.4 + hero.kitRootBonus;
          final freeze =
              def.id == AbilityId.frostNovaMage ||
              def.id == AbilityId.hungeringCold;
          for (final e in nearby) {
            if (freeze) {
              applyEnemyStun(e, rootDur);
            } else {
              applyEnemyRoot(e, rootDur);
              e.attackSlowTimer = math.max(e.attackSlowTimer, 3.0);
            }
          }
          hero.attackFlash = 0.14;
          announce(world, hero, def.shortLabel, 0xFF80D0FF, reducedVfx);
          if (!reducedVfx) {
            SpatialCombat.spawnRing(
              world,
              x: hero.x,
              y: hero.y,
              argb: 0xFF60C0FF,
              radius: 1.6,
              life: 0.45,
            );
          }
          return true;
        }
        if (focus == null || focus.hp <= 0) return false;
        spendAndCd(world, hero, def);
        _castRoot(world, hero, focus, def, reducedVfx: reducedVfx);
        return true;
      case AbilityEffectKind.grantResource:
        spendAndCd(world, hero, def);
        if (def.id == AbilityId.premeditation) {
          final gain = def.coeff > 0 ? def.coeff.round() : 2;
          hero.comboPoints = math.min(5, hero.comboPoints + gain);
          announce(world, hero, def.shortLabel, 0xFFE0C040, reducedVfx);
          return true;
        }
        final grant = def.coeff > 0 ? def.coeff : 20.0;
        SpatialCombat.gainRage(hero, grant);
        if (def.id == AbilityId.tigersFury) {
          hero.powerInfusionTimer = math.max(hero.powerInfusionTimer, 6);
          hero.buffTimers['buff'] = 6;
        }
        announce(world, hero, def.shortLabel, 0xFFE0C040, reducedVfx);
        return true;
      case AbilityEffectKind.emergencyDefend:
        spendAndCd(world, hero, def);
        if (def.id == AbilityId.cloakOfShadows) {
          hero.rootTimer = 0;
          hero.stunTimer = 0;
          hero.attackSlowTimer = 0;
          hero.bleedTimer = 0;
          hero.shieldWallTimer = math.max(hero.shieldWallTimer, 3.5);
          announce(
            world,
            hero,
            def.shortLabel,
            0xFFB8D4FF,
            reducedVfx,
            important: true,
          );
          return true;
        }
        if (def.id == AbilityId.deterrence || def.id == AbilityId.soulburn) {
          _castAbsorb(world, hero, hero, def, reducedVfx: reducedVfx);
          return true;
        }
        // Preparation: reset other kit CDs (Prep stays on CD).
        if (def.id == AbilityId.preparation) {
          final spec = hero.heroSpecId;
          if (spec != null) {
            final kitKeys = {
              for (final d in ClassKits.forSpec(spec)) d.id.name,
            };
            hero.abilityCd.removeWhere(
              (k, _) => k != AbilityId.preparation.name && kitKeys.contains(k),
            );
          } else {
            hero.abilityCd.removeWhere(
              (k, _) => k != AbilityId.preparation.name,
            );
          }
          hero.powerInfusionTimer = math.max(hero.powerInfusionTimer, 4.0);
          announce(
            world,
            hero,
            def.shortLabel,
            0xFFB8D4FF,
            reducedVfx,
            important: true,
          );
          if (!reducedVfx) {
            SpatialCombat.spawnRing(
              world,
              x: hero.x,
              y: hero.y,
              argb: 0xFF90A0C0,
              radius: 1.05,
              life: 0.4,
            );
          }
          return true;
        }
        // Guardian Spirit: panic bubble + DR on the lowest ally.
        if (def.id == AbilityId.guardianSpirit) {
          final ally = _lowestAlly(world, hero) ?? hero;
          final amount = math.max(
            12,
            (hero.attack * def.coeff * hero.kitHealMul).round(),
          );
          ally.absorbShield += amount;
          ally.shieldWallTimer = math.max(ally.shieldWallTimer, 4.0);
          ally.buffTimers['shield'] = 4.0;
          announce(
            world,
            hero,
            def.shortLabel,
            0xFFFFD090,
            reducedVfx,
            important: true,
          );
          if (!reducedVfx) {
            SpatialCombat.spawnRing(
              world,
              x: ally.x,
              y: ally.y,
              argb: 0xAAFFE090,
              radius: 1.0,
              life: 0.5,
            );
          }
          return true;
        }
        // Feign Death: drop aggro + brief untargetable (Vanish pattern).
        if (def.id == AbilityId.feignDeath) {
          hero.vanishTimer = math.max(hero.vanishTimer, 2.2);
          hero.shieldWallTimer = math.max(hero.shieldWallTimer, 1.5);
          for (final e in world.enemies) {
            final wasOnHunter = e.forcedTargetId == hero.id;
            if (wasOnHunter) {
              e.forcedTargetId = null;
              e.forcedTargetTimer = 0;
            }
            if (wasOnHunter || SpatialCombat.actorDist(hero, e) < 3.2) {
              e.fireCooldown = math.max(e.fireCooldown, 1.2);
            }
          }
          announce(
            world,
            hero,
            def.shortLabel,
            0xFFB8D4FF,
            reducedVfx,
            important: true,
          );
          if (!reducedVfx) {
            SpatialCombat.spawnRing(
              world,
              x: hero.x,
              y: hero.y,
              argb: 0xFF90A0B0,
              radius: 1.0,
              life: 0.35,
            );
          }
          return true;
        }
        // Disengage: kite speed + short DR (not a full tank wall).
        if (def.id == AbilityId.disengage) {
          hero.sprintTimer = math.max(hero.sprintTimer, 3.5);
          hero.shieldWallTimer = math.max(hero.shieldWallTimer, 2.0);
          hero.powerInfusionTimer = math.max(hero.powerInfusionTimer, 3.0);
          final foe = (focus != null && focus.hp > 0) ? focus : null;
          if (foe != null) {
            final awayX = hero.x - foe.x;
            final awayY = hero.y - foe.y;
            final away = math.sqrt(awayX * awayX + awayY * awayY);
            if (away > 0.1) {
              final fromX = hero.x;
              final fromY = hero.y;
              final snapped = SpatialCombat.clampAlongWalk(
                world.map,
                world.openGateIds,
                hero.x,
                hero.y,
                hero.x + (awayX / away) * 2.4,
                hero.y + (awayY / away) * 2.4,
              );
              hero.x = snapped.$1;
              hero.y = snapped.$2;
              hero.beginPictureRush(fromX, fromY);
            }
          }
          announce(
            world,
            hero,
            def.shortLabel,
            0xFFB8D4FF,
            reducedVfx,
            important: true,
          );
          if (!reducedVfx) {
            SpatialCombat.spawnRing(
              world,
              x: hero.x,
              y: hero.y,
              argb: 0xFF70C090,
              radius: 1.1,
              life: 0.35,
            );
          }
          return true;
        }
        // Text on the button is the contract. These are not a generic wall.
        if (def.id == AbilityId.dispersion) {
          spendAndCd(world, hero, def);
          hero.shieldWallTimer = math.max(hero.shieldWallTimer, 3.5);
          SpatialCombat.gainRage(hero, 30);
          announce(
            world,
            hero,
            def.shortLabel,
            0xFFB060E0,
            reducedVfx,
            important: true,
          );
          return true;
        }
        if (def.id == AbilityId.divineShield) {
          spendAndCd(world, hero, def);
          hero.iceBlockTimer = math.max(hero.iceBlockTimer, 4.0);
          final tint =
              def.vfx?.castArgb ?? SpatialCombat.burstArgbForStyle(
                SpatialCombat.boltStyleForAbility(hero, def: def),
              );
          announce(
            world,
            hero,
            def.shortLabel,
            tint,
            reducedVfx,
            important: true,
          );
          _spawnAbilityCastGlint(world, hero, def, reducedVfx, radius: 1.05);
          return true;
        }
        if (def.id == AbilityId.armsRally) {
          spendAndCd(world, hero, def);
          for (final ally in world.heroes) {
            if (!ally.isAlive || ally.isPet) continue;
            _absorbLowest(world, hero, ally, def.coeff, def.shortLabel);
          }
          final style = SpatialCombat.boltStyleForAbility(hero, def: def);
          final tint =
              def.vfx?.castArgb ?? SpatialCombat.burstArgbForStyle(style);
          if (!reducedVfx) {
            SpellVfx.spawnCast(
              world,
              hero: hero,
              style: style,
              id: def.id,
              radius: 1.05,
            );
          }
          announce(
            world,
            hero,
            def.shortLabel,
            tint,
            reducedVfx,
            important: true,
          );
          return true;
        }
        if (def.id == AbilityId.enragedRegeneration) {
          spendAndCd(world, hero, def);
          hero.shieldWallTimer = math.max(hero.shieldWallTimer, 3.5);
          _castHeal(world, hero, hero, def, reducedVfx: reducedVfx);
          return true;
        }
        if (def.id == AbilityId.vampiricBlood) {
          spendAndCd(world, hero, def);
          final bonus = math.max(6, (hero.maxHp * 0.2).round());
          hero.bonusMaxHp = math.max(hero.bonusMaxHp, bonus);
          hero.lastStandTimer = math.max(hero.lastStandTimer, 4.0);
          hero.hp = math.min(hero.effectiveMaxHp, hero.hp + bonus ~/ 2);
          announce(
            world,
            hero,
            def.shortLabel,
            0xFFC04040,
            reducedVfx,
            important: true,
          );
          return true;
        }
        if (def.id == AbilityId.sacrifice || def.id == AbilityId.shadowWard) {
          spendAndCd(world, hero, def);
          _castAbsorb(world, hero, hero, def, reducedVfx: reducedVfx);
          return true;
        }
        if (def.id == AbilityId.astralShift ||
            def.id == AbilityId.enhancementAstral) {
          spendAndCd(world, hero, def);
          hero.shieldWallTimer = math.max(hero.shieldWallTimer, 3.5);
          hero.buffTimers['shield'] = 3.5;
          final style = SpatialCombat.boltStyleForAbility(hero, def: def);
          final tint = def.vfx?.castArgb ?? SpatialCombat.burstArgbForStyle(style);
          announce(
            world,
            hero,
            def.shortLabel,
            tint,
            reducedVfx,
            important: true,
          );
          if (!reducedVfx) {
            SpellVfx.spawnCast(
              world,
              hero: hero,
              style: style,
              id: def.id,
              radius: 1.0,
            );
            SpatialCombat.spawnRing(
              world,
              x: hero.x,
              y: hero.y,
              argb: tint,
              radius: 1.05,
              life: 0.45,
            );
          }
          final vfx = def.vfx;
          if (world.spawnPersistentVfx && vfx?.groundDisc == true) {
            SpatialCombat.spawnGroundFx(
              world,
              x: hero.x,
              y: hero.y,
              argb: vfx!.groundArgb ?? ((tint & 0x00FFFFFF) | 0x55000000),
              radius: vfx.groundRadius ?? 1.7,
              life: vfx.groundLife,
              kind: SpellVfx.groundKindFor(style: style, id: def.id),
            );
          }
          return true;
        }
        // Self walls stay on the caster. Ally saves are named casts.
        final defendTarget = hero;
        defendTarget.shieldWallTimer = math.max(
          defendTarget.shieldWallTimer,
          3.5,
        );
        if (actorIsTank(hero) && identical(defendTarget, hero)) {
          hero.shieldBlockTimer = math.max(hero.shieldBlockTimer, 3.5);
          SpatialCombat.tauntLooseEnemies(world, hero, reducedVfx: reducedVfx);
        }
        defendTarget.buffTimers['shield'] = 3.5;
        if (identical(defendTarget, hero) &&
            hero.hp / math.max(1, hero.effectiveMaxHp) <= 0.4) {
          final bonus = math.max(6, (hero.maxHp * 0.2).round());
          hero.bonusMaxHp = math.max(hero.bonusMaxHp, bonus);
          hero.lastStandTimer = math.max(hero.lastStandTimer, 4.0);
          hero.hp = math.min(hero.effectiveMaxHp, hero.hp + bonus ~/ 2);
        }
        final tint = def.id == AbilityId.divineProtection
            ? (def.vfx?.castArgb ??
                SpatialCombat.burstArgbForStyle(
                  SpatialCombat.boltStyleForAbility(hero, def: def),
                ))
            : 0xFFB8D4FF;
        announce(
          world,
          hero,
          def.shortLabel,
          tint,
          reducedVfx,
          important: true,
        );
        if (def.id == AbilityId.divineProtection) {
          _spawnAbilityCastGlint(world, hero, def, reducedVfx, radius: 1.0);
        }
        if (!reducedVfx) {
          SpatialCombat.spawnRing(
            world,
            x: defendTarget.x,
            y: defendTarget.y,
            argb: tint,
            radius: 1.0,
            life: 0.4,
          );
        }
        return true;
      case AbilityEffectKind.taunt:
        spendAndCd(world, hero, def);
        final pulled = SpatialCombat.tauntLooseEnemies(
          world,
          hero,
          reducedVfx: reducedVfx,
        );
        announce(
          world,
          hero,
          def.shortLabel,
          0xFFFFAA55,
          reducedVfx,
          important: pulled,
        );
        return true;
    }
  }

  static String _abilityKey(ClassAbilityDef def) =>
      '${def.id.name} ${def.shortLabel} ${def.name}'.toLowerCase();

  static int _windowRaw(SpatialActor hero, ClassAbilityDef def, int raw) {
    var v = raw.toDouble();
    if ((hero.buffTimers['arcanePower'] ?? 0) > 0 &&
        (def.boltStyle == SpellBoltStyle.arcane ||
            def.id == AbilityId.arcaneBlast ||
            def.id == AbilityId.arcaneMissiles ||
            def.id == AbilityId.arcaneExplosion)) {
      v *= 1.22;
    }
    if ((hero.buffTimers['coldBlood'] ?? 0) > 0 &&
        (def.id == AbilityId.envenom ||
            def.id == AbilityId.rupture ||
            def.id == AbilityId.garrote ||
            def.id == AbilityId.mutilate ||
            def.id == AbilityId.fanOfKnives)) {
      v *= 1.22;
    }
    if ((hero.buffTimers['opener'] ?? 0) > 0 &&
        hero.heroSpecId == HeroSpecId.subtlety) {
      v *= 1.15;
    }
    return math.max(2, v.round());
  }

  /// Outgoing scale for kit casts. Casters get [SpatialCombat.casterAbilityTax]
  /// because Int-based ability spam outpaced melee Str kits on mid-band sims.
  static double abilityOutScale(SpatialActor hero) {
    var scale = hero.kitOutMul;
    final id = hero.heroSpecId;
    if (id != null && HeroSpecs.def(id).roleTag == SpecRoleTag.caster) {
      scale *= SpatialCombat.casterAbilityTax;
    }
    return scale;
  }

  static void castDamage(
    SpatialWorld world,
    SpatialActor hero,
    SpatialActor enemy,
    ClassAbilityDef def,
    math.Random rng, {
    required bool reducedVfx,
  }) {
    final delay = _castDelaySeconds(hero, def);
    if (delay > 0) {
      if (delay >= hero.castingTimer) {
        hero.castingDuration = delay;
      }
      hero.castingTimer = math.max(hero.castingTimer, delay);
      hero.pendingCastDef = def.id.name;
      hero.castFlash = math.max(hero.castFlash, math.min(0.35, delay));
      hero.animAbility = def.id;
    }
    var raw = math.max(
      2,
      (_abilityPower(hero, def) * def.coeff * abilityOutScale(hero)).round(),
    );
    raw = math.max(
      2,
      (raw * SpecMastery.damageMul(masteryView(hero), def, masteryView(enemy)))
          .round(),
    );
    raw = math.max(
      2,
      (raw * spellcraftMul).round(),
    );
    final spellCrit = hero.spellCrit > 0 && rng.nextInt(100) < hero.spellCrit;
    final rawBeforeSpellCrit = raw;
    if (spellCrit) raw = math.max(2, (raw * 1.5).round());
    // Vendetta / Combustion still use combustionTimer. Cold Blood and
    // Arcane Power are their own windows so they do not amp white swings.
    if (hero.combustionTimer > 0) {
      raw = math.max(2, (raw * 1.22).round());
    }
    raw = _windowRaw(hero, def, raw);
    if (def.id == AbilityId.haunt && enemy.bleedDps > 0) {
      enemy.bleedDps = math.max(1.0, enemy.bleedDps * 1.25);
    }
    // Arcane Blast stacks; Missiles dump.
    if (def.id == AbilityId.arcaneBlast) {
      hero.arcaneCharges = math.min(4, hero.arcaneCharges + 1);
      raw = math.max(2, (raw * (1.0 + hero.arcaneCharges * 0.12)).round());
    } else if (def.id == AbilityId.arcaneMissiles) {
      final charges = hero.arcaneCharges;
      hero.arcaneCharges = 0;
      raw = math.max(2, (raw * (1.0 + charges * 0.2)).round());
    }
    if (def.id == AbilityId.frostbolt) {
      enemy.attackSlowTimer = math.max(enemy.attackSlowTimer, 2.0);
    }
    if (def.id == AbilityId.earthShock) {
      enemy.specialCd = math.max(enemy.specialCd, 3.0);
    }
    // Frost Ice Lance shatters rooted targets.
    if (def.id == AbilityId.iceLance && enemy.rootTimer > 0) {
      raw = math.max(2, (raw * 1.75).round());
    }
    // Frost DK finisher pops rooted packs (Hungering Cold → shatter).
    if (def.id == AbilityId.frostStrike && enemy.rootTimer > 0) {
      raw = math.max(2, (raw * 1.55).round());
    }
    // Assassination: build combo on Mut/Garrote; Envenom spends.
    if (hero.heroSpecId == HeroSpecId.assassination) {
      if (def.id == AbilityId.mutilate) {
        hero.comboPoints = math.min(5, hero.comboPoints + 2);
      } else if (def.id == AbilityId.garrote) {
        hero.comboPoints = math.min(5, hero.comboPoints + 1);
        enemy.specialCd = math.max(enemy.specialCd, 2.5);
      } else if (def.id == AbilityId.envenom) {
        final pts = hero.comboPoints;
        hero.comboPoints = 0;
        raw = math.max(2, (raw * (1.05 + pts * 0.22)).round());
      }
    }
    // Feral: Shred / Rake build; Ferocious Bite spends like Envenom.
    if (hero.heroSpecId == HeroSpecId.feral) {
      if (def.id == AbilityId.shred || def.id == AbilityId.rake) {
        hero.comboPoints = math.min(5, hero.comboPoints + 1);
      } else if (def.id == AbilityId.ferociousBite) {
        final pts = hero.comboPoints;
        hero.comboPoints = 0;
        raw = math.max(2, (raw * (1.05 + pts * 0.22)).round());
      }
    }
    final style = SpatialCombat.boltStyleForAbility(hero, def: def);
    final pet = _petEmpoweredAbility(def) ? _ownedCombatPet(world, hero) : null;
    if (pet != null) {
      // BM Kill Command / Demo pet-lean nukes hit harder with companion up.
      final petMul = def.id == AbilityId.killCommand ? 1.55 : 1.22;
      raw = (raw * petMul).round();
    }
    // Mongoose Bite is always melee; Kill Command snaps melee when pet is up.
    final useBolt = def.id == AbilityId.mongooseBite
        ? false
        : (def.id == AbilityId.killCommand && pet != null
              ? false
              : (hero.ranged || SpatialCombat.actorDist(hero, enemy) > 2.2));
    if (!SpatialCombat.canShoot(world, hero.x, hero.y, enemy.x, enemy.y)) {
      return;
    }
    if (def.id == AbilityId.backstab) {
      final dx = enemy.x - hero.x;
      final dy = enemy.y - hero.y;
      final len = math.sqrt(dx * dx + dy * dy);
      if (len > 0.2) {
        final fromX = hero.x;
        final fromY = hero.y;
        final side = SpatialCombat.clampAlongWalk(
          world.map,
          world.openGateIds,
          hero.x,
          hero.y,
          enemy.x + (-dy / len) * 0.85,
          enemy.y + (dx / len) * 0.85,
        );
        hero.x = side.$1;
        hero.y = side.$2;
        hero.beginPictureRush(fromX, fromY);
      }
    }
    final tint = SpatialCombat.burstArgbForStyle(style);
    if (def.id == AbilityId.arcaneMissiles) {
      final slice = math.max(1, (raw / 3).round());
      raw = slice;
      hero.channelTicksLeft = 2;
      hero.channelAmount = slice;
      hero.channelTargetId = enemy.id;
      hero.channelKind = 'hit';
      hero.channelAcc = 0;
    }
    if (def.id == AbilityId.obliterate ||
        def.id == AbilityId.stormstrike ||
        def.id == AbilityId.lavaLash ||
        def.id == AbilityId.mutilate) {
      final follow = math.max(1, (raw * 0.4).round());
      raw = math.max(1, raw - follow);
      hero.channelTicksLeft = 1;
      hero.channelAmount = follow;
      hero.channelTargetId = enemy.id;
      hero.channelKind = 'hit';
      hero.channelAcc = 0;
    }
    hero.attackFlash = 0.16;

    if (def.id == AbilityId.mindFlay) {
      final slice = math.max(2, (raw / 3).round());
      raw = slice;
      hero.channelTicksLeft = 2;
      hero.channelAmount = slice;
      hero.channelTargetId = enemy.id;
      hero.channelKind = 'hit';
      hero.channelAcc = 0;
    }
    SpatialCombat.setAttackAnim(hero, enemy, 0.22);
    announce(world, hero, def.shortLabel, tint, reducedVfx);
    _applyDamageSideEffects(world, hero, def, rawEstimate: raw);
    _applyBleedIfNeeded(world, hero, enemy, def, raw);

    if (useBolt) {
      SpatialCombat.addProjectile(
        world,
        SpatialCombat.spellBolt(
          from: hero,
          to: enemy,
          damage: raw,
          style: style,
          label: def.shortLabel,
          labelArgb: null,
        ),
      );
      SpellVfx.spawnCast(
        world,
        hero: hero,
        style: style,
        id: def.id,
        radius: 0.55,
      );
      if (!reducedVfx &&
          (style == SpellBoltStyle.lightning || style == SpellBoltStyle.holy)) {
        SpellVfx.spawnBeam(
          world,
          x: hero.x,
          y: hero.y,
          x2: enemy.x,
          y2: enemy.y,
          argb: tint,
          life: 0.22,
        );
      }
      _tryElementalOverload(
        world,
        hero,
        enemy,
        def,
        rng,
        raw: raw,
        style: style,
        useBolt: true,
        reducedVfx: reducedVfx,
      );
      return;
    }

    final dealt = CombatRatings.mitigateByArmor(
      rawDamage: raw,
      defense: enemy.effectiveDefense,
      attackerAttack: hero.attack,
    );
    final typicalDealt = spellCrit
        ? CombatRatings.mitigateByArmor(
            rawDamage: rawBeforeSpellCrit,
            defense: enemy.effectiveDefense,
            attackerAttack: hero.attack,
          )
        : dealt;
    final wasAlive = enemy.hp > 0;
    SpatialCombat.hurtEnemy(
      world,
      enemy,
      dealt,
      isCrit: spellCrit,
      typicalDealt: typicalDealt,
    );
    SpatialCombat.recordHeroDamage(hero, dealt);
    SpatialCombat.applyTankSoftThreat(hero, enemy);
    SpatialCombat.spawnSlash(world, from: hero, to: enemy, isCrit: spellCrit);
    if (dealt > 0) {
      SpatialCombat.noteFeelHit(
        world,
        SpatialCombat.combatHitSfxFor(hero: hero, style: style),
        target: enemy,
        heavy: SpellVfx.isBig(def.id),
      );
    }
    SpellVfx.spawnImpact(
      world,
      x: enemy.x,
      y: enemy.y,
      style: style,
      id: def.id,
      radius: 0.5,
    );
    SpatialCombat.spawnFloater(
      world,
      onActor: enemy,
      creditActor: enemy,
      x: enemy.x,
      y: enemy.y - 0.4,
      text: '$dealt',
      argb: SpatialCombat.floaterDamage,
      life: 0.45,
      priority: 0,
    );
    _tryElementalOverload(
      world,
      hero,
      enemy,
      def,
      rng,
      raw: raw,
      style: style,
      useBolt: false,
      reducedVfx: reducedVfx,
    );
    if (wasAlive && enemy.hp <= 0) {
      final killed = SpatialCombat.onEnemyKilled(world, stateOut!, enemy, rng);
      goldOut += killed.gold;
      stateOut = killed.state;
    }
  }

  static bool _elementalOverloadEligible(ClassAbilityDef def) {
    return def.id == AbilityId.lightningBolt ||
        def.id == AbilityId.lavaBurst ||
        def.id == AbilityId.earthShock;
  }

  /// Cata Elemental Overload: free echo nuke at reduced coeff (no mana/CD).
  static void _tryElementalOverload(
    SpatialWorld world,
    SpatialActor hero,
    SpatialActor enemy,
    ClassAbilityDef def,
    math.Random rng, {
    required int raw,
    required SpellBoltStyle style,
    required bool useBolt,
    required bool reducedVfx,
  }) {
    if (hero.heroSpecId != HeroSpecId.elemental) return;
    if (!_elementalOverloadEligible(def)) return;
    if (enemy.hp <= 0 || enemy.dormant) return;
    final chance = SpecMastery.elementalOverloadProcChance(masteryView(hero));
    if (chance <= 0 || rng.nextDouble() >= chance) return;

    final echo = math.max(
      1,
      (raw * SpecMastery.elementalOverloadDamageFrac).round(),
    );
    const overloadArgb = 0xFF90E8FF;
    announce(world, hero, 'OVERLOAD', overloadArgb, reducedVfx);

    if (useBolt) {
      SpatialCombat.addProjectile(
        world,
        SpatialCombat.spellBolt(
          from: hero,
          to: enemy,
          damage: echo,
          style: style,
          label: 'OVERLOAD',
          labelArgb: overloadArgb,
          delay: 0.18,
        ),
      );
      if (!reducedVfx) {
        SpellVfx.spawnBeam(
          world,
          x: hero.x,
          y: hero.y,
          x2: enemy.x,
          y2: enemy.y,
          argb: overloadArgb,
          life: 0.18,
        );
      }
      return;
    }

    final dealt = CombatRatings.mitigateByArmor(
      rawDamage: echo,
      defense: enemy.effectiveDefense,
      attackerAttack: hero.attack,
    );
    if (!SpatialCombat.canShoot(world, hero.x, hero.y, enemy.x, enemy.y)) {
      return;
    }
    SpatialCombat.hurtEnemy(world, enemy, dealt);
    SpatialCombat.recordHeroDamage(hero, dealt);
    SpatialCombat.applyTankSoftThreat(hero, enemy);
    if (dealt > 0) {
      SpatialCombat.noteFeelHit(
        world,
        SpatialCombat.combatHitSfxFor(hero: hero, style: style),
        target: enemy,
        heavy: SpellVfx.isBig(def.id),
      );
    }
    SpatialCombat.spawnFloater(
      world,
      onActor: enemy,
      creditActor: enemy,
      x: enemy.x,
      y: enemy.y - 0.55,
      text: 'OVERLOAD $dealt',
      argb: overloadArgb,
      life: 0.5,
      priority: 1,
    );
  }

  static void castAoe(
    SpatialWorld world,
    SpatialActor hero,
    SpatialActor? focus,
    ClassAbilityDef def,
    math.Random rng, {
    required bool reducedVfx,
  }) {
    // Feral Swipe builds a combo point (same pool as Shred / Rake).
    if (hero.heroSpecId == HeroSpecId.feral && def.id == AbilityId.feralSwipe) {
      hero.comboPoints = math.min(5, hero.comboPoints + 1);
    }
    final style = SpatialCombat.boltStyleForAbility(hero, def: def);
    announce(
      world,
      hero,
      def.shortLabel,
      SpatialCombat.burstArgbForStyle(style),
      reducedVfx,
    );
    SpellVfx.spawnCast(
      world,
      hero: hero,
      style: style,
      shape: def.aoeShape,
      id: def.id,
      radius: 0.85,
    );
    if (def.id == AbilityId.thunderstorm) {
      for (final e in world.enemies) {
        if (e.hp <= 0 || e.dormant) continue;
        if (SpatialCombat.actorDist(hero, e) > 2.8) continue;
        final dx = e.x - hero.x;
        final dy = e.y - hero.y;
        final len = math.sqrt(dx * dx + dy * dy);
        if (len < 0.05) continue;
        final snapped = SpatialCombat.clampAlongWalk(
          world.map,
          world.openGateIds,
          hero.x,
          hero.y,
          e.x + (dx / len) * 1.5,
          e.y + (dy / len) * 1.5,
        );
        e.x = snapped.$1;
        e.y = snapped.$2;
      }
    }

    final shape =
        def.aoeShape ??
        (def.vfx?.groundDisc == true
            ? AbilityAoeShape.ground
            : AbilityAoeShape.nova);
    switch (shape) {
      case AbilityAoeShape.chain:
        _chainLightning(world, hero, focus, def, rng, reducedVfx: reducedVfx);
        return;
      case AbilityAoeShape.fan:
        _fanBolts(
          world,
          hero,
          focus,
          def,
          style,
          rng,
          hops: switch (def.id) {
            AbilityId.multiShot ||
            AbilityId.multiShotMm ||
            AbilityId.multiShotSurv ||
            AbilityId.volley => 16,
            _ => 4,
          },
          reducedVfx: reducedVfx,
        );
        return;
      case AbilityAoeShape.rain:
        _rainBolts(world, hero, focus, def, style, rng, reducedVfx: reducedVfx);
        return;
      case AbilityAoeShape.ground:
        _groundNova(
          world,
          hero,
          focus,
          def,
          style,
          rng,
          reducedVfx: reducedVfx,
        );
        return;
      case AbilityAoeShape.nova:
        _novaStrike(world, hero, def, style, rng, reducedVfx: reducedVfx);
        return;
    }
  }

  /// Chain Lightning — longest hop path. A tie keeps the current focus.
  static void _chainLightning(
    SpatialWorld world,
    SpatialActor hero,
    SpatialActor? focus,
    ClassAbilityDef def,
    math.Random rng, {
    required bool reducedVfx,
  }) {
    const style = SpellBoltStyle.lightning;
    final base = math.max(
      2,
      (hero.attack * def.coeff * abilityOutScale(hero)).round(),
    );
    final targets = AoeAim.chainTargets(world: world, hero: hero, focus: focus);
    if (targets.isEmpty) {
      _novaStrike(world, hero, def, style, rng, reducedVfx: reducedVfx);
      return;
    }

    hero.attackFlash = 0.2;
    double delay = 0;
    double px = hero.x;
    double py = hero.y;
    for (var i = 0; i < targets.length; i++) {
      final t = targets[i];
      final dmg = math.max(1, (base * (1.0 - i * 0.18)).round());
      final dx = t.x - px;
      final dy = t.y - py;
      final len = math.sqrt(dx * dx + dy * dy).clamp(0.001, 999.0);
      // Nudge off the previous target so hops don't instantly re-hit it.
      final ox = i == 0 ? 0.0 : dx / len * 0.4;
      final oy = i == 0 ? 0.0 : dy / len * 0.4;
      SpatialCombat.addProjectile(
        world,
        SpatialCombat.spellBoltBetween(
          x0: px + ox,
          y0: py + oy,
          x1: t.x,
          y1: t.y,
          damage: dmg,
          style: style,
          team: SpatialTeam.hero,
          casterId: hero.id,
          label: def.shortLabel,
          labelArgb: null,
          delay: delay,
        ),
      );
      if (!reducedVfx) {
        SpellVfx.spawnBeam(
          world,
          x: px,
          y: py,
          x2: t.x,
          y2: t.y,
          argb: SpatialCombat.burstArgbForStyle(style),
          life: 0.32 + delay * 0.1,
        );
      }
      SpellVfx.spawnImpact(
        world,
        x: t.x,
        y: t.y,
        style: style,
        shape: AbilityAoeShape.chain,
        id: def.id,
        radius: 0.5 - i * 0.05,
      );
      px = t.x;
      py = t.y;
      delay += 0.12;
    }
  }

  static void _fanBolts(
    SpatialWorld world,
    SpatialActor hero,
    SpatialActor? focus,
    ClassAbilityDef def,
    SpellBoltStyle style,
    math.Random rng, {
    required int hops,
    required bool reducedVfx,
  }) {
    var raw = math.max(
      2,
      (hero.attack * def.coeff * abilityOutScale(hero)).round(),
    );
    raw = _windowRaw(hero, def, raw);
    final clump = AoeAim.bestDisc(
      world: world,
      hero: hero,
      focus: focus,
      radius: 2.6,
    );
    var anchor = focus != null && focus.hp > 0 && !focus.dormant ? focus : hero;
    if (clump != null && clump.hits >= 2) {
      SpatialActor? nearest;
      var nearestD = double.infinity;
      for (final e in world.enemies) {
        if (e.hp <= 0 || e.dormant) continue;
        final dist = SpatialCombat.distPoint(clump.x, clump.y, e.x, e.y);
        if (dist < nearestD) {
          nearestD = dist;
          nearest = e;
        }
      }
      if (nearest != null) anchor = nearest;
    }
    final enemies = world.enemies.where((e) => e.hp > 0 && !e.dormant).toList()
      ..sort(
        (a, b) => SpatialCombat.actorDist(
          anchor,
          a,
        ).compareTo(SpatialCombat.actorDist(anchor, b)),
      );
    final picks = enemies.take(hops).toList();
    if (picks.isEmpty) return;
    hero.attackFlash = 0.18;
    for (var i = 0; i < picks.length; i++) {
      SpatialCombat.addProjectile(
        world,
        SpatialCombat.spellBolt(
          from: hero,
          to: picks[i],
          damage: raw,
          style: style,
          label: def.shortLabel,
          labelArgb: null,
          delay: i * 0.04,
        ),
      );
    }
  }

  static void _novaStrike(
    SpatialWorld world,
    SpatialActor hero,
    ClassAbilityDef def,
    SpellBoltStyle style,
    math.Random rng, {
    required bool reducedVfx,
  }) {
    final radius = style == SpellBoltStyle.lightning ? 3.0 : 2.6;
    var raw = math.max(
      2,
      (hero.attack * def.coeff * abilityOutScale(hero)).round(),
    );
    raw = _windowRaw(hero, def, raw);
    final argb = SpatialCombat.burstArgbForStyle(style);
    hero.attackFlash = 0.18;

    SpellVfx.spawnCast(
      world,
      hero: hero,
      style: style,
      shape: AbilityAoeShape.nova,
      id: def.id,
      radius: radius * 0.45,
    );
    if (!reducedVfx) {
      SpatialCombat.spawnRing(
        world,
        x: hero.x,
        y: hero.y,
        argb: argb,
        radius: radius * 0.55,
        life: 0.4,
      );
    }

    var i = 0;
    for (final e in world.enemies) {
      if (e.hp <= 0 || e.dormant) continue;
      if (SpatialCombat.actorDist(hero, e) > radius) continue;
      if (!SpatialCombat.canShoot(world, hero.x, hero.y, e.x, e.y)) continue;
      if (i >= _aoeHitCap) break;
      // Cone of Cold / chill AoE: slow attack cadence.
      if (def.id == AbilityId.coneOfCold) {
        e.attackSlowTimer = math.max(e.attackSlowTimer, 3.0);
      }

      final fly =
          hero.ranged ||
          style == SpellBoltStyle.lightning ||
          style == SpellBoltStyle.frost ||
          style == SpellBoltStyle.fire ||
          style == SpellBoltStyle.shadow ||
          style == SpellBoltStyle.demon ||
          style == SpellBoltStyle.arcane ||
          style == SpellBoltStyle.nature ||
          style == SpellBoltStyle.poison;
      if (fly) {
        SpatialCombat.addProjectile(
          world,
          SpatialCombat.spellBolt(
            from: hero,
            to: e,
            damage: raw,
            style: style,
            label: def.shortLabel,
            labelArgb: null,
            delay: i * 0.05,
          ),
        );
        // Disease DoTs apply on cast (bolt damage may land later).
        _applyBleedIfNeeded(world, hero, e, def, raw);
      } else {
        final wasAlive = e.hp > 0;
        final dealt = CombatRatings.mitigateByArmor(
          rawDamage: raw,
          defense: e.effectiveDefense,
          attackerAttack: hero.attack,
        );
        SpatialCombat.hurtEnemy(world, e, dealt);
        if (def.id == AbilityId.holyWrath) applyEnemyStun(e, 1.8);
        SpatialCombat.recordHeroDamage(hero, dealt);
        SpatialCombat.applyTankSoftThreat(hero, e);
        if (dealt > 0) {
          SpatialCombat.noteFeelHit(
            world,
            SpatialCombat.combatHitSfxFor(hero: hero, style: style),
            target: e,
            heavy: SpellVfx.isBig(def.id),
          );
        }
        _applyBleedIfNeeded(world, hero, e, def, raw);
        SpellVfx.spawnImpact(
          world,
          x: e.x,
          y: e.y,
          style: style,
          shape: AbilityAoeShape.nova,
          id: def.id,
          radius: 0.5,
        );
        if (!reducedVfx) {
          SpatialCombat.spawnFloater(
            world,
            x: e.x,
            y: e.y - 0.35,
            text: '$dealt',
            argb: SpatialCombat.floaterDamage,
            life: 0.45,
            onActor: e,
            creditActor: hero,
          );
        }
        if (wasAlive && e.hp <= 0) {
          final killed = SpatialCombat.onEnemyKilled(world, stateOut!, e, rng);
          goldOut += killed.gold;
          stateOut = killed.state;
        }
      }
      i++;
    }
  }

  /// Hurricane / Starfall / Thunderstorm / Howling Blast — bolts rain onto foes.
  static void _rainBolts(
    SpatialWorld world,
    SpatialActor hero,
    SpatialActor? focus,
    ClassAbilityDef def,
    SpellBoltStyle style,
    math.Random rng, {
    required bool reducedVfx,
  }) {
    final radius = _impactRadius(hero, def);
    var raw = math.max(
      2,
      (hero.attack * def.coeff * abilityOutScale(hero)).round(),
    );
    raw = _windowRaw(hero, def, raw);
    final argb = SpatialCombat.burstArgbForStyle(style);
    hero.attackFlash = 0.2;
    final placed = AoeAim.bestDisc(
      world: world,
      hero: hero,
      focus: focus,
      radius: radius,
    );
    final ax = placed?.x ?? (focus != null && focus.hp > 0 ? focus.x : hero.x);
    final ay = placed?.y ?? (focus != null && focus.hp > 0 ? focus.y : hero.y);

    if (!reducedVfx) {
      SpatialCombat.spawnBurst(
        world,
        x: ax,
        y: ay,
        argb: argb,
        radius: radius * 0.55,
        kind: SpatialBurstKind.rain,
        life: 0.55,
      );
      SpatialCombat.spawnRing(
        world,
        x: ax,
        y: ay,
        argb: argb,
        radius: radius * 0.45,
        life: 0.5,
      );
    }

    var i = 0;
    for (final e in world.enemies) {
      if (e.hp <= 0 || e.dormant) continue;
      if (SpatialCombat.distPoint(ax, ay, e.x, e.y) > radius) continue;
      final rainCap = def.id == AbilityId.volley || def.id == AbilityId.starfall
          ? 16
          : _aoeHitCap;
      if (i >= rainCap) break;
      SpatialCombat.addProjectile(
        world,
        SpatialCombat.spellBoltBetween(
          x0: e.x + (rng.nextDouble() - 0.5) * 0.6,
          y0: e.y - 1.35 - rng.nextDouble() * 0.35,
          x1: e.x,
          y1: e.y,
          damage: def.id == AbilityId.starfall
              ? math.max(1, (raw * 0.72).round())
              : raw,
          style: style,
          team: SpatialTeam.hero,
          casterId: hero.id,
          label: def.shortLabel,
          labelArgb: null,
          delay: i * 0.06,
        ),
      );
      SpellVfx.spawnImpact(
        world,
        x: e.x,
        y: e.y,
        style: style,
        shape: AbilityAoeShape.rain,
        id: def.id,
        radius: 0.45,
      );
      i++;
    }
    if (_burningGround(def.id)) {
      SpatialCombat.spawnGroundFx(
        world,
        x: ax,
        y: ay,
        argb: (argb & 0x00FFFFFF) | 0x55000000,
        radius: radius,
        life: 2.4,
        kind: SpellVfx.groundKindFor(style: style, id: def.id),
        tickDamage: math.max(1, raw ~/ 10),
        ownerId: hero.id,
      );
    }
  }

  /// Consecration / WW / Bladestorm / Blood Boil — ground pulse, no bolt spam.
  static void _groundNova(
    SpatialWorld world,
    SpatialActor hero,
    SpatialActor? focus,
    ClassAbilityDef def,
    SpellBoltStyle style,
    math.Random rng, {
    required bool reducedVfx,
  }) {
    final radius = _impactRadius(hero, def);
    var raw = math.max(
      2,
      (hero.attack * def.coeff * abilityOutScale(hero)).round(),
    );
    raw = _windowRaw(hero, def, raw);
    final argb = SpatialCombat.burstArgbForStyle(style);
    hero.attackFlash = 0.2;
    final placed = AoeAim.bestDisc(
      world: world,
      hero: hero,
      focus: focus,
      radius: radius,
    );
    final ox = placed?.x ?? (focus != null && focus.hp > 0 ? focus.x : hero.x);
    final oy = placed?.y ?? (focus != null && focus.hp > 0 ? focus.y : hero.y);

    SpellVfx.spawnCast(
      world,
      hero: hero,
      style: style,
      shape: AbilityAoeShape.ground,
      id: def.id,
      radius: radius * 0.4,
    );
    if (!reducedVfx) {
      SpatialCombat.spawnRing(
        world,
        x: ox,
        y: oy,
        argb: argb,
        radius: radius * 0.4,
        life: 0.55,
      );
      SpatialCombat.spawnRing(
        world,
        x: ox,
        y: oy,
        argb: (argb & 0x00FFFFFF) | 0x66000000,
        radius: radius * 0.7,
        life: 0.4,
      );
      // Signature spin arcs for Bladestorm.
      if (def.id == AbilityId.bladestorm) {
        for (var i = 0; i < 3; i++) {
          SpatialCombat.spawnBurst(
            world,
            x: ox,
            y: oy,
            argb: 0xCCFFE08A,
            radius: radius * (0.45 + i * 0.12),
            angle: i * 2.1,
            slash: true,
            life: 0.34 + i * 0.04,
          );
        }
      }
      // Purple nova pop for Shadowfury.
      if (def.id == AbilityId.shadowfury) {
        SpellVfx.spawnImpact(
          world,
          x: ox,
          y: oy,
          style: SpellBoltStyle.shadow,
          id: AbilityId.shadowfury,
          radius: radius * 0.7,
        );
      }
    }
    if (world.spawnPersistentVfx) {
      final vfx = def.vfx;
      final discLife =
          vfx?.groundLife ?? SpatialCombat.groundDiscLifeFor(def.id);
      if (vfx?.groundDisc == true || discLife != null) {
        SpatialCombat.spawnGroundFx(
          world,
          x: ox,
          y: oy,
          argb: vfx?.groundArgb ?? ((argb & 0x00FFFFFF) | 0x55000000),
          radius: vfx?.groundRadius ?? radius,
          life: discLife ?? 2.5,
          kind: SpellVfx.groundKindFor(style: style, id: def.id),
          tickDamage: _burningGround(def.id) ? math.max(1, raw ~/ 10) : 0,
          ownerId: hero.id,
        );
      }
    }

    var hitCount = 0;
    for (final e in world.enemies) {
      if (e.hp <= 0 || e.dormant) continue;
      if (SpatialCombat.distPoint(ox, oy, e.x, e.y) > radius) continue;
      final fromX = world.canWalk(ox, oy) ? ox : hero.x;
      final fromY = world.canWalk(ox, oy) ? oy : hero.y;
      if (!SpatialCombat.canShoot(world, fromX, fromY, e.x, e.y)) continue;
      if (hitCount >= (def.id == AbilityId.fanOfKnives ? 48 : _aoeHitCap)) {
        break;
      }
      final wasAlive = e.hp > 0;
      final pulse = _burningGround(def.id)
          ? math.max(1, (raw * 0.72).round())
          : raw;
      final dealt = CombatRatings.mitigateByArmor(
        rawDamage: pulse,
        defense: e.effectiveDefense,
        attackerAttack: hero.attack,
      );
      SpatialCombat.hurtEnemy(world, e, dealt);
      if (def.id == AbilityId.shadowfury) applyEnemyStun(e, 1.8);
      SpatialCombat.recordHeroDamage(hero, dealt);
      SpatialCombat.applyTankSoftThreat(hero, e);
      if (dealt > 0) {
        SpatialCombat.noteFeelHit(
          world,
          SpatialCombat.combatHitSfxFor(hero: hero, style: style),
          target: e,
          heavy: SpellVfx.isBig(def.id),
        );
      }
      _applyBleedIfNeeded(world, hero, e, def, raw);
      hitCount++;
      SpellVfx.spawnImpact(
        world,
        x: e.x,
        y: e.y,
        style: style,
        shape: AbilityAoeShape.ground,
        id: def.id,
        radius: 0.55,
      );
      if (!reducedVfx) {
        // Cap per-target numbers on big ground AOEs.
        if (hitCount <= 3) {
          SpatialCombat.spawnFloater(
            world,
            x: e.x,
            y: e.y - 0.35,
            text: '$dealt',
            argb: SpatialCombat.floaterDamage,
            life: 0.4,
            priority: 0,
            onActor: e,
            creditActor: hero,
          );
        }
      }
      if (wasAlive && e.hp <= 0) {
        final killed = SpatialCombat.onEnemyKilled(world, stateOut!, e, rng);
        goldOut += killed.gold;
        stateOut = killed.state;
      }
    }
  }

  static void _castRoot(
    SpatialWorld world,
    SpatialActor hero,
    SpatialActor focus,
    ClassAbilityDef def, {
    required bool reducedVfx,
  }) {
    final style = SpatialCombat.boltStyleForAbility(hero, def: def);
    applyEnemyRoot(focus, 2.2 + hero.kitRootBonus);
    if (def.id == AbilityId.cheapShot) {
      focus.stunTimer = math.max(focus.stunTimer, focus.rootTimer);
    }
    if (def.id == AbilityId.typhoon) {
      for (final e in world.enemies) {
        if (e.hp <= 0 || e.dormant) continue;
        if (SpatialCombat.actorDist(hero, e) > 2.8) continue;
        if (!identical(e, focus)) {
          applyEnemyRoot(e, 2.2 + hero.kitRootBonus);
        }
        final dx = e.x - hero.x;
        final dy = e.y - hero.y;
        final len = math.sqrt(dx * dx + dy * dy);
        if (len < 0.05) continue;
        final snapped = SpatialCombat.clampAlongWalk(
          world.map,
          world.openGateIds,
          hero.x,
          hero.y,
          e.x + (dx / len) * 1.5,
          e.y + (dy / len) * 1.5,
        );
        e.x = snapped.$1;
        e.y = snapped.$2;
      }
    }
    hero.attackFlash = 0.14;
    announce(world, hero, def.shortLabel, 0xFF80D0FF, reducedVfx);

    if (hero.ranged || SpatialCombat.actorDist(hero, focus) > 2.0) {
      SpatialCombat.addProjectile(
        world,
        SpatialCombat.spellBolt(
          from: hero,
          to: focus,
          damage: math.max(1, (hero.attack * 0.35).round()),
          style: style,
          label: null,
          labelArgb: null,
        ),
      );
    }
    SpellVfx.spawnImpact(
      world,
      x: focus.x,
      y: focus.y,
      style: style,
      id: def.id,
      radius: 0.7,
    );
  }

  static void _castHeal(
    SpatialWorld world,
    SpatialActor caster,
    SpatialActor ally,
    ClassAbilityDef def, {
    required bool reducedVfx,
  }) {
    applyCastDelay(caster, def);
    final style = SpatialCombat.boltStyleForAbility(caster, def: def);
    final tint = def.vfx?.castArgb ?? SpatialCombat.burstArgbForStyle(style);
    final isHot =
        def.id == AbilityId.riptide ||
        def.id == AbilityId.renew ||
        def.id == AbilityId.rejuvenation ||
        def.id == AbilityId.lifebloom;
    final directCoeff = isHot ? def.coeff * 0.55 : def.coeff;
    _healLowest(
      world,
      caster,
      ally,
      directCoeff,
      def.shortLabel,
      healCritRng(world, caster),
    );
    if (isHot) {
      final nextHps = math.max(2.0, caster.attack * 0.14 * caster.kitHealMul);
      // Stronger (or equal) refresh owns the tick credit on the meter.
      if (nextHps >= ally.hotHps) {
        ally.hotCasterId = caster.id;
      }
      ally.buffTimers['hot'] = 12.0;
      ally.hotHps = math.max(ally.hotHps, nextHps);
      ally.hotAcc = 0;
    }
    announce(world, caster, def.shortLabel, tint, reducedVfx);
    SpellVfx.spawnImpact(
      world,
      x: ally.x,
      y: ally.y,
      style: style,
      id: def.id,
      radius: 0.6,
    );
    if (!reducedVfx) {
      SpatialCombat.spawnRing(
        world,
        x: ally.x,
        y: ally.y,
        argb: (tint & 0x00FFFFFF) | 0x88000000,
        radius: 0.65,
        life: 0.35,
      );
    }
  }

  static void _castAbsorb(
    SpatialWorld world,
    SpatialActor caster,
    SpatialActor ally,
    ClassAbilityDef def, {
    required bool reducedVfx,
  }) {
    final style = SpatialCombat.boltStyleForAbility(caster, def: def);
    final tint = def.vfx?.castArgb ?? SpatialCombat.burstArgbForStyle(style);
    _absorbLowest(world, caster, ally, def.coeff, def.shortLabel);
    announce(world, caster, def.shortLabel, tint, reducedVfx);
    SpellVfx.spawnImpact(
      world,
      x: ally.x,
      y: ally.y,
      style: style,
      id: def.id,
      radius: 0.7,
    );
    if (!reducedVfx) {
      SpatialCombat.spawnRing(
        world,
        x: ally.x,
        y: ally.y,
        argb: (tint & 0x00FFFFFF) | 0xAA000000,
        radius: 0.75,
        life: 0.4,
      );
    }
  }

  static void spendAndCd(
    SpatialWorld world,
    SpatialActor hero,
    ClassAbilityDef def,
  ) {
    SpatialCombat.spendRage(hero, def.resourceCost);
    var cd = def.cooldown;
    if (def.effect == AbilityEffectKind.heal ||
        def.effect == AbilityEffectKind.emergencyHeal) {
      final haste = math.max(1.0, hero.attackSpeedMul);
      cd = def.cooldown / haste;
    }
    SpatialCombat.startAbilityCd(world, hero, def.id, cd);
  }

  static void announce(
    SpatialWorld world,
    SpatialActor hero,
    String text,
    int argb,
    bool reducedVfx, {
    bool important = false,
  }) {
    // Always give a small style-colored cast burst so kits aren't silent.
    if (!reducedVfx) {
      SpatialCombat.spawnBurst(
        world,
        x: hero.x,
        y: hero.y,
        argb: argb,
        radius: important ? 0.85 : 0.55,
        life: important ? 0.32 : 0.22,
      );
    }
    // Routine ability-name shoutouts drown the stage.
    if (reducedVfx || !important) return;
    SpatialCombat.spawnFloater(
      world,
      onActor: hero,
      creditActor: hero,
      x: hero.x,
      y: hero.y - 0.5,
      text: text.toUpperCase(),
      argb: argb,
      life: 0.5,
      priority: 1,
    );
  }

  static SpatialActor _beaconMarkTarget(SpatialWorld world, SpatialActor pala) {
    SpatialActor? tank;
    SpatialActor? stoutest;
    var bestMax = -1;
    for (final h in world.heroes) {
      if (!h.isAlive || h.isPet) continue;
      if (actorIsTank(h)) {
        if (tank == null || h.effectiveMaxHp > tank.effectiveMaxHp) {
          tank = h;
        }
      }
      if (h.effectiveMaxHp > bestMax) {
        bestMax = h.effectiveMaxHp;
        stoutest = h;
      }
    }
    return tank ?? stoutest ?? pala;
  }

  static SpatialActor? _lowestAlly(SpatialWorld world, SpatialActor self) {
    SpatialActor? best;
    var bestFrac = 2.0;
    for (final h in world.heroes) {
      if (!h.isAlive) continue;
      final frac = h.effectiveMaxHp <= 0 ? 1.0 : h.hp / h.effectiveMaxHp;
      if (frac < bestFrac) {
        bestFrac = frac;
        best = h;
      }
    }
    return best ?? (self.isAlive ? self : null);
  }

  /// Kit heal filler/signature — only spend mana when someone is hurt.
  static bool _allyNeedsHeal(SpatialActor ally) {
    if (ally.effectiveMaxHp <= 0) return false;
    return ally.hp / ally.effectiveMaxHp < 0.92;
  }

  static bool _isPartyHeal(ClassAbilityDef def) {
    switch (def.id) {
      case AbilityId.chainHeal ||
          AbilityId.healingRain ||
          AbilityId.spiritLink ||
          AbilityId.wildGrowth ||
          AbilityId.tranquility ||
          AbilityId.divineHymn ||
          AbilityId.holyPriestNova ||
          AbilityId.circleOfHealing:
        return true;
      default:
        final key = _abilityKey(def);
        return key.contains('chain heal') ||
            key.contains('rain') ||
            key.contains('spirit link') ||
            key.contains('wild growth') ||
            key.contains('tranquility') ||
            key.contains('hymn') ||
            key.contains('holy nova') ||
            key.contains('circle of healing');
    }
  }

  static bool _partyNeedsHeal(SpatialWorld world) {
    for (final h in world.heroes) {
      if (h.isAlive && _allyNeedsHeal(h)) return true;
    }
    return false;
  }

  static void _castPartyHeal(
    SpatialWorld world,
    SpatialActor caster,
    ClassAbilityDef def, {
    required bool reducedVfx,
  }) {
    final style = SpatialCombat.boltStyleForAbility(caster, def: def);
    final tint = def.vfx?.castArgb ?? SpatialCombat.burstArgbForStyle(style);
    final living = [
      for (final h in world.heroes)
        if (h.isAlive) h,
    ];
    if (living.isEmpty) return;
    living.sort((a, b) {
      final af = a.effectiveMaxHp <= 0 ? 1.0 : a.hp / a.effectiveMaxHp;
      final bf = b.effectiveMaxHp <= 0 ? 1.0 : b.hp / b.effectiveMaxHp;
      return af.compareTo(bf);
    });
    var bounce = def.coeff;
    final maxTargets = living.length.clamp(1, 4);
    final critRng = healCritRng(world, caster);
    for (var i = 0; i < maxTargets; i++) {
      final ally = living[i];
      _healLowest(
        world,
        caster,
        ally,
        bounce,
        def.shortLabel,
        critRng,
        beaconPeel: false,
      );
      bounce *= 0.72;
    }
    announce(world, caster, def.shortLabel, tint, reducedVfx);
    SpellVfx.spawnCast(
      world,
      hero: caster,
      style: style,
      id: def.id,
      radius: 1.1,
    );
    if (!reducedVfx) {
      SpatialCombat.spawnRing(
        world,
        x: caster.x,
        y: caster.y,
        argb: (tint & 0x00FFFFFF) | 0x88000000,
        radius: 1.4,
        life: 0.4,
      );
    }
    if (world.spawnPersistentVfx) {
      final discLife = SpatialCombat.groundDiscLifeFor(def.id);
      if (discLife != null || def.vfx?.groundDisc == true) {
        SpatialCombat.spawnGroundFx(
          world,
          x: caster.x,
          y: caster.y,
          argb: (tint & 0x00FFFFFF) | 0x55000000,
          radius: def.vfx?.groundRadius ?? 2.8,
          life: def.vfx?.groundLife ?? discLife ?? 4.0,
          kind: SpellVfx.groundKindFor(style: style, id: def.id),
        );
      }
    }
  }

  static void _applyDamageSideEffects(
    SpatialWorld world,
    SpatialActor hero,
    ClassAbilityDef def, {
    required int rawEstimate,
  }) {
    if (def.id == AbilityId.drainLife || def.id == AbilityId.deathStrike) {
      // Blood Death Strike leans harder into self-heal fantasy than Affliction drain.
      final ratio = def.id == AbilityId.deathStrike ? 0.75 : 0.65;
      final heal = math.max(3, (rawEstimate * ratio * hero.kitHealMul).round());
      final before = hero.hp;
      hero.hp = math.min(hero.effectiveMaxHp, hero.hp + heal);
      final gained = hero.hp - before;
      if (gained > 0) {
        hero.healingDone += gained;
        SpatialCombat.spawnFloater(
          world,
      onActor: hero,
      creditActor: hero,
          x: hero.x,
          y: hero.y - 0.4,
          text: '+$gained',
          argb: SpatialCombat.floaterHeal,
          life: 0.45,
          priority: 2,
        );
      }
    }
    if (def.id == AbilityId.vampiricTouch) {
      SpatialCombat.gainRage(hero, 12);
    }
    // Balance Eclipse cycle: Wrath → Solar (nature amp); Starfire → Lunar (arcane amp).
    if (hero.heroSpecId == HeroSpecId.balance) {
      if (def.id == AbilityId.wrath) {
        hero.buffTimers['eclipse_nature'] = 7.0;
        hero.buffTimers.remove('eclipse_arcane');
        SpatialCombat.spawnFloater(
          world,
      onActor: hero,
      creditActor: hero,
          x: hero.x,
          y: hero.y - 0.55,
          text: 'Solar',
          argb: 0xFFE0C040,
          life: 0.5,
        );
      } else if (def.id == AbilityId.starfire) {
        hero.buffTimers['eclipse_arcane'] = 7.0;
        hero.buffTimers.remove('eclipse_nature');
        SpatialCombat.spawnFloater(
          world,
      onActor: hero,
      creditActor: hero,
          x: hero.x,
          y: hero.y - 0.55,
          text: 'Lunar',
          argb: 0xFFA0C0FF,
          life: 0.5,
        );
      }
    }
  }

  static void _applyBleedIfNeeded(
    SpatialWorld world,
    SpatialActor hero,
    SpatialActor enemy,
    ClassAbilityDef def,
    int raw,
  ) {
    final isBleed = switch (def.id) {
      AbilityId.rip ||
      AbilityId.rake ||
      AbilityId.rend ||
      AbilityId.garrote ||
      AbilityId.hemorrhage ||
      AbilityId.rupture ||
      AbilityId.serpentSting ||
      AbilityId.lacerate ||
      AbilityId.feralThrash ||
      AbilityId.guardianThrash ||
      AbilityId.corruption ||
      AbilityId.unstableAffliction ||
      AbilityId.curseOfAgony ||
      AbilityId.moonfire ||
      AbilityId.insectSwarm ||
      AbilityId.immolateDemo ||
      AbilityId.immolateDestro ||
      AbilityId.flameShock ||
      AbilityId.shadowWordPain ||
      AbilityId.vampiricTouch ||
      AbilityId.devouringPlague ||
      AbilityId.bloodBoil ||
      AbilityId.bloodBoilUnholy ||
      AbilityId.howlingBlast ||
      AbilityId.scourgeStrike ||
      AbilityId.heartStrike => true,
      _ => false,
    };
    if (!isBleed) return;
    final duration = switch (def.id) {
      AbilityId.rip => 12.0,
      AbilityId.rake || AbilityId.garrote => 8.0,
      AbilityId.serpentSting ||
      AbilityId.moonfire ||
      AbilityId.insectSwarm ||
      AbilityId.lacerate ||
      AbilityId.feralThrash ||
      AbilityId.guardianThrash => 10.0,
      AbilityId.corruption ||
      AbilityId.unstableAffliction ||
      AbilityId.curseOfAgony ||
      AbilityId.immolateDemo ||
      AbilityId.immolateDestro ||
      AbilityId.flameShock ||
      AbilityId.shadowWordPain ||
      AbilityId.vampiricTouch ||
      AbilityId.devouringPlague => 12.0,
      AbilityId.bloodBoil ||
      AbilityId.bloodBoilUnholy ||
      AbilityId.heartStrike => 12.0,
      AbilityId.howlingBlast => 12.0,
      AbilityId.scourgeStrike => 10.0,
      _ => 9.0,
    };
    final dpsFrac = switch (def.id) {
      AbilityId.rip => 0.22,
      AbilityId.rake || AbilityId.garrote => 0.14,
      AbilityId.hemorrhage => 0.08,
      AbilityId.rupture => 0.18,
      AbilityId.serpentSting => 0.12,
      AbilityId.lacerate => 0.13,
      AbilityId.corruption => 0.18,
      AbilityId.unstableAffliction => 0.20,
      AbilityId.curseOfAgony => 0.17,
      AbilityId.shadowWordPain => 0.13,
      AbilityId.vampiricTouch => 0.14,
      AbilityId.devouringPlague => 0.16,
      AbilityId.immolateDemo ||
      AbilityId.immolateDestro ||
      AbilityId.flameShock => 0.15,
      AbilityId.moonfire => 0.11,
      AbilityId.insectSwarm => 0.13,
      AbilityId.bloodBoil || AbilityId.bloodBoilUnholy => 0.11,
      AbilityId.howlingBlast => 0.12,
      AbilityId.scourgeStrike || AbilityId.heartStrike => 0.10,
      _ => 0.12,
    };
    final dotMul = SpecMastery.dotTickMul(masteryView(hero));
    final fromHit = raw * 0.08;
    final newDps = math.max(
      1.5,
      _abilityPower(hero, def) * dpsFrac * hero.kitOutMul * dotMul + fromHit,
    );
    // Affliction / Shadow: stacking DoTs add instead of fully overwriting.
    if (_isStackingDot(def) &&
        enemy.bleedTimer > 0.4 &&
        enemy.bleedCasterId == hero.id &&
        enemy.bleedAbilityId != def.id.name) {
      enemy.bleedDps = math.min(
        hero.attack * 0.62 * hero.kitOutMul,
        enemy.bleedDps + newDps * 0.55,
      );
      enemy.bleedTimer = math.max(enemy.bleedTimer, duration);
    } else {
      enemy.bleedTimer = duration;
      enemy.bleedDps = newDps;
      enemy.bleedAcc = 0;
    }
    enemy.bleedCasterId = hero.id;
    enemy.bleedAbilityId = def.id.name;
    if (def.id == AbilityId.rip) {
      SpatialCombat.spawnFloater(
        world,
      onActor: enemy,
      creditActor: enemy,
        x: enemy.x,
        y: enemy.y - 0.55,
        text: 'RIP',
        argb: 0xFFC05050,
        life: 0.45,
      );
    }
  }

  static SpatialActor? _ownedCombatPet(SpatialWorld world, SpatialActor hero) {
    for (final p in world.pets) {
      if (p.hp > 0 && p.petOwnerId == hero.id) return p;
    }
    return null;
  }

  /// Abilities that gain a damage bump when the hero's combat pet is alive.
  static bool _petEmpoweredAbility(ClassAbilityDef def) {
    switch (def.id) {
      case AbilityId.killCommand ||
          AbilityId.shadowBolt ||
          AbilityId.handOfGuldan ||
          AbilityId.immolateDemo ||
          AbilityId.chaosBoltDemo:
        return true;
      default:
        return false;
    }
  }

  /// Kit absorb — cast when hurt or when the bubble is gone.
  static bool _allyNeedsAbsorb(SpatialActor ally) {
    if (ally.absorbShield <= 4) {
      if (ally.effectiveMaxHp <= 0) return true;
      return ally.hp / ally.effectiveMaxHp < 0.98;
    }
    if (ally.effectiveMaxHp <= 0) return false;
    return ally.hp / ally.effectiveMaxHp < 0.85;
  }

  /// Crit rolls stay off [GameLogic.random]. That stream is combat damage,
  /// loot, and the live-light DPS gate. A seeded fight still repeats: the
  /// roll is the floor seed, the fight clock, and the caster.
  @visibleForTesting
  static math.Random healCritRng(SpatialWorld world, SpatialActor caster) {
    final tick = (world.combatElapsed * 1000).round();
    return math.Random(
      Object.hash(world.map.layoutSeed, tick, caster.id, 0x4E11),
    );
  }

  /// Test seam for the heal crit roll.
  @visibleForTesting
  static void debugHealLowest(
    SpatialWorld world,
    SpatialActor caster,
    SpatialActor ally,
    math.Random rng,
  ) {
    _healLowest(world, caster, ally, 1, 'TEST', rng, beaconPeel: false);
  }

  static void _healLowest(
    SpatialWorld world,
    SpatialActor caster,
    SpatialActor ally,
    double coeff,
    String label,
    math.Random rng, {
    bool beaconPeel = true,
  }) {
    final missing = ally.effectiveMaxHp <= 0
        ? 0.0
        : (1.0 - ally.hp / ally.effectiveMaxHp).clamp(0.0, 1.0);
    final healMul =
        SpecMastery.healMul(masteryView(caster), missing) * caster.kitHealMul;
    var amount = math.max(4, (_healPower(caster) * coeff * healMul).round());
    if (caster.spellCrit > 0 && rng.nextInt(100) < caster.spellCrit) {
      amount = math.max(4, (amount * 1.5).round());
    }
    final before = ally.hp;
    ally.hp = math.min(ally.effectiveMaxHp, ally.hp + amount);
    final gained = ally.hp - before;
    if (gained > 0) {
      caster.healingDone += gained;
      combatNoteAudioCue(world, 'heal');
      SpatialCombat.spawnFloater(
        world,
        x: ally.x,
        y: ally.y - 0.4,
        text: '+$gained',
        argb: SpatialCombat.floaterHeal,
        life: 0.55,
        priority: 2,
      );
    }
    if (!beaconPeel ||
        caster.beaconTimer <= 0 ||
        caster.beaconTargetId == null ||
        caster.beaconTargetId == ally.id) {
      return;
    }
    SpatialActor? marked;
    for (final h in world.heroes) {
      if (h.id == caster.beaconTargetId && h.isAlive && !h.isPet) {
        marked = h;
        break;
      }
    }
    if (marked == null) return;
    final peel = math.max(2, (amount * 0.4).round());
    final markedBefore = marked.hp;
    marked.hp = math.min(marked.effectiveMaxHp, marked.hp + peel);
    final peeled = marked.hp - markedBefore;
    if (peeled > 0) {
      caster.healingDone += peeled;
      SpatialCombat.spawnFloater(
        world,
        x: marked.x,
        y: marked.y - 0.55,
        text: '+$peeled',
        argb: 0xFFFFF0A8,
        life: 0.5,
        priority: 2,
      );
    }
  }

  static void _absorbLowest(
    SpatialWorld world,
    SpatialActor caster,
    SpatialActor ally,
    double coeff,
    String label,
  ) {
    final amount = math.max(
      6,
      (_healPower(caster) *
              coeff *
              1.1 *
              caster.kitHealMul *
              SpecMastery.absorbStrengthMul(masteryView(caster)))
          .round(),
    );
    ally.absorbShield += amount;
    SpatialCombat.spawnFloater(
      world,
      x: ally.x,
      y: ally.y - 0.45,
      text: label.toUpperCase(),
      argb: 0xFF90C0FF,
      life: 0.55,
    );
  }

  static void _spawnAbilityCastGlint(
    SpatialWorld world,
    SpatialActor hero,
    ClassAbilityDef def,
    bool reducedVfx, {
    double radius = 0.75,
  }) {
    if (reducedVfx) return;
    final style = SpatialCombat.boltStyleForAbility(hero, def: def);
    SpellVfx.spawnCast(
      world,
      hero: hero,
      style: style,
      id: def.id,
      radius: radius,
    );
  }

  static void _selfBuff(SpatialActor hero, ClassAbilityDef def) {
    final kind = def.selfBuffKind ?? AbilitySelfBuffKind.amp;
    final dur = def.selfBuffDuration > 0
        ? def.selfBuffDuration
        : switch (kind) {
            AbilitySelfBuffKind.haste => 6.0,
            AbilitySelfBuffKind.amp => 5.0,
            AbilitySelfBuffKind.healAmp => 8.0,
            AbilitySelfBuffKind.cleave => 6.0,
            AbilitySelfBuffKind.block => 6.0,
            AbilitySelfBuffKind.absorb => 3.0,
          };
    if (def.id == AbilityId.coldBlood) {
      hero.buffTimers['coldBlood'] = dur;
      return;
    }
    if (def.id == AbilityId.arcanePower) {
      hero.buffTimers['arcanePower'] = dur;
      return;
    }
    switch (kind) {
      case AbilitySelfBuffKind.haste:
        hero.powerInfusionTimer = math.max(hero.powerInfusionTimer, dur);
      case AbilitySelfBuffKind.amp:
        hero.combustionTimer = math.max(hero.combustionTimer, dur);
        hero.buffTimers['buff'] = dur;
        if (def.id == AbilityId.deathWish) {
          hero.buffTimers['deathWish'] = dur;
        }
      case AbilitySelfBuffKind.healAmp:
        hero.buffTimers['favor'] = dur;
      case AbilitySelfBuffKind.cleave:
        hero.bladeFlurryTimer = math.max(hero.bladeFlurryTimer, dur);
        hero.buffTimers['buff'] = dur;
      case AbilitySelfBuffKind.block:
        hero.shieldBlockTimer = math.max(hero.shieldBlockTimer, dur);
        hero.buffTimers['shield'] = dur;
      case AbilitySelfBuffKind.absorb:
        hero.shieldBlockTimer = math.max(hero.shieldBlockTimer, dur);
        hero.buffTimers['shield'] = dur;
    }
  }
}
