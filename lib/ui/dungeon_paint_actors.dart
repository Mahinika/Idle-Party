part of 'spatial_dungeon_view.dart';

/// Combat pace for walk feet and on-screen flash length. The view sets this
/// before the painter runs. 2× still paints once per refresh.
abstract final class FightReadPace {
  static int pace = 1;

  /// A new fight view must not inherit the last test's flashes or numbers.
  static void reset() {
    pace = 1;
    _DeathClip._start.clear();
    _PoseContinuity._paused.clear();
    _PoseContinuity._last.clear();
    _HitPose._until.clear();
    _HitPose._was.clear();
    _EnemyDeath._start.clear();
    resetFloaterPaintState();
  }
}

/// Trash fade. The sim drops the body when the hit flash ends, so the
/// painter keeps it for a short drop. Not a combat state.
abstract final class _EnemyDeath {
  static final Map<String, int> _start = {};

  static double progress({
    required String id,
    required bool dead,
    required int frame,
  }) {
    if (!dead) {
      _start.remove(id);
      return 0;
    }
    final born = _start.putIfAbsent(id, () => frame);
    const frames = 0.45 * 60;
    return ((frame - born) / frames).clamp(0.0, 1.0);
  }
}

/// Death clip plays from 0 across paint frames. The sim marks the body dead
/// at the end of the fall, so the painter owns the 0.6s.
abstract final class _DeathClip {
  static final Map<String, int> _start = {};

  static double progress({
    required String id,
    required bool dead,
    required int frame,
  }) {
    if (!dead) {
      _start.remove(id);
      return 0;
    }
    final born = _start.putIfAbsent(id, () => frame);
    const frames = 0.6 * 60;
    return ((frame - born) / frames).clamp(0.0, 1.0);
  }
}

/// A flinch outranks a named pose. The sim clock keeps running, so the
/// painter gives those seconds back when the pose returns.
abstract final class _PoseContinuity {
  static final Map<String, double> _paused = {};
  static final Map<String, double> _last = {};

  static double shown(String id, double poseTime, bool hit) {
    final prev = _last[id];
    if (prev != null && poseTime + 0.02 < prev) {
      _paused[id] = 0;
    }
    var extra = _paused[id] ?? 0;
    if (hit && prev != null && poseTime > prev) {
      extra += poseTime - prev;
      _paused[id] = extra;
    }
    _last[id] = poseTime;
    return math.max(0, poseTime - extra);
  }
}

/// Hold the authored 0.14s flinch in paint frames. 2× eats the sim timer.
abstract final class _HitPose {
  static final Map<String, int> _until = {};
  static final Map<String, bool> _was = {};

  static bool hold({
    required String id,
    required bool simHit,
    required int frame,
    required int pace,
  }) {
    final rising = simHit && _was[id] != true;
    _was[id] = simHit;
    if (rising) {
      // The sim flash is 0.14s and ticks inside step, so 2× halves the
      // paints. Hold the authored wall length (sim length scaled by pace).
      final simPaints = (0.14 * 60 / pace.clamp(1, 2)).round();
      final wallPaints = (0.14 * 60).round();
      _until[id] = frame + math.max(simPaints, wallPaints);
    }
    final end = _until[id];
    if (end == null) return simHit;
    if (frame <= end) return true;
    _until.remove(id);
    return simHit;
  }
}

/// Persistent kit buff rings — thin strokes so heroes stay readable in fight.
abstract final class _KitAuraRing {
  static double strokeW(double tile, double tileFrac) =>
      math.max(1.0, tile * tileFrac);
}

final Paint _actorBarPaint = Paint()..isAntiAlias = false;

extension _DungeonPaintActors on _TileRoomPainter {
  static final TextPainter _bossPreviewLabel = TextPainter(
    textDirection: TextDirection.ltr,
  );
  static double? _bossPreviewLabelTile;

