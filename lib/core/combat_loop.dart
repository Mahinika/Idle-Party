part of 'game_director.dart';

/// Dungeon clock (~60 Hz). Tick order stays on this path.
extension GameDirectorCombatLoop on GameDirector {
  /// A1: the first level in a new game gets its own beat. A longer freeze,
  /// a shake, the level sting and a banner that pops in. The usual
  /// LEVEL UP / ability tip queues behind it. Presentation only.
  void _presentFirstPowerMoment(
    GameState before, {
    required int pace,
    required int steps,
  }) {
    final line = FirstPowerMoment.line(
      levelsBefore: [for (final h in before.heroes) h.level],
      levelsAfter: [for (final h in _state.heroes) h.level],
      names: [for (final h in _state.heroes) h.shownName],
      ascensionLevel: before.ascensionLevel,
      bossVictories: before.bossVictories,
    );
    if (line == null) return;
    presentPower(line, life: FirstPowerMoment.bannerSeconds);
    pulseCombatShake(FirstPowerMoment.shake);
    if (_spatial != null &&
        BossHitStop.allow(
          pace: pace,
          debugScale: combatDebugScale,
          vfx: _state.vfxQuality,
          steps: steps,
        )) {
      _spatial!.hitStopSec = math.max(
        _spatial!.hitStopSec,
        FirstPowerMoment.holdSeconds,
      );
    }
  }

