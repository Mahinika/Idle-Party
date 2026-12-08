part of 'game_director.dart';

/// Opening another file while an unmatched copy is still on this device.
enum RecoverySlotOpen {
  /// Not a safe choice. Recovery stays up.
  refused,

  /// An existing file was loaded and saving is on.
  ready,

  /// Empty file. Party setup must save before any fight.
  needsNewGame,
}

int _lastDurableWriteMs = 0;
bool _saveFlushNow = false;

/// Last [GameState.lastUpdated] we logged [AppAnalytics.welcomeBack] for.
/// Stops a rebuild or a second credit pass from double-counting one return.
DateTime? _welcomeAnalyticsCreditFrom;

/// Save — extracted from GameDirector.
extension GameDirectorSave on GameDirector {
  void _persist({bool immediate = false}) {
    // Title-screen placeholder and boot-failure empty state must not overwrite
    // a real save (hub idle used to write after 25s).
    if (!_hasExistingSave) return;
    if (filmCaptureSuppressSave) {
      _saveChain = _saveChain.then((_) async => false);
      return;
    }
    if (_durableSaveBlocked) {
      _saveChain = _saveChain.then((_) async => false);
      return;
    }
    // Stamp before the write is queued. A dungeon save must carry the clock
    // of the wallet it stores, or a cold start replays live play as PUSH
    // essence. Done here, not inside the chain, so a test that rewinds the
    // clock after the flush is requested still owns that rewind.
    _noteInRunSaveClock();
    // Snapshot when this turn runs, not when it was queued, and write those
    // bytes. A later cloud install cannot be overwritten by a stale capture,
    // and a grant cannot change the bytes after this turn has read them.
    if (immediate) _saveFlushNow = true;
    final queued = _queuedPersistTurn;
    if (queued != null && identical(queued, _saveChain)) return;
    final token = ++_persistTurnSeq;
    void leaveQueue() {
      if (_queuedPersistToken != token) return;
      _queuedPersistToken = 0;
      _queuedPersistTurn = null;
    }

    _saveChain = _saveChain.then((_) async {
      if (_durableSaveBlocked) {
        leaveQueue();
        return false;
      }
      if (!immediate && !test_env.inFlutterTestProcess()) {
        while (!_saveFlushNow) {
          final wait = SaveFlushGate.delayMs(
            nowMs: DateTime.now().millisecondsSinceEpoch,
            lastWriteMs: _lastDurableWriteMs,
            immediate: false,
          );
          if (wait <= 0) break;
          await Future<void>.delayed(
            Duration(milliseconds: wait < 50 ? wait : 50),
          );
        }
      }
      _saveFlushNow = false;
      // From here a new request needs its own turn: this one has its bytes.
      leaveQueue();
      final snapshot = _stampCloudClock(_state);
      _state = snapshot;
      try {
        final ok = await _storage.save(snapshot);
        if (!ok) {
          DebugPlayLog.event('save', 'write failed: setString returned false');
          debugPrint('save failed: setString returned false');
          return false;
        }
        _lastDurableWriteMs = DateTime.now().millisecondsSinceEpoch;
        final lastGood = snapshot.metaDepth.roi2.lastGoodSnapshotMs;
        if (_lastDurableWriteMs - lastGood >= 30 * 60 * 1000) {
          await _storage.snapshotActiveSlot(snapshot);
          _state = _state.copyWith(
            metaDepth: _state.metaDepth.copyWith(
              roi2: _state.metaDepth.roi2.copyWith(
                lastGoodSnapshotMs: _lastDurableWriteMs,
              ),
            ),
          );
        }
        _rememberActiveSummary();
        PlayGamesBridge.notePartyPower(
          score: GameLogic.partyPowerScore(snapshot),
          partyName: snapshot.partyName,
        );
        if (!filmCaptureActive) {
          PlayGamesBridge.scheduleCloudUpload(snapshot);
          unawaited(PlayGamesBridge.flushPendingScores());
        }
        return true;
      } catch (e, st) {
        DebugPlayLog.event('save', 'write failed: $e');
        debugPrint('save failed: $e\n$st');
        CrashReport.recordNonFatal(e, st, reason: 'director_save:persist');
        return false;
      }
    });
    _queuedPersistTurn = _saveChain;
    _queuedPersistToken = token;
  }