  /// A2: the zone boss as a dark shape past the floor-1 stairs, with a
  /// small label. Not an enemy; the sim never sees it.
  void paintBossPreview(
    Canvas canvas,
    double tile,
    double originX,
    double originY,
  ) {
    if (!bossPreview) return;
    final sprite = KenneyAssets.enemySpriteForRole(
      EnemyRole.boss,
      dungeonId: dungeonId,
    );
    final index = KenneyAssets.enemySpriteCatalog.indexOf(sprite);
    if (index < 0 || index >= enemies.length) return;
    final img = enemies[index];
    if (img == null) return;
    final (ex, ey) = world.map.exitPoint;
    final dir = BossPreview.direction(exitY: ey, rows: world.map.rows);
    final tx = ex + 0.5;
    final ty = ey + 0.5 + dir * BossPreview.distanceTiles;
    if (!_inView(tx, ty, pad: 2)) return;
    // Slow breathing so it reads as alive, not a prop. Still on reduced VFX.
    final breathe = reducedVfx ? 0.0 : math.sin(visualFrame * 0.05);
    final c = Offset(
      originX + tx * tile,
      originY + ty * tile + breathe * tile * 0.04,
    );
    final size = tile * BossPreview.scale * (1 + breathe * 0.02);
    canvas.drawOval(
      Rect.fromCenter(
        center: c + Offset(0, size * 0.42),
        width: size * 0.8,
        height: size * 0.22,
      ),
      _fill(const Color(0x66000000)),
    );
    _drawImage(
      canvas,
      img,
      Rect.fromCenter(center: c, width: size, height: size),
      alpha: 0.9,
      // Near-black plum: a silhouette in the dusk palette.
      tint: const Color(0xFF3A2238),
    );
    if (!reducedVfx) {
      final glow = 0.55 + 0.45 * math.sin(visualFrame * 0.09);
      canvas.drawCircle(
        c + Offset(0, -size * 0.12),
        tile * 0.1,
        _fill(const Color(0xFFE8A040).withValues(alpha: 0.35 + 0.4 * glow)),
      );
    }
    if (_bossPreviewLabelTile != tile) {
      _bossPreviewLabelTile = tile;
      _bossPreviewLabel.text = TextSpan(
        text: BossPreview.label,
        style: GameTheme.pixelCached(
          size: math.max(GameTheme.hudPixelComfort, tile * 0.34),
          color: const Color(0xEEE8A040),
        ),
      );
      _bossPreviewLabel.layout();
    }
    final labelY = dir < 0
        ? c.dy - size / 2 - _bossPreviewLabel.height - 2
        : c.dy + size / 2 + 2;
    _bossPreviewLabel.paint(
      canvas,
      Offset(c.dx - _bossPreviewLabel.width / 2, labelY),
    );
  }