  void tickDungeonClock({int extraSteps = 0}) {
    if (_isLoading || !_state.inDungeon || _spatial == null) {
      return;
    }
    _maybeBossIntroSting();
    // Freeze sim while wipe modal is up (avoids toast/SFX spam).
    if (_awaitingWipeChoice) {
      return;
    }
    // Soft-pause while inventory / meta menus cover the fight.
    if (_uiPaused || _debugHoldCombat) {
      return;
    }
    // Hard pause while the app is backgrounded, or while resume credits the gap.
    if (_appPaused || _awayCreditInFlight) {
      return;
    }

    // Room changed externally (travel / ascend / restart)
    if (_battleToken != _state.battleNumber) {
      _rebuildSpatial();
    }

    final pace = SeasonPassPremium.clampCombatPace(
      _state.metaDepth,
      _state.combatPace,
    );
    final catchUp = extraSteps.clamp(0, 1);
    final steps = FightFrameBudget.steps(
      pace: pace,
      debugScale: combatDebugScale,
      catchUp: catchUp,
      lastSimMs: _lastCombatTickMs,
    );
    final tickWatch = Stopwatch()..start();
    var playedLoot = false;
    for (var step = 0; step < steps; step++) {
      if (_awaitingWipeChoice ||
          _uiPaused ||
          _appPaused ||
          _awayCreditInFlight ||
          !_state.inDungeon ||
          _spatial == null) {
        break;
      }
      if (_battleToken != _state.battleNumber) {
        _rebuildSpatial();
      }

      final dt =
          GameDirector._spatialDt *
          AdBoost.combatDtMul(_state.metaDepth) *
          (filmCaptureActive ? captureTimeScale : 1.0);
      final dtMs = (dt * 1000).round();

      final bossHpBefore = _livingBossHp(_spatial!);
      final result = SpatialCombat.step(_spatial!, _state, dt: dt);
      final before = _state;
      _spatial = result.world;
      _state = result.state;
      _noteTutorialFightDt(dtMs);
      // Keystone timer (idle-friendly; also advanced in offline catch-up).
      if (_state.keystoneRunActive) {
        _state = GameLogic.advanceKeystoneTimer(_state, dtMs);
      }
      if (_state.inRift) {
        _state = GameLogic.advanceRiftTimer(_state, dtMs);
        if (result.kills > 0) {
          _state = GameLogic.noteRiftKills(_state, result.kills);
        }
        final beforeGuardian = _state.riftGuardianActive;
        _state = GameLogic.maybeActivateRiftGuardian(_state);
        if (_state.riftGuardianActive && !beforeGuardian) {
          _rebuildSpatial();
        }
        final resolved = GameLogic.tryResolveRift(_state);
        if (resolved != null) {
          _state = resolved;
          _spatialTimer?.cancel();
          _spatialTimer = null;
          _spatial = null;
          _awaitingWipeChoice = false;
          final payoffs = LogicNotices.takeMetaPayoffs();
          if (payoffs.isNotEmpty) {
            showToast(payoffs.join(' · '), life: 3.0);
          } else {
            showToast(
              _state.metaDepth.riftBestTier > 0
                  ? 'Rift resolved · best R${_state.metaDepth.riftBestTier}'
                  : 'Rift ended',
              life: 3.0,
            );
          }
          _notifyShell();
          unawaited(_persistFlush());
          _syncSituationMusic();
          return;
        }
      }
      if (_state.inGreaterRift) {
        _state = GameLogic.advanceGreaterRiftTimer(_state, dtMs);
        if (result.kills > 0) {
          _state = GameLogic.noteGreaterRiftKills(_state, result.kills);
        }
        final beforeGuardian = _state.grGuardianActive;
        _state = GameLogic.maybeActivateGreaterRiftGuardian(_state);
        if (_state.grGuardianActive && !beforeGuardian) {
          _rebuildSpatial();
        }
        final resolved = GameLogic.tryResolveGreaterRift(_state);
        if (resolved != null) {
          _state = resolved;
          _spatialTimer?.cancel();
          _spatialTimer = null;
          _spatial = null;
          _awaitingWipeChoice = false;
          final payoffs = LogicNotices.takeMetaPayoffs();
          if (payoffs.isNotEmpty) {
            showToast(payoffs.join(' · '), life: 3.0);
          } else {
            showToast(
              _state.metaDepth.grBestTier > 0
                  ? 'Greater Rift · best GR${_state.metaDepth.grBestTier}'
                  : 'Greater Rift ended',
              life: 3.0,
            );
          }
          _notifyShell();
          unawaited(_persistFlush());
          _syncSituationMusic();
          return;
        }
      }
      // Only bank this-tick kill gold — clear-frame must not re-fold the room.
      // Kill gold is credited immediately below (survives wipe).
      // Credit kill gold immediately so wipe cannot erase floater "+Ng".
      if (result.goldFromKills > 0) {
        _state = GameLogic.creditCombatGold(_state, result.goldFromKills);
        _applyFunnelTick(FunnelAnalytics.onFirstReward(_state));
        _flushQuestReadyToast(life: 1.8);
      }
      _noteLifetimeGold(before, _state);
      // Count casts live; defer achievement scan to room clear / discrete events.
      if (result.abilityCasts > 0) {
        _state = _state.copyWith(
          metaDepth: _state.metaDepth.copyWith(
            lifetimeAbilityCasts:
                _state.metaDepth.lifetimeAbilityCasts + result.abilityCasts,
          ),
        );
      }
      _tickUiTimers(dt);
      _presentFirstPowerMoment(
        before,
        pace: pace,
        steps: steps,
      );
      _announceAbilityUnlocks(before, _state);
      _announceAchievementUnlocks(before, _state);
      if (result.critHits > 0 && _feelCritCooldown <= 0) {
        GameAudio.crit();
        _feelCritCooldown = 0.16;
        if (_spatial != null) {
          for (final e in _spatial!.enemies) {
            if (e.hitFlash > 0) {
              e.hitFlash = math.max(e.hitFlash, 0.32);
            }
          }
        }
      }
      if (_spatial != null && _spatial!.pendingCritHitStopSec > 0) {
        final pending = _spatial!.pendingCritHitStopSec;
        _spatial!.pendingCritHitStopSec = 0;
        if (CombatHitStop.allowCrit(
          pace: pace,
          debugScale: combatDebugScale,
          vfx: _state.vfxQuality,
          steps: steps,
          batterySaver: _state.metaDepth.roi2.batterySaver,
        )) {
          _spatial!.hitStopSec = math.max(_spatial!.hitStopSec, pending);
        }
      }
      if (result.kills > 0 && _feelKillCooldown <= 0) {
        GameAudio.kill();
        _feelKillCooldown = 0.22;
      }
      if (result.bigHits > 0 && _feelBigHitCooldown <= 0) {
        pulseCombatShake(CombatScreenPunch.strength);
        _feelBigHitCooldown = CombatScreenPunch.cooldownSec;
      }
      if (_spatial != null &&
          _bossDiedThisStep(bossHpBefore, _spatial!) &&
          BossHitStop.allow(
            pace: pace,
            debugScale: combatDebugScale,
            vfx: _state.vfxQuality,
            steps: steps,
          )) {
        _spatial!.hitStopSec = math.max(
          _spatial!.hitStopSec,
          BossHitStop.seconds,
        );
      }
      // Boss name card: one short shake when the banner appears.
      if (_spatial != null) {
        final w = _spatial!;
        w.calmFx = _state.metaDepth.roi2.batterySaver;
        if (w.bossBannerTimer > 0 && !w.bossIntroShaken) {
          w.bossIntroShaken = true;
          pulseCombatShake(BossFinale.introShake);
        }
      }
      // C1: the kill is an event — shake, then a beat of slow motion.
      if (_spatial != null && _bossDiedThisStep(bossHpBefore, _spatial!)) {
        pulseCombatShake(BossFinale.shake);
        if (BossFinale.allow(
          pace: pace,
          debugScale: combatDebugScale,
          vfx: _state.vfxQuality,
          steps: steps,
        )) {
          _spatial!.slowMoSec = BossFinale.slowSeconds;
        }
      }

      // Live auto-flask (same threshold as AFK): avg living HP < 35%.
      if (step == 0 &&
          GameLogic.canUseConsumable(_state) &&
          !_state.isPartyDefeated) {
        var livingCount = 0;
        var ratioSum = 0.0;
        for (final h in _state.heroes) {
          if (h.currentHp <= 0) continue;
          livingCount++;
          final maxHp = _state.effectiveHeroMaxHp(h);
          ratioSum += maxHp > 0 ? h.currentHp / maxHp : 0;
        }
        if (livingCount > 0 && ratioSum / livingCount < 0.35) {
          final hpBefore = <String, int>{
            for (final h in _state.heroes) h.id: h.currentHp,
          };
          final drank = GameLogic.useConsumable(_state);
          if (!identical(drank, _state)) {
            _state = drank;
            _spatial = SpatialCombat.syncPartyFromState(_spatial!, _state);
            final healed = <String>{
              for (final h in _state.heroes)
                if ((hpBefore[h.id] ?? h.currentHp) < h.currentHp) h.id,
            };
            SpatialCombat.spawnFlaskHealFx(
              _spatial!,
              reducedVfx: _state.reducedVfx,
              healedHeroIds: healed,
            );
            GameAudio.flask();
          }
        }
      }

      if (result.feelHits.isNotEmpty) {
        for (final hit in result.feelHits) {
          GameAudio.playCombatHit(hit);
        }
      }
      for (final launch in result.feelLaunches) {
        GameAudio.playLaunch(launch);
      }
      GameAudio.setEncounterHot(
        result.world.enemies.any((e) => e.hp > 0 && !e.dormant),
      );
      for (final cue in result.audioCues) {
        GameAudio.playCue(cue);
      }
      // C2: a better-than-worn find rings the equip bell once.
      final world = _spatial;
      if (world != null && world.pendingUpgradeFinds > 0) {
        world.pendingUpgradeFinds = 0;
        GameAudio.equip();
      }
      if (result.lootPickups > 0 && !playedLoot) {
        GameAudio.lootRarity(_bestNewLootRarity(before, result.state));
        playedLoot = true;
      }
      if (result.stairsOpened) {
        GameAudio.clear();
        GameAudio.noteFloorClear(_state.currentRoom.floorNumber);
        _state = GameLogic.healPartyAtStairs(_state);
        // Corner CLEAR + HOLD own the walk — no second center “congrats” yet.
        // E2: give the WATCH +1 TICKET chip a beat before the walk out.
        final exitWorld = _spatial;
        if (exitWorld != null &&
            AdOffer.holdForBossDown(
              _state,
              welcomeUp: offlineSummary != null,
              wipeUp: _awaitingWipeChoice,
            )) {
          exitWorld.exitHoldSec = math.max(
            exitWorld.exitHoldSec,
            AdOffer.bossDownHoldSeconds,
          );
        }
      }
      if (result.state.gearStash.length > _lastStashLen) {
        final moment = DropMoment.bestNew(
          before.gearStash,
          result.state.gearStash,
        );
        if (moment != null) presentDropMoment(moment);
        if (!playedLoot) {
          GameAudio.lootRarity(_bestNewLootRarity(before, result.state));
          playedLoot = true;
        }
        // Loot stays in BAG — equip via PARTY → AUTO EQUIP (not mid-fight).
      }
      final stashCap = GameLogic.maxGearStashFor(_state);
      var bagFullHandled = false;
      if (before.gearStash.length < stashCap &&
          _state.gearStash.length >= stashCap) {
        // Light auto-clean so salvage floaters don't spam every pickup.
        bagFullHandled = true;
        final beforeClean = _state.gearStash.length;
        _state = GameLogic.cleanBagJunk(
          _state,
          unstickBag: true,
          mergeFirst: true,
        );
        final cleanup = LogicNotices.takeBagCleanup();
        final cleared = beforeClean - _state.gearStash.length;
        final spend = cleanup.merged > 0
            ? ' · merged ${cleanup.merged} (-${cleanup.goldSpent}g)'
            : '';
        _toastBagCleanup(
          cleared > 0
              ? 'Bag cleared $cleared junk$spend — keep farming'
              : '${MenuAlerts.bagFullCombatLine(_state)}$spend',
          life: cleared > 0 ? 2.4 : 2.2,
        );
      }
      final cleanup = LogicNotices.takeBagCleanup();
      final line = cleanup.combatLine;
      if (line != null && !bagFullHandled) {
        _toastBagCleanup(line, life: 1.8);
      }
      _lastStashLen = _state.gearStash.length;

      _autosaveAccum += GameDirector._spatialDt;
      _persistIfAutosaveDue();

      if (result.partyWiped) {
        _spatialTimer?.cancel();
        _spatialTimer = null;
        GameAudio.wipe();
        GameAudio.noteWipe();
        // Panel owns the wipe copy — drop CLEAR/bag toast and the floor
        // CLEAR loot line so neither sits on the panel or the coach row.
        clearToast();
        uiFeedback.dropFloorClearLines();
        final spatial = _spatial;
        if (spatial != null) {
          _state = GameLogic.notePartyWipe(
            _state,
            WipeFightSnapshot.fromWorld(spatial),
          );
          DebugPlayLog.event(
            'wipe',
            'F${_state.currentRoom.floorNumber} · '
                'streak ${_state.wipeStreakCount} · '
                '${_state.wipeAdviceLine.isEmpty ? 'quiet' : _state.wipeAdviceLine}',
          );
          _state = SessionTelemetry.append(
            _state,
            'wipe',
            'F${_state.currentRoom.floorNumber}|'
                'streak${_state.wipeStreakCount}|'
                '${_state.wipeAdviceLine.isEmpty ? 'quiet' : _state.wipeAdviceLine}',
          );
          unawaited(
            AppAnalytics.partyWipe(
              dungeonId: _state.dungeonId,
              floor: _state.currentRoom.floorNumber,
              streak: _state.wipeStreakCount,
            ),
          );
        }
        if (_wearUpgradesAndFightOn()) return;
        // No WIPED toast — DungeonWipePanel + top HUD already say it.
        _awaitingWipeChoice = true;
        _armWipeAutoContinue();
        _notifyShell();
        return;
      }

      // Rift / GR Guardian phase replaces trash — do not floor-advance away.
      if (result.roomCleared &&
          !_state.riftGuardianActive &&
          !_state.grGuardianActive) {
        final floorNo = _state.currentRoom.floorNumber;
        final started = _floorStartedAt;
        if (started != null) {
          _lastFloorClearSec = DateTime.now()
              .difference(started)
              .inSeconds
              .clamp(1, 9999);
        }
        final wasTreasure = _spatial?.isTreasure ?? false;
        // Combat gold already credited per kill; treasure pays scaled chest budget.
        final gold = wasTreasure ? GameLogic.treasureGoldBudget(_state) : 0;
        final beforeDungeon = _state.highestDungeonCleared;
        final wasBoss = _state.currentRoom.type == RoomType.boss;
        final wasDaily = MetaSystems.isActiveDailyRun(_state);
        final beforeClear = _state;
        // Combat: kill gear already on pickup; floor fillers roll here.
        // Treasure: also rolls chest gear (skipLootRoll: false).
        _state =
            GameLogic.completeCurrentRoom(
              _state,
              goldGain: gold,
              skipLootRoll: _state.inGreaterRift || !wasTreasure,
            ).copyWith(
              lastUpdated: DateTime.now(),
              lastFloorClearSec: _lastFloorClearSec ?? _state.lastFloorClearSec,
            );
        _state = GameLogic.clearFarmTry(_state);
        _state = TutorialMachine.noteFloorClear(_state).state;
        _noteLifetimeGold(beforeClear, _state);
        if (_state.lifetimeGoldEarned > beforeClear.lifetimeGoldEarned) {
          _applyFunnelTick(
            FunnelAnalytics.onFirstReward(_state),
            persist: false,
          );
        }
        if (wasBoss) {
          final bossTick = FunnelAnalytics.onFirstBoss(_state);
          _applyFunnelTick(bossTick, persist: false);
          if (bossTick.events.isNotEmpty) {
            _state = _state.copyWith(
              metaDepth: WispGift.armAfterFirstBoss(_state.metaDepth),
            );
          }
          unawaited(
            AppAnalytics.bossClear(dungeonId: _state.dungeonId, floor: floorNo),
          );
          if (!_state.metaDepth.roi2.consentPrompted) {
            final fighting =
                _spatial?.enemies.any((e) => e.isAlive) ?? false;
            if (TutorialPresenter.card(_state) != null ||
                fighting ||
                !AdConsentTutorialGate.mayPresentConsent(_state)) {
              deferAdConsentUntilCalm();
            } else {
              _state = _state.copyWith(
                metaDepth: _state.metaDepth.copyWith(
                  roi2: _state.metaDepth.roi2.copyWith(consentPrompted: true),
                ),
              );
              unawaited(AdRewarded.presentConsentIfNeeded());
            }
          }
        }
        maybePresentDeferredAdConsent();
        if (wasDaily && _state.dailyClaimed && !beforeClear.dailyClaimed) {
          unawaited(
            AppAnalytics.dailyRunComplete(
              dungeonId: _state.dungeonId,
              floor: floorNo,
            ),
          );
        }
        // Floor gold / XP / drops stay in the bottom log. Toasts are unlocks.
        final leveledHeroes = <int>[];
        for (var i = 0; i < _state.heroes.length; i++) {
          final oldLevel = i < beforeClear.heroes.length
              ? beforeClear.heroes[i].level
              : 0;
          if (_state.heroes[i].level > oldLevel) leveledHeroes.add(i);
        }
        final leveled = leveledHeroes.isNotEmpty;
        if (wasBoss) {
          GameAudio.boss();
        }
        // Clear sting already played when stairs opened.
        _state = MetaSystems.evaluateAchievements(_state);
        final goldDelta = _state.gold - beforeClear.gold;
        final essDelta = _state.essence - beforeClear.essence;
        final xpDelta = (partyXpBank(_state) - _floorXpSnapshot).clamp(
          0,
          9999999,
        );
        final bestDrop = bestNewDropName(beforeClear, _state);
        var clearLine = floorClearRecap(
          floor: floorNo,
          gold: goldDelta,
          xp: xpDelta,
          essence: essDelta,
          gauntlet: beforeClear.inGauntlet,
          bestDrop: bestDrop,
        );
        if (leveled) {
          final name = _state.heroes[leveledHeroes.first].shownName;
          final extra = leveledHeroes.length - 1;
          final who = extra > 0 ? '$name +$extra leveled' : '$name leveled';
          if ((clearLine.length + who.length) < 72) {
            clearLine = '$clearLine · $who';
          }
          GameAudio.levelUp();
        }
        if (wasBoss && _state.inDungeon) {
          final nextBit = 'Next F${floorNo + 1}';
          if ((clearLine.length + nextBit.length) < 72) {
            clearLine = '$clearLine · $nextBit';
          }
        }
        final matGrants = LogicNotices.takeCraftMats();
        final floorLoot = LogicNotices.takeFloorLootLine();
        final floorEquip = LogicNotices.takeFloorEquipLine();
        final clearExtra = bestDrop == null ? (floorLoot ?? floorEquip) : null;
        if (clearExtra != null && (clearLine.length + clearExtra.length) < 70) {
          clearLine = '$clearLine · $clearExtra';
        }
        final payoffNotices = LogicNotices.takeMetaPayoffs();
        final questReady = _questReadyLine();
        if (questReady != null && (clearLine.length + questReady.length) < 72) {
          clearLine = '$clearLine · $questReady';
        }
        // Floor payoff is the bottom log. KEY still uses the one toast slot.
        // Materials get their own line so a long clear cannot hide the drop.
        for (final line in floorClearPayoffLines(
          clearLine: clearLine,
          matGrants: matGrants,
        )) {
          noteLoot(line);
        }
        final keyBanner = payoffNotices.cast<String?>().firstWhere(
          (n) =>
              n != null &&
              (n.contains('TIMED') || n.toLowerCase().contains('depleted')),
          orElse: () => null,
        );
        if (keyBanner != null) {
          final timed = keyBanner.contains('TIMED');
          presentClear(keyBanner, life: timed ? 4.0 : 3.6);
          final rest = payoffNotices.where((n) => n != keyBanner).toList();
          if (rest.isNotEmpty) {
            showToast(rest.join(' · '), life: 2.6);
          } else if (questReady != null) {
            showToast(questReady, life: 2.4);
          }
        } else if (payoffNotices.isNotEmpty) {
          showToast(payoffNotices.join(' · '), life: 2.6);
        }
        // Ability unlocks (not bare LEVEL UP) — one line if any.
        if (leveled) {
          final bits = <String>[];
          for (final i in leveledHeroes) {
            final hero = _state.heroes[i];
            final oldLevel = beforeClear.heroes[i].level;
            final unlocked = ClassKits.unlockedAtSpec(hero.specId, hero.level)
                .where(
                  (d) =>
                      d.unlockLevel > oldLevel && d.unlockLevel <= hero.level,
                );
            for (final ability in unlocked) {
              bits.add('${hero.shownName}: ${ability.shortLabel}');
            }
          }
          if (bits.isNotEmpty) {
            showToast(
              bits.length == 1
                  ? '${bits.first}!'
                  : '${bits.take(2).join(' · ')}!',
              life: 2.2,
            );
          }
        }
        _announceAchievementUnlocks(beforeClear, _state);
        // GEAR badge already shows upgrade count — no CLEAR-time toast spam.
        if (_state.highestDungeonCleared > beforeDungeon) {
          GameAudio.unlock();
          String? nextId;
          for (final d in DungeonCatalog.all) {
            if (d.number == _state.highestDungeonCleared + 1) {
              nextId = d.id;
              break;
            }
          }
          final zoneToast = nextId != null
              ? StoryLore.unlockedNextZone(nextId)
              : StoryLore.dungeonCleared(beforeClear.dungeonId);
          if (TutorialMachine.shouldDeferBossCelebrate(_state)) {
            deferBossCelebrate(zoneToast);
          } else {
            showToast(zoneToast, life: 3.0);
          }
          _lastHighestDungeon = _state.highestDungeonCleared;
        } else if (_state.highestDungeonCleared > _lastHighestDungeon) {
          _lastHighestDungeon = _state.highestDungeonCleared;
          showToast(StoryLore.dungeonCleared(beforeClear.dungeonId), life: 3.0);
        }
        if (_state.inDungeon) {
          _rebuildSpatial();
          _beginFloorClock();
        } else {
          _spatialTimer?.cancel();
          _spatial = null;
          _freezeRunIncome();
          if (beforeClear.dungeonMode == DungeonMode.push && wasBoss) {
            String? opened;
            if (_state.highestDungeonCleared > beforeDungeon) {
              for (final d in DungeonCatalog.all) {
                if (d.number == _state.highestDungeonCleared + 1) {
                  opened = d.id;
                  break;
                }
              }
            }
            final celebrate = StoryLore.bossNextLine(
              clearedId: beforeClear.dungeonId,
              nextDungeonId: opened,
            );
            if (TutorialMachine.shouldDeferBossCelebrate(_state)) {
              deferBossCelebrate(celebrate);
            } else {
              presentClear(celebrate, life: 2.8);
            }
          } else {
            showToast(
              StoryLore.dungeonCleared(beforeClear.dungeonId),
              life: 3.2,
            );
          }
        }
        _syncFightMusic();
        if (!_state.inDungeon) _syncSituationMusic();
        _bumpCombatFrame();
        // Boss clear leaves the cave in this same tick. Sync before the
        // shell paints, or town keeps the cave card and never shows TRAIN.
        _activateTutorial();
        if (!_state.inDungeon) {
          noteTutorialPromptCalm();
        }
        _notifyShell();
        unawaited(_persistFlush());
        return;
      }

      _bumpCombatFrame();
    }

    tickWatch.stop();
    _drainTutorialClock();
    final tutorialBefore = _state;
    final tutorialOutcome = TutorialMachine.sync(_state);
    if (!identical(tutorialOutcome.state, tutorialBefore) ||
        tutorialOutcome.events.isNotEmpty) {
      _state = tutorialOutcome.state;
      _emitTutorial(tutorialOutcome);
      unawaited(_persistFlush());
    }
    _lastCombatTickMs = tickWatch.elapsedMilliseconds;
    _noteFightBudget(_lastCombatTickMs);
    _logFightBudget(steps);

    _uiThrottle++;
    if (!_runIncomeFrozen && _state.inDungeon && _uiThrottle % 60 == 0) {
      _refreshRunGpm(DateTime.now().millisecondsSinceEpoch);
    }
    if (_state.inDungeon && _uiThrottle % 90 == 0) {
      _maybeAutoEquip();
    }
    _syncFightMusic();
    // Shell chrome (~10 Hz); map/HUD corners listen to [combatFrame] at 60 Hz.
    if (_uiThrottle % GameDirector._shellNotifyEvery == 0) {
      _notifyShell();
    }
  }