  /// Every save goes through here. Besides the cloud stamp, this is the one
  /// place [GameState.lastUpdated] is held back from a clock set back: live
  /// actions stamp `DateTime.now()`, and a rewound stamp would pay the gap
  /// as time away once the clock is put right.
  GameState _stampCloudClock(GameState state) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final lastUpdated = ClockGuard.saveStamp(
      state.lastUpdated,
      nowMs: nowMs,
      floorMs: DayClock.laterMs(
        state.metaDepth.roi2.highestWallMs,
        _saveWallHighMs,
      ),
    );
    if (nowMs > _saveWallHighMs) _saveWallHighMs = nowMs;
    return state.copyWith(
      lastUpdated: lastUpdated,
      metaDepth: state.metaDepth.copyWith(
        cloudSaveUpdatedMs: PlayGamesScores.monotonicCloudStamp(
          previousMs: state.metaDepth.cloudSaveUpdatedMs,
          nowMs: DateTime.now().toUtc().millisecondsSinceEpoch,
        ),
      ),
    );
  }

  /// A cave save's [GameState.lastUpdated] is the moment this wallet was
  /// stored. A clock already ahead of now is left alone so a backward device
  /// clock cannot turn the gap into time away.
  void _noteInRunSaveClock() {
    if (!_state.inDungeon) return;
    final now = DateTime.now();
    if (!now.isAfter(_state.lastUpdated)) return;
    _state = _state.copyWith(lastUpdated: now);
  }

  void _persistIfAutosaveDue() {
    if (_autosaveAccum < GameDirector._autosaveIntervalSec) return;
    _autosaveAccum = 0;
    _persist();
  }

  /// One save mutation at a time. The action reads [_state] when it starts,
  /// after every earlier persist, grant, and cloud install has finished.
  Future<T> _enqueueSave<T>(Future<T> Function() action) {
    final done = Completer<T>();
    _saveChain = _saveChain.then((_) async {
      try {
        final value = await action();
        if (!done.isCompleted) done.complete(value);
        if (value is bool) return value;
        return true;
      } catch (e, st) {
        debugPrint('save turn failed: $e\n$st');
        CrashReport.recordNonFatal(e, st, reason: 'director_save:enqueue');
        _blockSaveRecovery(
          'Saving is paused. The last save was interrupted before it could be confirmed.',
        );
        if (!done.isCompleted) {
          if (false is T) {
            done.complete(false as T);
          } else {
            done.completeError(e, st);
          }
        }
        return false;
      }
    });
    return done.future;
  }

  /// False when this write did not land.
  Future<bool> _persistFlush() {
    _foldTutorialForSave();
    _persist();
    return _saveChain;
  }

  /// Shade swipe. Writes the live wallet and waits for the commit. Combat
  /// keeps ticking; a brief shade is not a Welcome Back.
  Future<bool> flushLifecycleWallet() {
    if (!_appPaused) _flushHubIdle();
    _persist(immediate: true);
    return _saveChain;
  }

  /// RESTORE PREVIOUS. Puts the active slot's previous copy back, and keeps
  /// the party it replaces as the new previous copy so a second tap undoes
  /// it. Paid ownership on either party is kept. Refused while saving is
  /// paused or this device has a file memory did not load.
  Future<bool> restorePreviousSave() {
    if (_durableSaveBlocked) return Future<bool>.value(false);
    return _enqueueSave(() => _restorePreviousTurn());
  }

  Future<bool> _restorePreviousTurn() async {
    if (_durableSaveBlocked || !_hasExistingSave) return false;
    if (_storage.hasUnprovenWrite) return false;
    if (await localReadBlocksMutation()) return false;
    if (await _slotJournalOpen(_storage.activeSlotIndex)) {
      _blockSaveRecovery(
        'Saving is paused. An unfinished copy is still on this device.',
      );
      return false;
    }
    final raw = await _storage.loadPreviousRaw();
    if (raw == null || raw.isEmpty) return false;
    final previous = GameLogic.importSaveJson(raw);
    if (previous == null) return false;
    final current = _state;
    final merged = PlayGamesScores.withKeptOwnership(
      chosen: previous,
      other: current,
    );
    var next = GameLogic.ensureShopHubOffer(
      GameLogic.ensureRogueHero(GameLogic.ensureWeeklyContract(merged)),
    );
    // The party this replaces becomes the previous copy. Autosave would
    // otherwise snapshot the restored party over it within one write.
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    next = _stampCloudClock(
      next.copyWith(
        metaDepth: next.metaDepth.copyWith(
          roi2: next.metaDepth.roi2.copyWith(lastGoodSnapshotMs: nowMs),
        ),
      ),
    );
    if (!await _storage.writePreviousRaw(GameLogic.exportSaveJson(current))) {
      return false;
    }
    _saveEpoch++;
    PlayGamesBridge.invalidateUploads();
    final saved = await _storage.save(next);
    if (!saved) {
      // The live slot still holds the current party. Put the old previous
      // copy back so a failed restore does not lose it.
      if (!_storage.hasUnprovenWrite) {
        await _storage.writePreviousRaw(raw);
      }
      return false;
    }
    _lastDurableWriteMs = nowMs;
    _applyCommittedRestore(next, toast: 'Previous save restored');
    _saveSlots = await _storage.listSlots();
    _syncHubIdleTimer();
    _directorNotify();
    return true;
  }

  void _applyFunnelTick(FunnelTick tick, {bool persist = true}) {
    if (identical(tick.state, _state) && tick.events.isEmpty) return;
    _state = tick.state;
    for (final hit in tick.events) {
      unawaited(
        AppAnalytics.logEvent(hit.name, hit.params.isEmpty ? null : hit.params),
      );
    }
    if (persist && _hasExistingSave) {
      unawaited(_persistFlush());
    }
  }

  void _noteFunnelSession({required bool newInstall, DateTime? now}) {
    final clock = now ?? DateTime.now();
    if (_funnelSessionReadyMs == 0) {
      _funnelSessionReadyMs = clock.millisecondsSinceEpoch;
      AppAnalytics.markSessionStart();
    }
    final tick = newInstall
        ? FunnelAnalytics.onNewInstall(_state, clock)
        : FunnelAnalytics.onExistingSession(_state, clock);
    _applyFunnelTick(tick, persist: false);
    // Resume past midnight updates days_since_install without a new
    // session_start. Firebase already logs session_start.
    _syncMeasurementUser();
  }

  void _noteAppColdStart() {
    if (_appColdStartLogged) return;
    _appColdStartLogged = true;
    final now = DateTime.now();
    final days =
        OnboardingFunnel.daysSince(now) ??
        AnalyticsEvents.daysSinceInstallMs(
          _state.metaDepth.funnelInstallMs,
          now,
        );
    unawaited(AppAnalytics.appColdStart(daysSinceInstall: days));
    _syncMeasurementUser();
    _syncMeasurementContext();
  }

  void _syncMeasurementUser() {
    final now = DateTime.now();
    unawaited(
      AppAnalytics.syncMeasurementUser(
        installCohort: OnboardingFunnel.cohortUtc(),
        daysSinceInstall: OnboardingFunnel.daysSince(now),
        adFree: _state.metaDepth.adFree,
        seasonPass: _state.metaDepth.paidSeasonPass,
      ),
    );
  }

  void _noteFreshInstallLaunch() {
    unawaited(AppAnalytics.logOnboardingOnce(OnboardingFunnel.launch));
    _syncMeasurementUser();
  }

  void _syncMeasurementContext() {
    final zone = _state.inDungeon ? _state.dungeonId : 'hub';
    AppAnalytics.syncCrashContext(
      zoneId: zone,
      appVersion: BuildStamp.versionLabel(ChangelogCatalog.currentVersion),
    );
  }

  /// A reinstall or a new phone gets the Auto Backup files back, not the
  /// save slots. Hold the mirror so the first save of a new game does not
  /// replace a file the player has not been offered.
  Future<void> _scanDeviceBackups() async {
    final found = <SaveSlotSummary>[];
    try {
      for (var slot = 0; slot < GameStorage.slotCount; slot++) {
        final raw = await _storage.loadDeviceBackup(slot);
        if (raw == null || raw.isEmpty) continue;
        final summary = SaveSlotSummary.fromBlob(slot, raw);
        if (summary.corrupt) continue;
        found.add(summary);
      }
    } catch (error, stack) {
      debugPrint('device backup scan failed: $error\n$stack');
    }
    _deviceBackupSlots = List<SaveSlotSummary>.unmodifiable(found);
    _storage.holdDeviceBackupMirror(found.isNotEmpty);
  }

  /// Title "Restore device backup". Copies every readable Auto Backup file
  /// into its empty slot and opens the newest one. Refused when any slot
  /// already has a file, so it never replaces a save.
  Future<bool> restoreDeviceBackup() {
    if (_durableSaveBlocked) return Future<bool>.value(false);
    return _enqueueSave(() async {
      if (_durableSaveBlocked || _deviceBackupSlots.isEmpty) return false;
      final slots = await _storage.listSlots();
      if (slots.any((slot) => slot.occupied)) return false;
      int? open;
      var openStamp = -1;
      for (final summary in _deviceBackupSlots) {
        final raw = await _storage.loadDeviceBackup(summary.index);
        if (raw == null || raw.isEmpty) continue;
        final parsed = GameLogic.importSaveJson(raw, keepCombatRandom: true);
        if (parsed == null) continue;
        if (!await _storage.writeSlotRaw(summary.index, raw)) continue;
        final stamp = parsed.metaDepth.cloudSaveUpdatedMs;
        if (open == null || stamp > openStamp) {
          open = summary.index;
          openStamp = stamp;
        }
      }
      _saveSlots = await _storage.listSlots();
      if (open == null) {
        _directorNotify();
        return false;
      }
      _deviceBackupSlots = const [];
      _storage.holdDeviceBackupMirror(false);
      return _openSaveSlotTurn(open);
    });
  }

  /// Title START NEW over a device backup. Later saves mirror again.
  void declineDeviceBackup() {
    if (_deviceBackupSlots.isEmpty) return;
    _deviceBackupSlots = const [];
    _storage.holdDeviceBackupMirror(false);
    _directorNotify();
  }

  /// Title NEW GAME on an empty file. Ignored once [startNewGame] runs.
  void armNewGameSlot(int index) {
    _pendingNewGameSlot = index.clamp(0, GameStorage.slotCount - 1);
  }

  /// Point the next import / cloud write at [index] without loading it yet.
  ///
  /// Queued with grants and restores. Refused while recovery is unfinished
  /// so the import cannot land on a different file than the grant.
  Future<void> armImportSlot(int index) {
    return _enqueueSave<void>(() async {
      if (_durableSaveBlocked) return;
      final slot = index.clamp(0, GameStorage.slotCount - 1);
      if (await _slotBytesUnreadable(slot)) {
        _blockSaveRecovery(
          'Saving is paused. A save file could not be read. It was left untouched.',
        );
        return;
      }
      if (await _slotJournalOpen(slot) || await _slotJournalOpen(_activeSlot)) {
        _blockSaveRecovery(
          'Saving is paused. An unfinished copy is still on this device.',
        );
        return;
      }
      _slotBeforeImportArm = _activeSlot;
      await _storage.setActiveSlot(slot);
      if (_storage.activeSlotIndex != slot) {
        _slotBeforeImportArm = null;
        _importArmRejected = true;
        return;
      }
      _importArmRejected = false;
      _activeSlot = slot;
      if (!_saveSlots[slot].occupied) {
        _hasExistingSave = false;
      }
    });
  }

  /// Put the selection back when the clipboard import does not land.
  Future<void> _undoImportArm() async {
    final previous = _slotBeforeImportArm;
    _slotBeforeImportArm = null;
    if (previous == null || previous == _activeSlot) return;
    await _storage.setActiveSlot(previous);
    if (_storage.activeSlotIndex != previous) {
      _activeSlot = previous;
      _blockSaveRecovery(
        'Saving is paused. A save was not confirmed. Retry will not use the cached copy.',
      );
      return;
    }
    _activeSlot = previous;
    final raw = await _storage.loadActiveRaw();
    _hasExistingSave =
        raw != null &&
        raw.isNotEmpty &&
        GameLogic.importSaveJson(raw, keepCombatRandom: true) != null;
    _saveSlots = await _storage.listSlots();
    if (!_directorClosed) _directorNotify();
  }

  /// Slots whose bytes parse. Used when the active selection is empty or
  /// unreadable and another file is still there.
  ///
  /// [plainOnly] skips every journal. A record this build cannot finish
  /// is not a recovery target beside a healthy file.
  Future<void> _offerHealthySlots({bool plainOnly = false}) async {
    if (_saveRecoveryAmbiguous) return;
    final plain = <int>[];
    final replay = <int>[];
    for (var slot = 0; slot < GameStorage.slotCount; slot++) {
      if (plainOnly && slot == _storage.activeSlotIndex) continue;
      final raw = await _storage.loadSlotRaw(slot);
      if (raw == null || raw.isEmpty) continue;
      if (GameLogic.importSaveJson(raw, keepCombatRandom: true) == null) {
        continue;
      }
      if (await _slotJournalOpen(slot)) {
        if (!plainOnly && await _slotJournalCanFinish(slot)) {
          replay.add(slot);
        }
      } else {
        plain.add(slot);
      }
    }
    // A parsable file with no journal is the safe adopt. A journal is
    // offered only when that is the only readable file, and opening it
    // replays before any grant. Offering it beside a healthy file let a
    // later replay erase a receipt written after the pre-image was opened.
    final open = plain.isNotEmpty ? plain : replay;
    _healthySlotRecovery = open.isNotEmpty;
    _safeRecoverySlots = open;
    if (!_directorClosed) _directorNotify();
  }

  Future<bool> _slotJournalOpen(int slot) async {
    final phase = await _storage.loadExtra(GameStorage.journalKeyFor(slot));
    return phase != null;
  }

  Future<bool> _slotJournalCanFinish(int slot) {
    return SaveSwap.retryCouldFinish(_storage, slot: slot);
  }

  /// Stay blocked. A journal that can still be written keeps an empty
  /// escape list so the next retry can finish that write. A record this
  /// build cannot finish, known phase or not, leaves a readable file
  /// with no journal of its own openable. The owner is not offered, and
  /// neither path writes the journal, staging, or hold.
  Future<void> _pauseForUnresolvedJournal() async {
    _saveRecoveryAmbiguous = false;
    _blockSaveRecovery(
      'Saving is paused. An unfinished copy is still on this device. Retry keeps both copies.',
    );
    if (!await SaveSwap.retryCouldFinish(_storage)) {
      await _offerHealthySlots(plainOnly: true);
      return;
    }
    _healthySlotRecovery = false;
    _safeRecoverySlots = const [];
  }

  /// True when [slot] has bytes that do not parse. Does not delete them.
  Future<bool> _slotBytesUnreadable(int slot) async {
    final raw = await _storage.loadSlotRaw(slot);
    return raw != null &&
        raw.isNotEmpty &&
        GameLogic.importSaveJson(raw) == null;
  }

  void _blockSaveRecovery(String message) {
    _durableSaveBlocked = true;
    _saveRecoveryMessage = message;
    PlayGamesBridge.invalidateUploads();
    _spatialTimer?.cancel();
    _spatialTimer = null;
    _hubIdleTimer?.cancel();
    _hubIdleTimer = null;
    if (!_directorClosed) _directorNotify();
  }

  /// Read the durable file again and resume only when the journal is gone.
  Future<bool> retrySaveRecovery() async {
    final ok = await _retrySaveRecoveryTurn();
    // Purchases left unacknowledged while saving was paused can now be
    // granted and acknowledged before Play refunds them.
    if (ok && ShopBilling.billingReady) {
      unawaited(ShopStore.retryUnsavedPurchases());
    }
    return ok;
  }

  Future<bool> _retrySaveRecoveryTurn() {
    return _enqueueSave(() async {
      if (!_durableSaveBlocked) return true;
      final legacyUnassigned = await SaveSwap.migrateLegacyGlobalJournal(
        _storage,
      );
      if (legacyUnassigned) {
        // Same rule as boot. Recovery would finish the destination journal
        // and can replace a parked party the copy just refused.
        _saveRecoveryAmbiguous = true;
        await _refreshSafeRecoverySlots();
        _blockSaveRecovery(
          'Saving is paused. An unfinished copy could not be matched to one file. It was left untouched.',
        );
        return false;
      }
      final outcome = await SaveSwap.recover(_storage);
      if (outcome == SaveSwapOutcome.unresolved) {
        await _pauseForUnresolvedJournal();
        return false;
      }
      try {
        await _storage.reloadDurable();
      } catch (error, stack) {
        debugPrint('save recovery retry could not reload: $error\n$stack');
        CrashReport.recordNonFatal(
          error,
          stack,
          reason: 'director_save:recovery_reload',
        );
        _blockSaveRecovery(
          'Saving is paused. The device copy could not be read back.',
        );
        return false;
      }
      // A commit that returned false can still be the value reload() sees.
      // Confirm the live party with a commit that returns true. Do not
      // adopt the cached bytes in its place. When the selected slot is
      // not this director's slot, put the previous bytes back first.
      // Only then can the index commit, because a successful commit
      // writes the whole map.
      if (_storage.hasUnprovenWrite || _holdDirectorSlot) {
        if (_storage.activeSlotIndex != _activeSlot) {
          if (_storage.hasUnprovenWrite) {
            final restored = await _storage.retryUnprovenRestore();
            if (!restored || _storage.hasUnprovenWrite) {
              _blockSaveRecovery(
                'Saving is paused. A save was not confirmed. Retry will not use the cached copy.',
              );
              return false;
            }
          }
          await _storage.setActiveSlot(_activeSlot);
          if (_storage.activeSlotIndex != _activeSlot ||
              _storage.hasUnprovenWrite) {
            _holdDirectorSlot = true;
            _blockSaveRecovery(
              'Saving is paused. A save was not confirmed. Retry will not use the cached copy.',
            );
            return false;
          }
        }
        var confirmed = false;
        try {
          confirmed = await _storage.save(_state);
        } catch (error, stack) {
          debugPrint('unproven retry save failed: $error\n$stack');
          CrashReport.recordNonFatal(
            error,
            stack,
            reason: 'director_save:unproven_retry',
          );
        }
        if (!confirmed ||
            _storage.hasUnprovenWrite ||
            _storage.activeSlotIndex != _activeSlot) {
          _blockSaveRecovery(
            'Saving is paused. A save was not confirmed. Retry will not use the cached copy.',
          );
          return false;
        }
        _holdDirectorSlot = false;
        _durableSaveBlocked = false;
        _saveRecoveryMessage = '';
        _saveRecoveryAmbiguous = false;
        _healthySlotRecovery = false;
        _safeRecoverySlots = const [];
        _hasExistingSave = true;
        _saveSlots = await _storage.listSlots();
        _syncHubIdleTimer();
        ensureCombatLoop();
        _directorNotify();
        return true;
      }
      // The preference names the slot. Adopting its party without this
      // leaves the director on the constructor default.
      _activeSlot = _storage.activeSlotIndex;
      final raw = await _storage.loadActiveRaw();
      final parsed = raw == null ? null : GameLogic.importSaveJson(raw);
      if (parsed == null) {
        if (raw != null) {
          _blockSaveRecovery(
            'Saving is paused. A save file could not be read. It was left untouched.',
          );
          return false;
        }
        final slots = await _storage.listSlots();
        // A party already loaded, a file that does not parse, or a mirror
        // left beside an empty slot is not an empty phone.
        if (_hasExistingSave ||
            slots.any((slot) => slot.occupied) ||
            await _storage.hasUnadoptedCopy()) {
          _blockSaveRecovery(
            'Saving is paused. This device has a save that was not loaded. Retry leaves it untouched.',
          );
          await _offerHealthySlots();
          return false;
        }
        _holdDirectorSlot = false;
        _durableSaveBlocked = false;
        _saveRecoveryMessage = '';
        _saveRecoveryAmbiguous = false;
        _safeRecoverySlots = const [];
        _hasExistingSave = false;
        _phoneHadNoSaveAtBoot = true;
        _state = GameLogic.createInitialState();
        _saveSlots = slots;
        _syncHubIdleTimer();
        _directorNotify();
        return true;
      }
      _holdDirectorSlot = false;
      _durableSaveBlocked = false;
      _saveRecoveryMessage = '';
      _saveRecoveryAmbiguous = false;
      _safeRecoverySlots = const [];
      _hasExistingSave = true;
      await _installCaughtUp(parsed);
      _saveSlots = await _storage.listSlots();
      final displaced = await _storage.loadDisplacedSave();
      _hasDisplacedDeviceSave = displaced != null && displaced.isNotEmpty;
      _syncHubIdleTimer();
      ensureCombatLoop();
      _directorNotify();
      return true;
    });
  }

  /// Copy of the journal and every slot. Does not delete anything.
  Future<String> exportRecoveryRecords() async {
    final lines = StringBuffer();
    Future<void> put(String key, String? value) async {
      lines.writeln('--- $key ---');
      lines.writeln(value ?? '');
    }

    for (final key in [
      GameStorage.journalKey,
      GameStorage.stagingKey,
      GameStorage.holdKey,
      GameStorage.displacedKey,
      GameStorage.mirrorKey,
      GameStorage.legacyMirrorKey,
      GameStorage.mirrorCorruptKey,
      GameStorage.olderCopyKey(GameStorage.mirrorCorruptKey),
    ]) {
      await put(key, await _storage.loadExtra(key));
    }
    for (var slot = 0; slot < GameStorage.slotCount; slot++) {
      await put('slot_$slot', await _storage.loadSlotRaw(slot));
      await put(
        'slot_${slot}_corrupt',
        await _storage.loadExtra(GameStorage.slotCorruptKey(slot)),
      );
      await put(
        'slot_${slot}_corrupt_older',
        await _storage.loadExtra(
          GameStorage.olderCopyKey(GameStorage.slotCorruptKey(slot)),
        ),
      );
      if (slot == 0) continue;
      await put(
        'journal_$slot',
        await _storage.loadExtra(GameStorage.journalKeyFor(slot)),
      );
      await put(
        'staging_$slot',
        await _storage.loadExtra(GameStorage.stagingKeyFor(slot)),
      );
      await put(
        'hold_$slot',
        await _storage.loadExtra(GameStorage.holdKeyFor(slot)),
      );
      await put(
        'displaced_$slot',
        await _storage.loadExtra(GameStorage.displacedKeyFor(slot)),
      );
    }
    return lines.toString();
  }

  /// Open a slot that is not part of an unmatched journal.
  ///
  /// An existing file loads and saving turns on. An empty file only arms
  /// party setup. The global bytes stay, and play stays behind recovery
  /// until that new game has been saved. Slot 0 is refused while the
  /// journal exists.
  Future<RecoverySlotOpen> openSafeRecoverySlot(int index) {
    return _enqueueSave(() async {
      final healthy =
          _healthySlotRecovery && _safeRecoverySlots.contains(index);
      if (!healthy) {
        if (!_saveRecoveryAmbiguous || index <= 0) {
          return RecoverySlotOpen.refused;
        }
        await _refreshSafeRecoverySlots();
        if (!_safeRecoverySlots.contains(index)) {
          return RecoverySlotOpen.refused;
        }
      }
      if (await _slotJournalOpen(index)) {
        // Finish the journal before this slot can be played. Adopting the
        // pre-image and then replaying later would drop a grant that
        // landed in between. A journal that is still open stays closed.
        final outcome = await SaveSwap.recover(_storage, slot: index);
        if (outcome == SaveSwapOutcome.unresolved ||
            await _slotJournalOpen(index)) {
          return RecoverySlotOpen.refused;
        }
      }
      final raw = await _storage.loadSlotRaw(index);
      if (raw == null) {
        _pendingNewGameSlot = index;
        _pendingRecoveryNewGame = true;
        if (!_directorClosed) _directorNotify();
        return RecoverySlotOpen.needsNewGame;
      }
      final loaded = GameLogic.importSaveJson(raw);
      if (loaded == null) {
        _blockSaveRecovery(
          'Saving is paused. A save file could not be read. It was left untouched.',
        );
        return RecoverySlotOpen.refused;
      }
      await _storage.setActiveSlot(index);
      if (_storage.activeSlotIndex != index) {
        _blockSaveRecovery(
          'Saving is paused. A save was not confirmed. Retry will not use the cached copy.',
        );
        return RecoverySlotOpen.refused;
      }
      _activeSlot = index;
      _hasExistingSave = true;
      await _installCaughtUp(loaded);
      _holdDirectorSlot = false;
      _durableSaveBlocked = false;
      _saveRecoveryMessage = '';
      _saveRecoveryAmbiguous = false;
      _healthySlotRecovery = false;
      _safeRecoverySlots = const [];
      _pendingRecoveryNewGame = false;
      _pendingNewGameSlot = null;
      _saveSlots = await _storage.listSlots();
      _syncHubIdleTimer();
      ensureCombatLoop();
      _directorNotify();
      return RecoverySlotOpen.ready;
    });
  }

  /// Leave party setup. An in-flight START cannot continue into play.
  void cancelRecoveryNewGame() {
    _newGameEpoch++;
    _pendingRecoveryNewGame = false;
    if (_durableSaveBlocked) _pendingNewGameSlot = null;
  }

  Future<void> _refreshSafeRecoverySlots() async {
    final evidence = <String>{};
    for (final key in [
      GameStorage.stagingKey,
      GameStorage.holdKey,
      GameStorage.displacedKey,
    ]) {
      final value = await _storage.loadExtra(key);
      if (value != null && value.isNotEmpty) evidence.add(value);
    }
    final safe = <int>[];
    for (var slot = 1; slot < GameStorage.slotCount; slot++) {
      if (await _storage.loadExtra(GameStorage.journalKeyFor(slot)) != null) {
        continue;
      }
      final raw = await _storage.loadSlotRaw(slot);
      if (raw != null && evidence.contains(raw)) continue;
      safe.add(slot);
    }
    _safeRecoverySlots = safe;
  }

  /// Background pause. The returned future finishes when the wallet commit
  /// has returned, so a pause/hidden/detached transition does not drop the
  /// write on the floor. The paused flag is set before that wait.
  Future<void> setAppPaused(bool paused) async {
    if (_appPaused == paused) return;
    _appPaused = paused;
    if (paused) {
      final seconds = DateTime.now().difference(_foregroundSince).inSeconds;
      _foregroundSince = DateTime.now();
      if (seconds >= 15) {
        unawaited(AppAnalytics.sessionLength(seconds));
      }
      _pauseBackgroundLoops();
      _syncHubIdleTimer();
      // A pause during catch-up must not stamp or save the pre-credit wallet.
      final inflight = _awayCreditDone?.future;
      if (inflight != null) await inflight;
      _flushHubIdle();
      await _persistFlush();
      unawaited(_syncAwayReminders(backgrounded: true));
    } else {
      _foregroundSince = DateTime.now();
      _resumeBackgroundLoops();
      unawaited(_resumeFromBackground());
      // A grant that could not save earlier stays unacknowledged, and Play
      // refunds it after three days. Do not wait for the next cold start.
      if (!_durableSaveBlocked && ShopBilling.billingReady) {
        unawaited(ShopStore.retryUnsavedPurchases());
      }
    }
  }

  /// Stop wall-clock loops so a backgrounded process is not still ticking
  /// at 60 Hz. Spatial state stays so a warm resume does not rebuild the floor.
  void _pauseBackgroundLoops() {
    _spatialTimer?.cancel();
    _spatialTimer = null;
    _uiTimer?.cancel();
    _uiTimer = null;
  }

  void _resumeBackgroundLoops() {
    if (_isLoading || _directorClosed) return;
    _ensureUiTimer();
    if (enableSpatialLoop &&
        _state.inDungeon &&
        _spatial != null &&
        !_durableSaveBlocked) {
      _startSpatialLoop();
    }
  }

  /// Credit time spent backgrounded, then note the day-2 funnel.
  ///
  /// Cold start already does this in [boot]. A process Android kept alive
  /// used to skip it, so Welcome Back, the ping ask, and `d1_return` never ran.
  /// Live play slices long cave catch-up ([GameLogic.applyOfflineProgressAsync])
  /// so the frame stays paintable. The saved level stays up until that credit
  /// finishes, then one notify shows the caught-up party.
  ///
  /// Preview / tests use the synchronous path via [_simulateAwayProgress].
  Future<OfflineProgressResult> _simulateAwayProgress(
    GameState saved,
    Duration elapsed, {
    bool clockRolledBack = false,
    int? comebackAwaySec,
  }) {
    if (!enableSpatialLoop) {
      return Future.value(
        GameLogic.applyOfflineProgress(
          saved,
          elapsed,
          clockRolledBack: clockRolledBack,
          comebackAwaySec: comebackAwaySec,
        ),
      );
    }
    return GameLogic.applyOfflineProgressAsync(
      saved,
      elapsed,
      clockRolledBack: clockRolledBack,
      comebackAwaySec: comebackAwaySec,
    );
  }

  Future<void> _resumeFromBackground() async {
    if (_durableSaveBlocked) {
      _syncHubIdleTimer();
      return;
    }
    if (!_isLoading) {
      final elapsed = DateTime.now().difference(_state.lastUpdated);
      if (elapsed.inSeconds >= GameDirector._awayCreditMinSec) {
        _welcomeBackAdGranted = false;
        _awayCreditInFlight = true;
        final done = Completer<void>();
        _awayCreditDone = done;
        final epoch = _saveEpoch;
        final base = _state;
        try {
          var edits = _stateEdits;
          var credited = await _creditAway(
            base,
            showCard: true,
            stillCurrent: () =>
                epoch == _saveEpoch && edits == _stateEdits && !_directorClosed,
          );
          if (_directorClosed) return;
          // An ad reward or a tap changed the party in place while the
          // credit ran. Credit again from that state, still measuring time
          // away from when the app left, so the change is not overwritten.
          for (
            var retry = 0;
            retry < GameDirector._awayCreditEditRetries &&
                epoch == _saveEpoch &&
                edits != _stateEdits;
            retry++
          ) {
            edits = _stateEdits;
            final last = retry == GameDirector._awayCreditEditRetries - 1;
            credited = await _creditAway(
              _state.copyWith(lastUpdated: base.lastUpdated),
              showCard: true,
              stillCurrent: () =>
                  epoch == _saveEpoch &&
                  (last || edits == _stateEdits) &&
                  !_directorClosed,
            );
            if (_directorClosed) return;
          }
          if (epoch != _saveEpoch) {
            final again = await _creditAway(
              _state,
              showCard: false,
              stillCurrent: () => !_directorClosed,
            );
            if (_directorClosed) return;
            _state = again;
          } else {
            _state = credited;
          }
          if (_state.inDungeon && _spatial == null) {
            _rebuildSpatial();
          }
          _directorNotify();
        } finally {
          _awayCreditInFlight = false;
          if (!done.isCompleted) done.complete();
          if (identical(_awayCreditDone, done)) _awayCreditDone = null;
        }
      }
    }
    if (!_isLoading && !_appPaused) {
      _noteFunnelSession(newInstall: false);
      _syncHubIdleTimer();
      unawaited(_persistFlush());
    }
    if (!_appPaused) {
      unawaited(_syncAwayReminders(backgrounded: false));
    }
  }

  /// Rewind the foreground clock in tests. Does not log by itself.
  @visibleForTesting
  void debugStampForeground({required Duration ago}) {
    _foregroundSince = DateTime.now().subtract(ago);
  }

  /// One hub-idle tick. Tests use this while the recovery gate is up.
  @visibleForTesting
  void debugTickHubIdle() => _tickHubIdle();

  /// Rewind clocks in tests. Does not credit gold.
  @visibleForTesting
  void debugStampAway({Duration? lastUpdatedAgo, int? funnelInstallMs}) {
    var next = _state;
    if (lastUpdatedAgo != null) {
      final stamp = DateTime.now().subtract(lastUpdatedAgo);
      final roi = next.metaDepth.roi2;
      final stampMs = stamp.millisecondsSinceEpoch;
      // The away credit counts from the later of this and the highest wall
      // time seen, so rewind that too.
      next = next.copyWith(
        lastUpdated: stamp,
        metaDepth: roi.highestWallMs > stampMs
            ? next.metaDepth.copyWith(
                roi2: roi.copyWith(highestWallMs: stampMs),
              )
            : next.metaDepth,
      );
      if (_saveWallHighMs > stampMs) _saveWallHighMs = stampMs;
    }
    if (funnelInstallMs != null) {
      next = next.copyWith(
        metaDepth: next.metaDepth.copyWith(funnelInstallMs: funnelInstallMs),
      );
    }
    _state = next;
  }

  void _syncHubIdleTimer() {
    final want =
        enableSpatialLoop &&
        !_isLoading &&
        !_appPaused &&
        !_awayCreditInFlight &&
        !_durableSaveBlocked &&
        !_state.inDungeon;
    if (!want) {
      _hubIdleTimer?.cancel();
      _hubIdleTimer = null;
      return;
    }
    if (_hubIdleTimer != null) return;
    _hubIdleTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _tickHubIdle();
    });
  }

  void _tickHubIdle() {
    if (_isLoading ||
        _state.inDungeon ||
        _appPaused ||
        _awayCreditInFlight ||
        _durableSaveBlocked) {
      _syncHubIdleTimer();
      return;
    }
    final now = DateTime.now();
    final seconds = now.difference(_state.lastUpdated).inSeconds;
    if (seconds < 1) return;
    final capped = _cappedHubIdleSeconds(seconds);
    final beforeGold = _state.gold;
    final beforeEssence = _state.essence;
    _state = GoldIncome.applyHubIdle(
      _state,
      capped,
    ).copyWith(lastUpdated: now);
    _autosaveAccum += capped.toDouble();
    _persistIfAutosaveDue();
    if (_state.gold != beforeGold || _state.essence != beforeEssence) {
      _directorNotify();
    }
  }

  void _flushHubIdle() {
    if (_isLoading || _state.inDungeon || _durableSaveBlocked) return;
    final now = DateTime.now();
    final seconds = now.difference(_state.lastUpdated).inSeconds;
    if (seconds < 1) {
      // A clock behind the save must not rewind [lastUpdated]. The next
      // honest tick would otherwise treat the whole gap as time away.
      if (seconds >= 0) {
        _state = _state.copyWith(lastUpdated: now);
      }
      return;
    }
    _state = GoldIncome.applyHubIdle(
      _state,
      _cappedHubIdleSeconds(seconds),
    ).copyWith(lastUpdated: now);
  }

  /// One hub gap uses the closed-app chest cap. A 1-second tick stays under it.
  int _cappedHubIdleSeconds(int seconds) {
    final cap = GoldIncome.hubChestCapSecFor(_state);
    if (seconds > cap) return cap;
    return seconds;
  }

  Future<void> boot({bool deferCombatLoop = false}) async {
    _funnelSessionReadyMs = DateTime.now().millisecondsSinceEpoch;
    await OnboardingFunnel.load();
    try {
      await _storage.listSlots();
      final legacyUnassigned = await SaveSwap.migrateLegacyGlobalJournal(
        _storage,
      );
      // An unmatched or colliding migration still owns its global journal.
      // Recovering the destination now would publish that partial copy and
      // replace a parked party the copy refused to overwrite.
      final recovered = legacyUnassigned
          ? SaveSwapOutcome.unresolved
          : await SaveSwap.recover(_storage);
      if (legacyUnassigned) {
        _saveRecoveryAmbiguous = true;
        await _refreshSafeRecoverySlots();
        _blockSaveRecovery(
          'Saving is paused. An unfinished copy could not be matched to one file. It was left untouched.',
        );
      } else if (recovered == SaveSwapOutcome.unresolved) {
        await _pauseForUnresolvedJournal();
      } else {
        _holdDirectorSlot = false;
        _durableSaveBlocked = false;
        _saveRecoveryMessage = '';
        _saveRecoveryAmbiguous = false;
        _safeRecoverySlots = const [];
      }
      _saveSlots = await _storage.listSlots();
      _activeSlot = _storage.activeSlotIndex;
      // The slot summary only checks that the blob is a map. A later field
      // can still fail the full parse. load() would move that blob aside.
      final unreadable =
          _saveSlots.any((slot) => slot.corrupt) ||
          await _storage.hasUnadoptedCopy();
      if (unreadable) {
        _phoneHadNoSaveAtBoot = false;
        _hasExistingSave = false;
        _state = GameLogic.createInitialState();
        _blockSaveRecovery(
          GameLogic.takeSaveRefusal() ??
              'Saving is paused. A save file could not be read. It was left untouched.',
        );
        await _offerHealthySlots();
      } else {
        _phoneHadNoSaveAtBoot = !_saveSlots.any((slot) => slot.occupied);
        final raw = await _storage.loadActiveRaw();
        // Probe the full parse first. load() moves a blob it cannot parse,
        // so a field that fails after the summary check must not reach it.
        // A probe that succeeds still loads through storage: that read is
        // the same object an in-memory slot already holds, and it does not
        // quarantine a file it can parse.
        final unreadableRaw =
            raw != null &&
            raw.isNotEmpty &&
            GameLogic.importSaveJson(raw, keepCombatRandom: true) == null;
        if (unreadableRaw) {
          _phoneHadNoSaveAtBoot = false;
          _hasExistingSave = false;
          _state = GameLogic.createInitialState();
          _blockSaveRecovery(
            GameLogic.takeSaveRefusal() ??
                'Saving is paused. A save file could not be read. It was left untouched.',
          );
        } else {
          final saved = await _storage.load();
          _hasExistingSave = saved != null;
          final loaded = saved == null
              ? GameLogic.createInitialState()
              : _durableSaveBlocked
              ? saved
              : await _catchUpSaved(saved);
          _state = GameLogic.backfillCodexFromInventory(
            GameLogic.ensureWeeklyContract(GameLogic.ensureRogueHero(loaded)),
          );
          _lastHighestDungeon = _state.highestDungeonCleared;
          if (_state.lastFloorClearSec > 0) {
            _lastFloorClearSec = _state.lastFloorClearSec;
          }
          _syncDevicePrefs();
          _ensureUiTimer();
          if (_state.inDungeon) {
            _rebuildSpatial();
            if (enableSpatialLoop && !deferCombatLoop && !_durableSaveBlocked) {
              // First dungeon paint before 60 Hz sim — cold mid-dungeon resume.
              scheduleMicrotask(() {
                if (_state.inDungeon && enableSpatialLoop) {
                  _startSpatialLoop();
                }
              });
            }
            if (!deferCombatLoop) {
              showToast('Back in the fight', life: 2.4);
            }
          } else {
            _spatialTimer?.cancel();
            _spatialTimer = null;
            _spatial = null;
          }
          // Only persist when continuing an existing save (offline catch-up).
          // An unresolved journal must stay byte-for-byte until the next launch.
          if (_durableSaveBlocked) {
            // Leave the loaded bytes alone. Play stays behind the recovery gate.
          } else if (_hasExistingSave) {
            _activateTutorial();
            OnboardingFunnel.backfillSilently();
            _notePlaySession();
            _noteAppColdStart();
            _noteFunnelSession(newInstall: false);
            await _persistFlush();
          } else {
            _notePlaySession();
            _noteFreshInstallLaunch();
            if (_phoneHadNoSaveAtBoot) await _scanDeviceBackups();
          }
          _saveSlots = await _storage.listSlots();
          _activeSlot = _storage.activeSlotIndex;
        }
      }
    } catch (e, st) {
      DebugPlayLog.event('boot', 'failed: $e');
      debugPrint('boot failed: $e\n$st');
      CrashReport.recordNonFatal(e, st, reason: 'director_save:boot');
      // A thrown inventory read is not proof the phone is empty.
      _phoneHadNoSaveAtBoot = false;
      _hasExistingSave = false;
      _state = GameLogic.createInitialState();
      _spatialTimer?.cancel();
      _spatialTimer = null;
      _spatial = null;
      _blockSaveRecovery(
        'Saving is paused. This device could not be read. Retry leaves it untouched.',
      );
    } finally {
      _isLoading = false;
      _syncHubIdleTimer();
      _directorNotify();
      DebugPlayLog.event('boot', DebugPlayLog.bootDetail(_state));
    }
  }

  /// Friend list, reminders, the Play-update notice, and shop billing.
  ///
  /// Called once the loading splash has been replaced. Doing this inside
  /// [boot] bound Play services while the spinner was still on screen.
  void wakePlatformAfterSplash() {
    unawaited(
      Future<void>.microtask(() {
        unawaited(syncFriendReferral());
      }),
    );
    unawaited(refreshPlayUpdateNotice());
    unawaited(LocalNotify.init());
    unawaited(rebindOptedInCloudBackup());
    // Billing after the splash — Binder + Play Services hitch cold start.
    // Shop only. A rewarded ad loads when its button is about to show.
    _bootWarmup?.cancel();
    _bootWarmup = Timer(const Duration(seconds: 2), () {
      unawaited(_warmupShopStore());
    });
  }

  /// Offline catch-up for one slot. Does not write prefs.
  ///
  /// Does not publish [saved] first. That frame was the old party level.
  Future<GameState> _catchUpSaved(GameState saved) {
    return _creditAway(saved, showCard: true);
  }

  /// Apply the gap since [saved.lastUpdated]. Same path for cold start and resume.
  Future<GameState> _creditAway(
    GameState saved, {
    required bool showCard,
    bool Function()? stillCurrent,
  }) async {
    final now = DateTime.now();
    final uptime = await ClockGuard.readUptimeMs();
    final roi = saved.metaDepth.roi2;
    final today = DayClock.effective(roi, now);
    final lastDay = roi.lastSessionWallMs <= 0
        ? today
        : DayClock.ymd(
            DateTime.fromMillisecondsSinceEpoch(
              roi.lastSessionWallMs,
              isUtc: true,
            ),
            DayClock.offsetMinutes(),
          );
    final verdict = ClockGuard.evaluate(
      nowMs: now.millisecondsSinceEpoch,
      highestWallMs: roi.highestWallMs,
      uptimeMs: uptime,
      lastUptimeMs: roi.lastSessionUptimeMs,
      lastWallMs: roi.lastSessionWallMs,
      dayJump: ClockGuard.dayJump(lastDay, today),
    );
    var credited = saved.copyWith(
      metaDepth: saved.metaDepth.copyWith(
        roi2: DayClock.noteZone(
          ClockGuard.noteSession(
            roi,
            nowMs: now.millisecondsSinceEpoch,
            uptimeMs: uptime,
            verdict: verdict,
            todayKey: today,
            previousDayKey: lastDay,
          ),
          now,
        ),
      ),
    );
    // Count from the later of the save clock and the highest wall time seen
    // before this session. A save stamped while the clock was set back
    // cannot reopen time the party was already paid for.
    final creditFrom = ClockGuard.creditFrom(
      lastUpdated: credited.lastUpdated,
      highestWallMs: roi.highestWallMs,
    );
    var elapsed = now.difference(creditFrom);
    final rolledBack =
        verdict == ClockVerdict.clockBack || elapsed.isNegative;
    if (rolledBack) elapsed = Duration.zero;
    // Comeback Chest reads the whole absence, so it only trusts a clock that
    // moved forward in step with uptime.
    final comebackAwaySec = verdict == ClockVerdict.ok && !rolledBack
        ? elapsed.inSeconds
        : 0;
    final pause = debugAwayCreditPause;
    if (pause != null) await pause;
    if (stillCurrent != null && !stillCurrent()) return credited;
    _welcomeBackAdGranted = false;
    final offline = await _simulateAwayProgress(
      credited,
      elapsed,
      clockRolledBack: rolledBack,
      comebackAwaySec: comebackAwaySec,
    );
    if (stillCurrent != null && !stillCurrent()) return credited;
    return _finishAwayCredit(
      offline,
      showCard: showCard,
      creditFrom: credited.lastUpdated,
    );
  }

  /// Welcome Back card and funnel for a result that is already simulated.
  Future<GameState> _finishAwayCredit(
    OfflineProgressResult offline, {
    required bool showCard,
    required DateTime creditFrom,
  }) async {
    var caught = offline.state;
    if (offline.hasSummary) {
      if (showCard) {
        uiFeedback.presentOffline(offline);
        _welcomeCardCreditFrom = creditFrom;
        noteReviewWelcome(offline);
        final alreadyLogged =
            _welcomeAnalyticsCreditFrom != null &&
            _welcomeAnalyticsCreditFrom == creditFrom;
        if (!alreadyLogged) {
          _welcomeAnalyticsCreditFrom = creditFrom;
          unawaited(
            AppAnalytics.welcomeBack(
              where: offline.wasInDungeon ? 'dungeon' : 'hub',
              seconds: offline.secondsApplied,
              gold: offline.goldGained,
            ),
          );
          if (offline.welcomeBackAdOffer) {
            unawaited(AppAnalytics.welcomeBackAdOffer());
            // Preload only. The card logs rewarded_offer once when the
            // button is built, so this path does not send a second offer.
            unawaited(AdRewarded.prepareOffer());
          }
        }
        // The cave opens the same Welcome Back card. A toast would cover it.
      }
      final tick = offline.goldGained > 0
          ? FunnelAnalytics.onOfflineGold(caught, gold: offline.goldGained)
          : offline.wasInDungeon
          ? FunnelAnalytics.onOfflineHold(caught)
          : FunnelTick.none(caught);
      caught = tick.state;
      for (final hit in tick.events) {
        unawaited(
          AppAnalytics.logEvent(
            hit.name,
            hit.params.isEmpty ? null : hit.params,
          ),
        );
      }
    }
    return caught;
  }

  Future<void> _installCaughtUp(GameState loaded) async {
    _state = GameLogic.backfillCodexFromInventory(
      GameLogic.ensureWeeklyContract(GameLogic.ensureRogueHero(loaded)),
    );
    _lastHighestDungeon = _state.highestDungeonCleared;
    if (_state.lastFloorClearSec > 0) {
      _lastFloorClearSec = _state.lastFloorClearSec;
    }
    _syncDevicePrefs();
    _ensureUiTimer();
    if (_state.inDungeon) {
      _rebuildSpatial();
    } else {
      _spatialTimer?.cancel();
      _spatialTimer = null;
      _spatial = null;
    }
  }

  /// Load [index] and make it the autosave target. No-op success if already active.
  Future<bool> openSaveSlot(int index) {
    if (_durableSaveBlocked) return Future<bool>.value(false);
    return _enqueueSave(() => _openSaveSlotTurn(index));
  }

  Future<bool> _openSaveSlotTurn(int index) async {
    final slot = index.clamp(0, GameStorage.slotCount - 1);
    if (slot == _activeSlot &&
        _storage.activeSlotIndex == slot &&
        _hasExistingSave) {
      return true;
    }
    if (await _slotBytesUnreadable(slot)) {
      _blockSaveRecovery(
        'Saving is paused. A save file could not be read. It was left untouched.',
      );
      return false;
    }
    final saved = await _storage.loadSlot(slot);
    if (saved == null) {
      _saveSlots = await _storage.listSlots();
      _directorNotify();
      return false;
    }
    final pending = await SaveSwap.recover(_storage, slot: slot);
    if (pending == SaveSwapOutcome.unresolved) {
      _directorNotify();
      return false;
    }
    // A committed replay replaced this file. The party loaded above is
    // the pre-image. Saving it now would undo the journal.
    var adopted = saved;
    if (pending == SaveSwapOutcome.committed) {
      final raw = await _storage.loadSlotRaw(slot);
      final parsed = raw == null ? null : GameLogic.importSaveJson(raw);
      if (parsed == null) {
        _blockSaveRecovery(
          'Saving is paused. A save file could not be read. It was left untouched.',
        );
        return false;
      }
      adopted = parsed;
    }
    _saveEpoch++;
    PlayGamesBridge.invalidateUploads();
    _friendEpoch++;
    _spatialTimer?.cancel();
    _spatialTimer = null;
    _spatial = null;
    _awaitingWipeChoice = false;
    uiFeedback.dismissOfflineSummary();
    await _storage.setActiveSlot(slot);
    if (_storage.activeSlotIndex != slot) return false;
    _activeSlot = slot;
    _hasExistingSave = true;
    final caught = await _catchUpSaved(adopted);
    await _installCaughtUp(caught);
    _activateTutorial();
    _notePlaySession();
    _noteAppColdStart();
    _noteFunnelSession(newInstall: false);
    final snapshot = _stampCloudClock(_state);
    _state = snapshot;
    if (!await _storage.save(snapshot)) return false;
    if (!filmCaptureActive) {
      PlayGamesBridge.scheduleCloudUpload(snapshot);
    }
    _saveSlots = await _storage.listSlots();
    _syncHubIdleTimer();
    _directorNotify();
    unawaited(syncFriendReferral());
    return true;
  }

  /// Delete one file. Other slots stay. Active slot becomes a blank title state.
  /// Refused while a journal still holds a party.
  Future<void> eraseSaveSlot(int index) {
    return _enqueueSave<void>(() async {
      if (_durableSaveBlocked) return;
      final slot = index.clamp(0, GameStorage.slotCount - 1);
      if (await _slotBytesUnreadable(slot)) {
        _blockSaveRecovery(
          'Saving is paused. A save file could not be read. It was left untouched.',
        );
        return;
      }
      if (await _slotJournalOpen(slot)) {
        _blockSaveRecovery(
          'Saving is paused. This file still has an unfinished copy, so it was not erased.',
        );
        return;
      }
      await _eraseSaveSlotTurn(slot);
    });
  }

  Future<void> _eraseSaveSlotTurn(int slot) async {
    if (!await _storage.clearSlot(slot)) {
      // The file may still hold its party. Keep the live one so the title
      // screen and the next autosave agree with what is on disk.
      showToast('Could not erase that file. Try again.', life: 2.6);
      _saveSlots = await _storage.listSlots();
      _directorNotify();
      return;
    }
    if (slot == _activeSlot) {
      _friendEpoch++;
      _awaitingWipeChoice = false;
      uiFeedback.dismissOfflineSummary();
      _spatialTimer?.cancel();
      _spatialTimer = null;
      _spatial = null;
      _state = GameLogic.createInitialState();
      _hasExistingSave = false;
      _syncDevicePrefs();
    }
    _saveSlots = await _storage.listSlots();
    _syncHubIdleTimer();
    _directorNotify();
  }

  /// Hard start: create a fresh party in the armed slot (or the active one).
  ///
  /// Returns false when the initial save did not land, when this call is a
  /// duplicate of a setup already in flight, or when the player left setup.
  /// Play stays closed until that save is on disk. A second START does not
  /// enter the queue, so it cannot reset a party a grant just saved.
  Future<bool> startNewGame(
    List<HeroSpecId> partySpecs, {
    String? partyName,
    HeroRace partyRace = HeroRace.human,
    List<HeroRace>? partyRaces,
    List<HeroSex>? partySexes,
  }) {
    if (_newGameBusy) return Future<bool>.value(false);
    _newGameBusy = true;
    final epoch = _newGameEpoch;
    final pending = _pendingNewGameSlot;
    final slot = (pending ?? _activeSlot).clamp(0, GameStorage.slotCount - 1);
    final fromRecovery = _durableSaveBlocked && pending == slot;
    // An armed slot must still be empty when the turn runs. A call with no
    // armed slot may replace the active file (preview tests do this).
    final expectEmpty = pending != null;
    return _enqueueSave<bool>(() async {
      try {
        if (epoch != _newGameEpoch) return false;
        if (_durableSaveBlocked && !fromRecovery) return false;
        if (fromRecovery) {
          await _refreshSafeRecoverySlots();
          if (!_safeRecoverySlots.contains(slot)) return false;
        }
        final existing = await _storage.loadSlotRaw(slot);
        if (await _slotBytesUnreadable(slot)) {
          _blockSaveRecovery(
            'Saving is paused. A save file could not be read. It was left untouched.',
          );
          return false;
        }
        if (expectEmpty && existing != null) {
          return false;
        }
        if (await _slotJournalOpen(slot)) {
          _blockSaveRecovery(
            'Saving is paused. This file still has an unfinished copy, so a new game was not started.',
          );
          return false;
        }
        return await _startNewGameTurn(
          partySpecs,
          partyName: partyName,
          partyRace: partyRace,
          partyRaces: partyRaces,
          partySexes: partySexes,
          slot: slot,
          fromRecovery: fromRecovery,
          epoch: epoch,
        );
      } finally {
        _newGameBusy = false;
      }
    });
  }

  Future<bool> _startNewGameTurn(
    List<HeroSpecId> partySpecs, {
    String? partyName,
    HeroRace partyRace = HeroRace.human,
    List<HeroRace>? partyRaces,
    List<HeroSex>? partySexes,
    required int slot,
    required bool fromRecovery,
    required int epoch,
  }) async {
    final previous = _state;
    final previousHas = _hasExistingSave;
    final previousSlot = _activeSlot;
    final previousEpoch = _friendEpoch;
    if (epoch != _newGameEpoch) return false;
    _friendEpoch++;
    var switched = false;
    var saved = false;
    try {
      await _storage.setActiveSlot(slot);
      if (_storage.activeSlotIndex != slot &&
          _storage.activeSlotIndex == previousSlot) {
        // The armed slot did not become the selection. Confirm the party
        // already on that selection so a rejected string can be replaced
        // by a commit that returns true, then try the armed slot again.
        // This write is the existing party, not the new game.
        final confirmed = await _storage.save(previous);
        if (confirmed && !_storage.hasUnprovenWrite) {
          await _storage.setActiveSlot(slot);
        }
      }
      if (_storage.activeSlotIndex != slot) return false;
      _pendingNewGameSlot = null;
      switched = true;
      _activeSlot = slot;
      _awaitingWipeChoice = false;
      uiFeedback.dismissOfflineSummary();
      _spatialTimer?.cancel();
      _spatial = null;
      final layout = _phoneHadNoSaveAtBoot
          ? HomeLayout.home
          : previous.homeLayout;
      final panelFull = previous.homePanelFull;
      _state =
          GameLogic.createInitialState(
            partySpecs: GameLogic.normalizeNewGameParty(partySpecs),
            partyName: partyName,
            partyRace: partyRace,
            partyRaces: partyRaces,
            partySexes: partySexes,
          ).copyWith(
            homeLayout: layout,
            homePanelFull: layout == HomeLayout.home ? true : panelFull,
          );
      if (_phoneHadNoSaveAtBoot) {
        _state = ReinstallPouch.markDue(_state);
      }
      _notePlaySession(newGame: true);
      _noteAppColdStart();
      _noteFunnelSession(newInstall: true);
      _syncDevicePrefs();
      _lastHighestDungeon = _state.highestDungeonCleared;
      _ensureUiTimer();
      _syncHubIdleTimer();
      _directorNotify();
      DebugPlayLog.event('new_game', DebugPlayLog.bootDetail(_state));
      _activateTutorial();
      final snapshot = _stampCloudClock(_state);
      _state = snapshot;
      try {
        saved = await _storage.save(snapshot);
      } catch (error, stack) {
        debugPrint('new game save failed: $error\n$stack');
        CrashReport.recordNonFatal(
          error,
          stack,
          reason: 'director_save:new_game_save',
        );
        saved = false;
      }
      // A false or thrown commit is not accepted from a later read.
      // Android can show the new value in memory after commit() returns false.
      final cancelled = epoch != _newGameEpoch;
      if (!saved || cancelled) {
        await _rollbackRecoveryNewGame(
          previous: previous,
          previousHas: previousHas,
          previousSlot: previousSlot,
          previousEpoch: previousEpoch,
          armedSlot: slot,
          switched: switched,
          restorePending: !cancelled,
        );
        return false;
      }
      _hasExistingSave = true;
      // RESTORE PREVIOUS must not bring back the party this slot held.
      await _storage.clearPreviousSlot(slot);
      if (fromRecovery) {
        _holdDirectorSlot = false;
        _durableSaveBlocked = false;
        _saveRecoveryMessage = '';
        _saveRecoveryAmbiguous = false;
        _safeRecoverySlots = const [];
        _pendingRecoveryNewGame = false;
      }
      if (!filmCaptureActive) {
        PlayGamesBridge.scheduleCloudUpload(snapshot);
      }
      _saveSlots = await _storage.listSlots();
      _directorNotify();
      if (_state.homeLayout == HomeLayout.home) {
        enterDungeon(dungeonId: 'sandy');
      }
      unawaited(syncFriendReferral());
      return true;
    } catch (error, stack) {
      debugPrint('new game setup failed: $error\n$stack');
      CrashReport.recordNonFatal(
        error,
        stack,
        reason: 'director_save:new_game_setup',
      );
      await _rollbackRecoveryNewGame(
        previous: previous,
        previousHas: previousHas,
        previousSlot: previousSlot,
        previousEpoch: previousEpoch,
        armedSlot: slot,
        switched: switched,
        restorePending: epoch == _newGameEpoch,
      );
      return false;
    }
  }

  Future<void> _rollbackRecoveryNewGame({
    required GameState previous,
    required bool previousHas,
    required int previousSlot,
    required int previousEpoch,
    required int armedSlot,
    bool switched = true,
    bool restorePending = true,
  }) async {
    if (switched) {
      try {
        await _storage.setActiveSlot(previousSlot);
      } catch (error, stack) {
        debugPrint(
          'new game rollback could not restore the slot: $error\n$stack',
        );
        CrashReport.recordNonFatal(
          error,
          stack,
          reason: 'director_save:new_game_rollback_slot',
        );
      }
    }
    _activeSlot = previousSlot;
    _holdDirectorSlot = _storage.activeSlotIndex != previousSlot;
    if (_holdDirectorSlot) {
      _blockSaveRecovery(
        'Saving is paused. A save was not confirmed. Retry will not use the cached copy.',
      );
    }
    _state = previous;
    _hasExistingSave = previousHas;
    _friendEpoch = previousEpoch;
    if (restorePending) _pendingNewGameSlot = armedSlot;
    _spatialTimer?.cancel();
    _spatialTimer = null;
    _spatial = null;
    _saveSlots = await _storage.listSlots();
    if (!_directorClosed) _directorNotify();
  }

  /// One count per cold start. A new game is sitting 1.
  /// An older save that already cleared the first boss is not treated as
  /// that player's first sitting.
  void _notePlaySession({bool newGame = false}) {
    if (newGame) {
      _sessionNotedSlots.add(_activeSlot);
      _bossesAtSessionStart = 0;
      _sessionBossBaselineSet = true;
      _reviewWelcome = null;
      _state = _state.copyWith(
        metaDepth: _state.metaDepth.copyWith(sessionCount: 1),
      );
      return;
    }
    if (_sessionNotedSlots.contains(_activeSlot)) return;
    _sessionNotedSlots.add(_activeSlot);
    final prior = _state.metaDepth.sessionCount;
    var next = prior + 1;
    if (prior == 0 && _hasExistingSave && GameLogic.showDailyChase(_state)) {
      next = 2;
    }
    if (next < 1) next = 1;
    _state = _state.copyWith(
      metaDepth: _state.metaDepth.copyWith(sessionCount: next),
    );
    _bossesAtSessionStart = _state.bossVictories;
    _sessionBossBaselineSet = true;
  }

  /// Continue from the loaded save into play (no-op if already ready).
  void continueGame() {
    if (!_hasExistingSave || _durableSaveBlocked) return;
    DebugPlayLog.event('continue', DebugPlayLog.bootDetail(_state));
    ensureCombatLoop();
    _syncHubIdleTimer();
    _directorNotify();
  }
}