  void paintDungeonActors(
    Canvas canvas,
    double tile,
    double originX,
    double originY,
  ) {
    if (debugRecordCombatLabels) {
      debugPaintedActorRects = <Rect>[];
    }
    Offset center(double tx, double ty) =>
        Offset(originX + tx * tile, originY + ty * tile);

    void drawSprite(
      ui.Image image,
      Offset c,
      double scale, {
      double alpha = 1,
      Color? tint,
      bool flipX = false,
    }) {
      final s = tile * scale;
      final dst = Rect.fromCenter(center: c, width: s, height: s);
      if (debugRecordCombatLabels && scale >= 0.7) {
        debugPaintedActorRects.add(dst);
      }
      if (flipX) {
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.scale(-1, 1);
        canvas.translate(-c.dx, -c.dy);
        _drawImage(canvas, image, dst, alpha: alpha, tint: tint);
        canvas.restore();
      } else {
        _drawImage(canvas, image, dst, alpha: alpha, tint: tint);
      }
    }

    void drawBar(Offset c, int hp, int maxHp, double width, double scale) {
      final frac = maxHp <= 0 ? 0.0 : (hp / maxHp).clamp(0.0, 1.0);
      final barH = DungeonBarLayout.barHeight(tile);
      final top = DungeonBarLayout.top(centerY: c.dy, tile: tile, scale: scale);
      final left = c.dx - width / 2;
      final cb = SpatialCombat.colorblindMode;
      final Color fill;
      if (hp <= 0) {
        fill = cb ? const Color(0xFFD55E00) : const Color(0xFFE05050);
      } else if (frac <= 0.35) {
        fill = cb ? const Color(0xFFE69F00) : const Color(0xFFE87850);
      } else {
        fill = cb ? const Color(0xFF009E73) : GameTheme.gainGreen;
      }
      _actorBarPaint.color = const Color(0xAA000000);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, width, barH),
          const Radius.circular(1),
        ),
        _actorBarPaint,
      );
      _actorBarPaint.color = fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, width * frac, barH),
          const Radius.circular(1),
        ),
        _actorBarPaint,
      );
    }

    for (final enemy in world.enemies) {
      if (enemy.dormant || !_inView(enemy.x, enemy.y)) continue;
      final sprite = KenneyAssets.enemyFightSprite(
        role: enemy.role,
        archetype: enemy.archetype,
        assetIndex: enemy.assetIndex,
        dungeonId: dungeonId,
      );
      final spriteIndex = KenneyAssets.enemySpriteCatalog.indexOf(sprite);
      final img = enemies.isEmpty
          ? null
          : enemies[(spriteIndex < 0 ? enemy.assetIndex : spriteIndex).clamp(
              0,
              enemies.length - 1,
            )];
      if (img == null) continue;
      final flash = enemy.attackFlash;
      final hit = enemy.hitFlash;
      final isBoss = enemy.role == EnemyRole.boss;
      final isElite = enemy.role == EnemyRole.elite;
      final zoneTint = DungeonEnvironment.projectileTint(dungeonId);
      var c = center(enemy.x, enemy.y);
      final scale =
          (isBoss ? 1.02 : (isElite ? 0.84 : 0.86)) *
          (1 + flash * 0.18 + hit * 0.12);
      final moving = enemy.vx.abs() > 0.05 || enemy.vy.abs() > 0.05;
      if (moving && enemy.isAlive) {
        final phase = HeroAnimController.walkPhase(
          visualFrame,
          offset: (enemy.id.hashCode.abs() % 100) / 100,
          pace: FightReadPace.pace.toDouble(),
        );
        c += CharacterVisualPainter.clipMotion(
          HeroAnimKind.walk,
          phase,
          tile * scale,
        );
      }
      if (isBoss && enemy.isAlive) {
        canvas.drawCircle(
          c,
          tile * 0.58,
          Paint()..color = const Color(0x55000000),
        );
        canvas.drawCircle(
          c,
          tile * 0.52,
          Paint()
            ..color = zoneTint.withValues(alpha: 0.85)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.8, tile * 0.07),
        );
      }
      final deathT = _EnemyDeath.progress(
        id: enemy.id,
        dead: !enemy.isAlive,
        frame: visualFrame,
      );
      if (!enemy.isAlive && deathT >= 1) continue;
      if (!enemy.isAlive) {
        c += Offset(0, deathT * tile * 0.42);
      }
      if (isElite && enemy.isAlive) {
        canvas.drawCircle(
          c,
          tile * 0.46,
          Paint()
            ..color = const Color(0xFFFFD070)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.6, tile * 0.06),
        );
      }
      if (enemy.telegraphTimer > 0 && enemy.isAlive) {
        final wind = (enemy.telegraphTimer / 1.55).clamp(0.15, 1.0);
        canvas.drawCircle(
          c,
          tile * (0.7 + (1 - wind) * 0.25),
          Paint()
            ..color = const Color(
              0xCCFF5030,
            ).withValues(alpha: 0.35 + wind * 0.4)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(2.2, tile * 0.08),
        );
      }
      drawSprite(
        img,
        c,
        scale,
        alpha: enemy.isAlive ? 1 : (1 - deathT).clamp(0.0, 1.0),
      );
      if (hit > 0.02 && (enemy.isAlive || hit >= 0.25)) {
        final r = tile * (isBoss ? 0.42 : 0.34) * (0.55 + hit);
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..color = zoneTint.withValues(alpha: 0.55 * hit.clamp(0.0, 1.0)),
        );
        if (hit >= 0.25) {
          canvas.drawCircle(
            c,
            r * 0.9,
            Paint()
              ..color = const Color(
                0xE6FFFFFF,
              ).withValues(alpha: (0.55 * hit).clamp(0.0, 0.8)),
          );
        }
      }
      if (enemy.isAlive &&
          enemy.fireCooldown > 0 &&
          enemy.fireCooldown < 0.45 &&
          enemy.attackCooldown > 0) {
        final wind = (1.0 - (enemy.fireCooldown / 0.45)).clamp(0.0, 1.0);
        final reach = isBoss ? 0.72 : (isElite ? 0.5 : 0.38);
        final job = switch (enemy.archetype) {
          EnemyArchetype.swarm => const Color(0xFFE8E040),
          EnemyArchetype.brute => const Color(0xFFE07040),
          EnemyArchetype.tank => const Color(0xFFE8C060),
          EnemyArchetype.ranged => const Color(0xFF40C8E8),
          EnemyArchetype.glass => const Color(0xFFE060C0),
          EnemyArchetype.support => const Color(0xFF70E090),
        };
        final tell = Color.lerp(job, zoneTint, 0.22)!;
        canvas.drawCircle(
          c,
          tile * (reach + wind * (isBoss ? 0.28 : 0.12)),
          Paint()
            ..color = tell.withValues(alpha: 0.35 + wind * 0.45)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(
              isBoss ? 2.4 : 1.6,
              tile * (isBoss ? 0.09 : 0.05),
            ),
        );
      }
      if (flash > 0.02) {
        canvas.drawCircle(
          c,
          tile * 0.35 * flash,
          Paint()..color = const Color(0x66FFE8A0),
        );
      }
      if (enemy.isAlive) {
        if (enemy.livingBombTimer > 0) {
          final pulse = 0.85 + 0.15 * math.sin(enemy.livingBombTimer * 10);
          canvas.drawCircle(
            c,
            tile * 0.5 * pulse,
            Paint()..color = const Color(0x66FF5020),
          );
          canvas.drawCircle(
            c,
            tile * 0.5 * pulse,
            Paint()
              ..color = const Color(0xCCFF7030)
              ..style = PaintingStyle.stroke
              ..strokeWidth = math.max(1.5, tile * 0.07),
          );
          // Fuse spark
          canvas.drawCircle(
            Offset(c.dx, c.dy - tile * 0.42),
            tile * 0.1,
            Paint()..color = const Color(0xFFFFF0A0),
          );
        }
        if (enemy.sunderStacks > 0 && enemy.sunderTimer > 0) {
          canvas.drawCircle(
            c,
            tile * 0.4,
            Paint()
              ..color = const Color(0x88C0A070)
              ..style = PaintingStyle.stroke
              ..strokeWidth = math.max(1.2, tile * 0.05),
          );
        }
        if (enemy.rootTimer > 0) {
          canvas.drawCircle(
            c,
            tile * 0.36,
            Paint()..color = const Color(0x6680D0FF),
          );
          // Stun stars
          for (var i = 0; i < 3; i++) {
            final a = enemy.rootTimer * 4 + i * 2.1;
            canvas.drawCircle(
              Offset(
                c.dx + math.cos(a) * tile * 0.42,
                c.dy + math.sin(a) * tile * 0.28 - tile * 0.35,
              ),
              tile * 0.07,
              Paint()..color = const Color(0xFFFFF0A0),
            );
          }
        }
        if (showAuras && enemy.enrageTimer > 0) {
          final pulse = 0.9 + 0.1 * math.sin(enemy.enrageTimer * 12);
          canvas.drawCircle(
            c,
            tile * 0.52 * pulse,
            Paint()
              ..color = const Color(0xAAFF3030)
              ..style = PaintingStyle.stroke
              ..strokeWidth = math.max(2, tile * 0.08),
          );
          canvas.drawCircle(
            c,
            tile * 0.28,
            Paint()..color = const Color(0x44FF5020),
          );
        }
        if (SpatialCombat.alwaysShowEnemyHp || enemy.hp < enemy.maxHp) {
          drawBar(c, enemy.hp, enemy.maxHp, tile * 0.85, scale);
        }
      }
    }

    var castLabelsPainted = 0;
    const maxCastLabels = 2;
    for (final hero in world.heroes) {
      final idx = hero.assetIndex
          .clamp(0, math.max(0, party.length - 1))
          .toInt();
      final partyHero = party.isEmpty ? null : party[idx];
      final flash = hero.attackFlash;
      final shown = hero.picturePoint();
      var c = center(shown.x, shown.y);
      // Prefer smoothed face aim; fall back to attack punch aim.
      final aimX = (hero.faceAimX != 0 || hero.faceAimY != 0)
          ? hero.faceAimX
          : hero.attackAimX;
      final aimY = (hero.faceAimX != 0 || hero.faceAimY != 0)
          ? hero.faceAimY
          : hero.attackAimY;
      // Melee lunge toward the target while attacking (warrior especially).
      if (flash > 0.02 && (aimX != 0 || aimY != 0)) {
        final adx = aimX - shown.x;
        final ady = aimY - shown.y;
        final alen = math.sqrt(adx * adx + ady * ady);
        if (alen > 0.05) {
          final punch = hero.heroRole == HeroRole.warrior ? 0.38 : 0.22;
          c = Offset(
            c.dx + (adx / alen) * tile * punch * flash,
            c.dy + (ady / alen) * tile * punch * flash,
          );
        }
      } else if (aimX != 0 || aimY != 0) {
        // Tiny lean toward facing so idle kits don't look glued forward.
        final adx = aimX - shown.x;
        final ady = aimY - shown.y;
        final alen = math.sqrt(adx * adx + ady * ady);
        if (alen > 0.08) {
          c = Offset(
            c.dx + (adx / alen) * tile * 0.06,
            c.dy + (ady / alen) * tile * 0.04,
          );
        }
      }
      final flipX = (aimX - shown.x) < -0.15;
      final alpha = hero.isAlive ? 1.0 : 0.25;
      final paintAlpha = hero.vanishTimer > 0 ? 0.35 : alpha;
      var scale = 0.95;
      if (partyHero != null) {
        paintStanceBodyMark(canvas, c, tile, partyHero.specId);
        final moving = hero.vx.abs() > 0.05 || hero.vy.abs() > 0.05;
        final dead = !hero.isAlive;
        final showHit =
            !dead &&
            _HitPose.hold(
              id: hero.id,
              simHit: hero.hitFlash > 0.02,
              frame: visualFrame,
              pace: FightReadPace.pace,
            );
        final signals = HeroAnimSignals(
          moving: moving,
          attacking: flash > 0.02,
          casting: hero.castFlash > 0.02 || hero.castingTimer > 0.05,
          hit: showHit,
          dead: dead,
          blocking: hero.shieldBlockTimer > 0,
          attackFlash: flash,
          castFlash: hero.castFlash,
          hitFlash: hero.hitFlash,
          abilityName: hero.animAbility?.name,
          poseTime: _PoseContinuity.shown(hero.id, hero.poseTime, showHit),
          poseHold: hero.poseHold,
          deathProgress: _DeathClip.progress(
            id: hero.id,
            dead: dead,
            frame: visualFrame,
          ),
        );
        final walkPhase = presentationCalm
            ? 0.0
            : HeroAnimController.walkPhase(
                visualFrame,
                offset: (hero.partyIndex ?? idx) * 0.37,
                pace: FightReadPace.pace.toDouble(),
              );
        var anim = HeroAnimController.snapshot(signals, walkPhase: walkPhase);
        if (anim.kind == HeroAnimKind.hit) {
          final flinch = switch (BodyFamilyCatalog.familyFor(partyHero)) {
            BodyFamily.warrior => 'hit',
            BodyFamily.rogue => 'hitRogue',
            BodyFamily.mage => 'hitMage',
            BodyFamily.healer => 'hitHealer',
          };
          anim = HeroAnimPose(
            kind: anim.kind,
            frame: anim.frame,
            locked: anim.locked,
            progress: anim.progress,
            blocking: anim.blocking,
            abilityName: flinch,
          );
        }
        // Unique form PNG (Druid forms) → owned paper-doll → class PNG.
        // Shadow is the priest doll with a purple cloth tint.
        final useFormSprite = CustomAssets.hasUniqueHeroSprite(
          partyHero.specId,
        );
        final formImg = useFormSprite ? heroesBySpec[partyHero.specId] : null;
        final bodyPath = BodyFamilyCatalog.assetFor(partyHero, anim.kind);
        ui.Image? bodyImg = useFormSprite ? null : bodyByPath[bodyPath];
        final usingOwnedBody = bodyImg != null;
        Color? tint;
        if (bodyImg == null && formImg == null) {
          bodyImg =
              heroesBySpec[partyHero.specId] ??
              heroesByClass[HeroIdentity.spriteClassFor(partyHero.specId)];
          final argb = HeroIdentity.tintArgb(partyHero.specId);
          if (argb != null) tint = Color(argb);
        }
        bodyImg ??= heroes[hero.assetIndex.clamp(0, heroes.length - 1)];
        // Form sprites are 96px. Owned bodies share one fight size, then
        // plate reads a little broader than leather. Forms keep their PNG.
        final read = usingOwnedBody
            ? BodyFamilyCatalog.hudReadScale(
                BodyFamilyCatalog.familyFor(partyHero),
              )
            : 1.0;
        scale =
            (formImg != null
                ? 0.96
                : (usingOwnedBody
                      ? DungeonBarLayout.ownedBodyScale *
                            read *
                            DungeonBarLayout.ownedFightReadMul
                      : 0.92)) *
            (1 + flash * (hero.heroRole == HeroRole.warrior ? 0.32 : 0.2));
        if (partyHero.specId == HeroSpecId.demonology &&
            hero.combustionTimer > 0) {
          tint = const Color(0xFF8040C0);
          scale *= 1.12;
        }
        var motion = CharacterVisualPainter.clipMotion(
          anim.kind,
          anim.progress,
          tile * scale,
          flipX: flipX,
        );
        // A leash yank back to the tank is a fast slide. Soften the picture
        // only — the sim still owns the real position.
        if (hero.heroRole != HeroRole.warrior &&
            hero.heroRole != HeroRole.healer &&
            hero.vx.abs() + hero.vy.abs() > 2.2) {
          motion *= 0.45;
        }
        if (formImg != null) {
          // Persistent form bodies — no gear overlays (silhouette is the kit).
          // Same step bob as the paper doll so a walk is not a frozen PNG.
          drawSprite(
            formImg,
            c + motion,
            scale,
            alpha: paintAlpha,
            flipX: flipX,
          );
        } else if (bodyImg != null) {
          if (usingOwnedBody) {
            final ownedPose = CharacterVisualPoseCache.resolve(
              heroId: hero.id,
              hero: partyHero,
              anim: anim,
              flipX: flipX,
              partyIndex: idx,
              owned: true,
            );
            var drew = false;
            if (LpcWarriorPaperdollFlags.fightEnabled &&
                LpcFrameCatalog.drawsHeroInFight(partyHero)) {
              drew = LpcFightPainter.paint(
                canvas,
                c,
                tile * scale,
                pose: ownedPose,
                images: bodyByPath,
                hero: partyHero,
                alpha: paintAlpha,
              );
            }
            if (!drew) {
              drew = HeroRigPainter.paintOwned(
                canvas,
                c,
                tile * scale,
                body: bodyImg,
                images: bodyByPath,
                pose: ownedPose,
                alpha: paintAlpha,
                heroId: hero.id,
                spreadFrames: true,
                frameToken: visualFrame,
                allowStillDoll: false,
              );
            }
            if (!drew) {
              final standIn =
                  heroesBySpec[partyHero.specId] ??
                  heroesByClass[HeroIdentity.spriteClassFor(partyHero.specId)];
              final argb = HeroIdentity.tintArgb(partyHero.specId);
              drawSprite(
                standIn ?? bodyImg,
                c,
                standIn == null
                    ? scale
                    : 0.95 *
                          (1 +
                              flash *
                                  (hero.heroRole == HeroRole.warrior
                                      ? 0.32
                                      : 0.2)),
                alpha: paintAlpha,
                tint: argb == null ? tint : Color(argb),
                flipX: flipX,
              );
            }
          } else {
            drawSprite(
              bodyImg,
              c,
              scale,
              alpha: paintAlpha,
              tint: tint,
              flipX: flipX,
            );
          }
        } else {
          final img = heroes[hero.assetIndex.clamp(0, heroes.length - 1)];
          if (img != null) {
            final scale =
                0.95 *
                (1 + flash * (hero.heroRole == HeroRole.warrior ? 0.32 : 0.2));
            drawSprite(img, c, scale, alpha: paintAlpha, flipX: flipX);
          }
        }
      }
      // WoW-style persistent auras
      if (showAuras && hero.iceBlockTimer > 0) {
        canvas.drawCircle(
          c,
          tile * 0.62,
          Paint()..color = const Color(0x2840B0FF),
        );
        canvas.drawCircle(
          c,
          tile * 0.62,
          Paint()
            ..color = const Color(0x66A0E8FF)
            ..style = PaintingStyle.stroke
            ..strokeWidth = _KitAuraRing.strokeW(tile, 0.042),
        );
      }
      // Power Word: Shield — physical bubble around the target (WoW-style).
      if (showAuras && hero.absorbShield > 0) {
        final pulse =
            0.92 + 0.08 * math.sin(hero.x * 3 + hero.absorbShield * 0.2);
        final br = tile * 0.72 * pulse;
        // Soft filled dome
        canvas.drawCircle(c, br, Paint()..color = const Color(0x2248A0E8));
        canvas.drawCircle(
          c,
          br * 0.82,
          Paint()..color = const Color(0x1440B0FF),
        );
        // Outer rim
        canvas.drawCircle(
          c,
          br,
          Paint()
            ..color = const Color(0x8890D8FF)
            ..style = PaintingStyle.stroke
            ..strokeWidth = _KitAuraRing.strokeW(tile, 0.045),
        );
        // Specular highlight (top-left) like a glass bubble
        canvas.drawArc(
          Rect.fromCircle(
            center: c.translate(-br * 0.15, -br * 0.2),
            radius: br * 0.55,
          ),
          -2.4,
          1.2,
          false,
          Paint()
            ..color = const Color(0x44F0FFFF)
            ..style = PaintingStyle.stroke
            ..strokeWidth = _KitAuraRing.strokeW(tile, 0.026)
            ..strokeCap = StrokeCap.round,
        );
      }
      if (showAuras && hero.combustionTimer > 0) {
        canvas.drawCircle(
          c,
          tile * 0.5,
          Paint()
            ..color = const Color(0x44FF5020)
            ..style = PaintingStyle.stroke
            ..strokeWidth = _KitAuraRing.strokeW(tile, 0.032),
        );
      }
      if (showAuras && hero.painSuppressionTimer > 0) {
        canvas.drawCircle(
          c,
          tile * 0.52,
          Paint()
            ..color = const Color(0x44FF8080)
            ..style = PaintingStyle.stroke
            ..strokeWidth = _KitAuraRing.strokeW(tile, 0.028),
        );
      }
      if (showAuras && hero.fortitudeTimer > 0) {
        canvas.drawCircle(
          c,
          tile * 0.44,
          Paint()
            ..color = const Color(0x30FFE8A0)
            ..style = PaintingStyle.stroke
            ..strokeWidth = _KitAuraRing.strokeW(tile, 0.024),
        );
      }
      if (showAuras && hero.bladeFlurryTimer > 0) {
        canvas.drawCircle(
          c,
          tile * 0.7,
          Paint()
            ..color = const Color(0x30FF8060)
            ..style = PaintingStyle.stroke
            ..strokeWidth = _KitAuraRing.strokeW(tile, 0.024),
        );
      }
      if (showAuras && hero.killingSpreeTimer > 0) {
        final pulse = 0.9 + 0.1 * math.sin(hero.killingSpreeTimer * 14);
        canvas.drawCircle(
          c,
          tile * 0.65 * pulse,
          Paint()
            ..color = const Color(0x44FF3030)
            ..style = PaintingStyle.stroke
            ..strokeWidth = _KitAuraRing.strokeW(tile, 0.036),
        );
      }
      if (showAuras && hero.powerInfusionTimer > 0) {
        canvas.drawCircle(
          c,
          tile * 0.58,
          Paint()
            ..color = const Color(0x44C070FF)
            ..style = PaintingStyle.stroke
            ..strokeWidth = _KitAuraRing.strokeW(tile, 0.032),
        );
        canvas.drawCircle(
          c,
          tile * 0.35,
          Paint()..color = const Color(0x1AE0A0FF),
        );
      }
      if (showAuras && hero.pomCharges > 0) {
        for (var i = 0; i < hero.pomCharges.clamp(0, 5); i++) {
          final a = hero.x + i * 1.25 + hero.pomCharges;
          canvas.drawCircle(
            Offset(
              c.dx + math.cos(a) * tile * 0.48,
              c.dy + math.sin(a) * tile * 0.48,
            ),
            tile * 0.08,
            Paint()..color = const Color(0xFFFFF0A0),
          );
        }
      }
      if (showAuras &&
          hero.innerFireActive &&
          hero.heroRole == HeroRole.healer) {
        canvas.drawCircle(
          c,
          tile * 0.38,
          Paint()
            ..color = const Color(0x30FFE8A0)
            ..style = PaintingStyle.stroke
            ..strokeWidth = _KitAuraRing.strokeW(tile, 0.024),
        );
      }
      if (showAuras && hero.sliceAndDiceTimer > 0) {
        canvas.drawCircle(
          c,
          tile * 0.46,
          Paint()
            ..color = const Color(0x44FFD070)
            ..style = PaintingStyle.stroke
            ..strokeWidth = _KitAuraRing.strokeW(tile, 0.024),
        );
      }
      if (showAuras && hero.sprintTimer > 0) {
        canvas.drawCircle(
          c,
          tile * 0.4,
          Paint()..color = const Color(0x22FFFFA0),
        );
      }
      if (showAuras && hero.shieldWallTimer > 0) {
        canvas.drawCircle(
          c,
          tile * 0.55,
          Paint()
            ..color = const Color(0x4490B8FF)
            ..style = PaintingStyle.stroke
            ..strokeWidth = _KitAuraRing.strokeW(tile, 0.036),
        );
      } else if (showAuras && hero.shieldBlockTimer > 0) {
        canvas.drawCircle(
          c,
          tile * 0.48,
          Paint()
            ..color = const Color(0x3A9AD0FF)
            ..style = PaintingStyle.stroke
            ..strokeWidth = _KitAuraRing.strokeW(tile, 0.028),
        );
      }
      if (showAuras && hero.lastStandTimer > 0) {
        canvas.drawCircle(
          c,
          tile * 0.6,
          Paint()
            ..color = const Color(0x44FFA040)
            ..style = PaintingStyle.stroke
            ..strokeWidth = _KitAuraRing.strokeW(tile, 0.036),
        );
      }
      // Generic kit buffTimers (shield / buff) when no dedicated aura fired.
      if (showAuras) {
        final shieldT = hero.buffTimers['shield'] ?? 0;
        final buffT = hero.buffTimers['buff'] ?? 0;
        final shrineT = hero.buffTimers['shrine'] ?? 0;
        if (shrineT > 0) {
          canvas.drawCircle(
            c,
            tile * 0.55,
            Paint()
              ..color = const Color(0x4470E0A0)
              ..style = PaintingStyle.stroke
              ..strokeWidth = _KitAuraRing.strokeW(tile, 0.028),
          );
        }
        if (shieldT > 0 &&
            hero.shieldBlockTimer <= 0 &&
            hero.shieldWallTimer <= 0 &&
            hero.absorbShield <= 0) {
          canvas.drawCircle(
            c,
            tile * 0.5,
            Paint()
              ..color = const Color(0x3A90C0FF)
              ..style = PaintingStyle.stroke
              ..strokeWidth = _KitAuraRing.strokeW(tile, 0.028),
          );
        }
        if (buffT > 0 &&
            hero.combustionTimer <= 0 &&
            hero.powerInfusionTimer <= 0) {
          canvas.drawCircle(
            c,
            tile * 0.46,
            Paint()
              ..color = const Color(0x33E0A060)
              ..style = PaintingStyle.stroke
              ..strokeWidth = _KitAuraRing.strokeW(tile, 0.024),
          );
        }
      }
      if (flash > 0.02) {
        canvas.drawCircle(
          c,
          tile * 0.42 * flash,
          Paint()
            ..color = hero.heroRole == HeroRole.warrior
                ? const Color(0x99FFE080)
                : const Color(0x77FFF0C0),
        );
      }
      if (hero.isAlive &&
          AbilityVfxPaint.showCastGlint(
            quality: vfxQuality,
            castFlash: hero.castFlash,
          )) {
        AbilityVfxPaint.paintCastGlint(canvas, c, tile, hero.castFlash);
      }
      if (hero.isAlive &&
          hero.castingTimer > 0.02 &&
          hero.pendingCastDef != null &&
          castLabelsPainted < maxCastLabels) {
        AbilityId? castId;
        for (final aid in AbilityId.values) {
          if (aid.name == hero.pendingCastDef) {
            castId = aid;
            break;
          }
        }
        final raw = castId == null
            ? null
            : ClassKits.defFor(castId)?.shortLabel;
        if (raw != null && raw.isNotEmpty) {
          castLabelsPainted++;
          final label = raw.length > 16 ? raw.substring(0, 16) : raw;
          final tp = _TileRoomPainter._floaterPainter;
          final size = math.max(GameTheme.hudPixel, tile * 0.28);
          tp.text = TextSpan(
            text: label,
            style: GameTheme.pixelCached(
              size: size,
              color: const Color(0xAAFFE08A),
            ),
          );
          tp.layout(maxWidth: tile * 2.2);
          tp.paint(canvas, Offset(c.dx - tp.width / 2, c.dy + tile * 0.42));
        }
      }
      if (hero.isAlive &&
          showGuide &&
          hero.castingTimer > 0.02 &&
          hero.castingDuration > 0.05) {
        final progress = (1.0 - (hero.castingTimer / hero.castingDuration))
            .clamp(0.0, 1.0);
        final ringR = tile * 0.52;
        final rect = Rect.fromCircle(center: c, radius: ringR);
        canvas.drawArc(
          rect,
          -math.pi / 2,
          math.pi * 2,
          false,
          Paint()
            ..color = const Color(0x55FFFFFF)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.5, tile * 0.06),
        );
        canvas.drawArc(
          rect,
          -math.pi / 2,
          math.pi * 2 * progress,
          false,
          Paint()
            ..color = const Color(0xEEFFE08A)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(2.2, tile * 0.09)
            ..strokeCap = StrokeCap.round,
        );
      }
      if (hero.isAlive) {
        drawBar(c, hero.hp, hero.effectiveMaxHp, tile * 0.8, scale);
      }
    }

    for (final pet in world.pets) {
      final flash = pet.attackFlash;
      final c = center(pet.x, pet.y);
      final isClass = pet.id.startsWith('classpet_');
      final isTemp = pet.id.startsWith('temppet_');
      final petPath = isClass || isTemp
          ? CustomAssets.petForCombatActorId(pet.id, pet.name)
          : CustomAssets.petForInstanceId(
              pet.id.startsWith('pet_') ? pet.id.substring(4) : pet.id,
            );
      final petImg = petsByPath[petPath];
      final ringArgb = isTemp
          ? 0xAA90D8FF
          : isClass
          ? 0xAA50E0A8
          : 0xAAFFE08A;
      canvas.drawCircle(
        c,
        tile * 0.4,
        Paint()
          ..color = Color(ringArgb)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.4, tile * 0.055),
      );
      final scale =
          (isClass
              ? 0.78
              : isTemp
              ? 0.72
              : 0.68) *
          (1 + flash * 0.22);
      drawSprite(petImg ?? coin, c, scale);
      if (flash > 0.02) {
        canvas.drawCircle(
          c,
          tile * 0.32 * flash,
          Paint()..color = const Color(0x66FFE8A0),
        );
      }
    }
  }
}