  void _logFightBudget(int steps) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now < _nextFightLogMs) return;
    _nextFightLogMs = now + 1000;
    DebugPlayLog.event(
      'fight',
      'sim=${_lastCombatTickMs}ms steps=$steps '
          'pace=${SeasonPassPremium.clampCombatPace(_state.metaDepth, _state.combatPace)} vfx=${_state.vfxQuality.name}',
    );
  }

  void _maybeBossIntroSting() {
    final world = _spatial;
    if (world == null || world.bossBannerTimer <= 0) return;
    if (_bossIntroHeard || world.bossBannerTimer < 2.0) return;
    _bossIntroHeard = true;
    GameAudio.bossIntro();
  }

  void _syncFightMusic() {
    if (!_state.inDungeon || _awaitingWipeChoice) return;
    GameAudio.syncBossFight(
      active: bossEncounterNow,
      floor: _state.currentRoom.floorNumber,
    );
  }
}

/// Party XP as a bank (filled pools plus the current bar).
int partyXpBank(GameState state) {
  var sum = 0;
  for (final hero in state.heroes) {
    var bank = hero.xp;
    final cap = hero.level.clamp(1, GameLogic.maxHeroLevel);
    for (var lv = 1; lv < cap; lv++) {
      bank += GameLogic.xpPoolForLevel(lv);
    }
    sum += bank;
  }
  return sum;
}