/// Ground mark so a stance or presence reads without a second body PNG.
void paintStanceBodyMark(
  Canvas canvas,
  Offset c,
  double tile,
  HeroSpecId spec,
) {
  if (!HeroIdentity.hasStanceBody(spec)) return;
  final color = Color(
    HeroIdentity.clothArgb(spec, colorblind: SpatialCombat.colorblindMode),
  );
  final feet = c + Offset(0, tile * 0.28);
  final fill = Paint()..color = color.withValues(alpha: 0.55);
  final stroke = Paint()
    ..color = color.withValues(alpha: 0.9)
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(1.5, tile * 0.06);
  switch (spec) {
    case HeroSpecId.arms:
      canvas.drawOval(
        Rect.fromCenter(center: feet, width: tile * 1.15, height: tile * 0.28),
        fill,
      );
    case HeroSpecId.fury:
      canvas.drawCircle(feet + Offset(-tile * 0.22, 0), tile * 0.12, fill);
      canvas.drawCircle(feet + Offset(tile * 0.22, 0), tile * 0.12, fill);
    case HeroSpecId.protection:
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: feet, width: tile * 0.7, height: tile * 0.34),
          const Radius.circular(2),
        ),
        stroke,
      );
    case HeroSpecId.blood:
      canvas.drawCircle(feet, tile * 0.22, fill);
    case HeroSpecId.frostDk:
      canvas.drawCircle(feet, tile * 0.26, stroke);
      canvas.drawCircle(feet, tile * 0.16, stroke);
    case HeroSpecId.unholy:
      for (final dx in [-0.2, 0.0, 0.2]) {
        canvas.drawCircle(feet + Offset(tile * dx, 0), tile * 0.08, fill);
      }
    default:
      break;
  }
}