/// Clear line, then every craft material on its own line.
///
/// The loot log ellipsizes one row. A long clear used to drop the material
/// names entirely once the joined text passed 70 characters.
List<String> floorClearPayoffLines({
  required String clearLine,
  required List<String> matGrants,
}) {
  final lines = <String>[clearLine];
  final mats = ApexCraft.lootLineForGrants(matGrants);
  if (mats.isNotEmpty) lines.add(mats);
  return lines;
}

/// Short floor-clear line: gold, XP, and the best new drop.
String floorClearRecap({
  required int floor,
  required int gold,
  required int xp,
  int essence = 0,
  bool gauntlet = false,
  String? bestDrop,
}) {
  final bits = <String>[gauntlet ? 'Spire F$floor' : 'F$floor CLEAR'];
  if (gold > 0) bits.add('+${gold}g');
  if (xp > 0) bits.add('+$xp XP');
  if (essence > 0) bits.add('+$essence essence');
  final drop = bestDrop?.trim() ?? '';
  if (drop.isNotEmpty) {
    bits.add(drop.length > 22 ? '${drop.substring(0, 21)}…' : drop);
  }
  return bits.join(' · ');
}

/// Rarest piece that was not on the save before this clear.
String? bestNewDropName(GameState before, GameState after) {
  final old = <String>{
    for (final item in before.gearStash) item.id,
    for (final hero in before.heroes)
      for (final item in hero.equipped.values) item.id,
  };
  EquipmentItem? best;
  void consider(EquipmentItem item) {
    if (old.contains(item.id)) return;
    final current = best;
    if (current == null ||
        item.rarity.index > current.rarity.index ||
        (item.rarity.index == current.rarity.index &&
            item.effectiveItemLevel > current.effectiveItemLevel)) {
      best = item;
    }
  }

  for (final item in after.gearStash) {
    consider(item);
  }
  for (final hero in after.heroes) {
    for (final item in hero.equipped.values) {
      consider(item);
    }
  }
  if (best == null) return null;
  final name = best!.name.trim();
  return name.isEmpty ? best!.combatPopLabel : name;
}

Map<SpatialActor, int> _livingBossHp(SpatialWorld world) {
  return <SpatialActor, int>{
    for (final enemy in world.enemies)
      if (enemy.role.name == 'boss' && enemy.hp > 0) enemy: enemy.hp,
  };
}

bool _bossDiedThisStep(Map<SpatialActor, int> before, SpatialWorld world) {
  for (final enemy in before.keys) {
    if (!world.enemies.contains(enemy)) continue;
    if (enemy.hp <= 0) return true;
  }
  return false;
}

LootRarity _bestNewLootRarity(GameState before, GameState after) {
  final oldIds = <String>{for (final item in before.gearStash) item.id};
  var best = LootRarity.common;
  for (final item in after.gearStash) {
    if (oldIds.contains(item.id)) continue;
    if (item.rarity.index > best.index) best = item.rarity;
  }
  return best;
}
