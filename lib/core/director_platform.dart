part of 'game_director.dart';

/// Platform — extracted from GameDirector.
extension GameDirectorPlatform on GameDirector {
  FriendReferralSync get _friends =>
      _friendSync ??= friend_live.liveFriendReferralSync();

  /// Test hook: friend list without Firebase.
  @visibleForTesting
  void debugSetFriendSync(FriendReferralSync sync) {
    _friendSync = sync;
  }

  Future<void> _runFriend(
    Future<FriendReferralOutcome> Function(FriendReferralSync sync) body,
  ) {
    final run = _friendChain.then((_) async {
      try {
        if (_isLoading) return;
        final epoch = _friendEpoch;
        final start = _state;
        final outcome = await body(_friends);
        if (epoch != _friendEpoch || _isLoading) return;
        final merged = FriendReferral.mergeOnto(_state, start, outcome.state);
        if (!identical(merged, _state)) {
          _applyUpgrade(merged);
        }
        final toast = outcome.toast;
        if (toast != null && toast.isNotEmpty) {
          showToast(toast, life: 2.6);
        }
      } catch (e, st) {
        if (kDebugMode) debugPrint('Friend referral failed: $e\n$st');
        CrashReport.recordNonFatal(e, st, reason: 'director_platform:friend');
      }
    });
    _friendChain = run;
    return run;
  }

  /// Register this save's code, pay new friends, and read a Play install link.
  Future<void> syncFriendReferral() => _runFriend((sync) => sync.sync(_state));

  /// Create a code if needed and open the Android share sheet.
  /// The code is saved before the sheet so a friend can count if the app
  /// closes while sharing.
  Future<void> shareFriendInvite() async {
    if (!FriendReferral.isValidCode(_state.metaDepth.friendCode)) {
      _applyUpgrade(
        _state.copyWith(
          metaDepth: _state.metaDepth.copyWith(
            friendCode: FriendReferral.newCode(math.Random.secure()),
          ),
        ),
      );
      await _persistFlush();
    }
    await _runFriend((sync) => sync.shareInvite(_state));
  }

  /// Friend types a code in SCROLLS. One phone, one invite.
  Future<void> applyFriendCode(String raw) =>
      _runFriend((sync) => sync.applyCode(_state, raw));
  void tickWisp({int deltaMs = 200}) {
    if (_isLoading) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final md = _state.metaDepth;
    if (!WispGift.unlocked(md) || !WispGift.canTapToday(md)) {
      if (_wispVisibleRemainingMs > 0) {
        _wispVisibleRemainingMs = 0;
        _wispSpawnArmed = false;
        _directorNotify();
      }
      return;
    }
    // Debug cadence is 20s. A save still waiting on the live 10-minute
    // timer would hide the gift — pull that clock forward once.
    if (WispGift.unlimitedToday &&
        md.wispNextSpawnMs > now + WispGift.intervalMs) {
      _applyUpgrade(
        _state.copyWith(metaDepth: md.copyWith(wispNextSpawnMs: now)),
      );
    }
    // Hub: do not spawn or burn the lantern window. Schedule stays ready
    // until the player is in a cave.
    if (!_state.inDungeon) return;
    final schedule = _state.metaDepth;
    if (_wispChoiceOpen) return;
    // First boss: stay on screen until the tap. The 10s window is too easy
    // to miss in the middle of the next floor.
    // Park until tapped. A missed window used to burn the day's lantern.
    if (schedule.wispBossHold || schedule.roi2.goldLanternReady) {
      if (_wispVisibleRemainingMs <= 0) {
        _wispSpawnArmed = true;
        _wispVisibleRemainingMs = WispGift.visibleMs;
        if (!schedule.roi2.goldLanternReady) {
          _state = _state.copyWith(
            metaDepth: schedule.copyWith(
              roi2: schedule.roi2.copyWith(goldLanternReady: true),
            ),
          );
        }
        _directorNotify();
      }
      return;
    }
    if (_wispVisibleRemainingMs > 0) {
      if (!_wispMenuPaused) {
        _wispVisibleRemainingMs = 0;
        _state = _state.copyWith(
          metaDepth: schedule.copyWith(
            roi2: schedule.roi2.copyWith(goldLanternReady: true),
          ),
        );
        _directorNotify();
      }
      return;
    }
    if (WispGift.shouldSpawn(schedule, now)) {
      if (!_wispSpawnArmed) {
        _wispSpawnArmed = true;
        _wispVisibleRemainingMs = WispGift.visibleMs;
        _state = _state.copyWith(
          metaDepth: schedule.copyWith(
            roi2: schedule.roi2.copyWith(goldLanternReady: true),
          ),
        );
        _directorNotify();
      }
    } else {
      _wispSpawnArmed = false;
    }
  }

  void tapWispGift() {
    if (!isWispVisible) return;
    if (WispGift.hasPendingChoice(_state.metaDepth)) return;
    _wispVisibleRemainingMs = 0;
    _wispSpawnArmed = false;
    final vip = _state.metaDepth.hasVipPerks;
    if (_state.metaDepth.roi2.goldLanternReady) {
      _state = _state.copyWith(
        metaDepth: _state.metaDepth.copyWith(
          roi2: _state.metaDepth.roi2.copyWith(goldLanternReady: false),
        ),
      );
    }
    final keepBefore = _state.gold;
    _applyUpgrade(WispGift.onWispTapped(_state));
    final keep = _state.gold - keepBefore;
    GameAudio.gold();
    showToast('LANTERN · +$keep gold', life: 2.2);
    if (vip) {
      _grantWispWatchReward(toast: true);
    }
    if (WispGift.claimsToday(_state.metaDepth) == RemoteTune.wispDailyCap) {
      _logDailyCap(AnalyticsEvents.placementWispGift, RemoteTune.wispDailyCap);
    }
    _directorNotify();
    unawaited(_persistFlush());
  }

  void dismissWispPending() {
    if (!wispPendingChoice) return;
    _applyUpgrade(WispGift.dismissPending(_state));
    _directorNotify();
    unawaited(_persistFlush());
  }

  void _grantWispWatchReward({bool toast = true}) {
    if (!wispPendingChoice) return;
    final before = _state.gold;
    _applyUpgrade(WispGift.grantWatchReward(_state));
    final gained = _state.gold - before;
    if (toast) {
      GameAudio.gold();
      showToast('LANTERN · +$gained gold', life: 2.8);
    }
    _directorNotify();
    unawaited(_persistFlush());
  }

  /// Optional Welcome Back watch. Triples [baseGold] and [baseEssence]
  /// already credited, with a hub-gold floor. Skip, fail, or ad-free
  /// grants nothing here (Ad-free is applied when the trip is credited).
  Future<bool> watchWelcomeBackGoldAd(
    int baseGold, {
    int baseEssence = 0,
    int secondsAway = 0,
  }) async {
    if ((baseGold <= 0 && baseEssence <= 0) ||
        _welcomeBackCardPaid ||
        _welcomeBackAdBusy) {
      return false;
    }
    if (_isLoading) return false;
    final md = _state.metaDepth;
    if (md.hasVipPerks || AdBoost.hasPerm(md, AdBoost.permRest)) return false;
    // The card this watch pays for, read before the ad can resume the app.
    final card = _welcomeCardCreditFrom;
    if (md.adFree) {
      _welcomeBackAdGranted = true;
      _welcomeBackAdPaidFor = card;
      _applyUpgrade(
        GameLogic.grantWelcomeBackWatchGold(
          _state,
          baseGold,
          baseEssence: baseEssence,
          allowAdFree: true,
          minutesAway: secondsAway ~/ 60,
        ),
      );
      GameAudio.gold();
      showToast('Welcome Back · loot ×3', life: 2.4);
      unawaited(_persistFlush());
      return true;
    }
    if (!GameLogic.showDailyChase(_state)) return false;
    if (!AdRewarded.realAdsAvailable) {
      showToast('Ads play on the Android app', life: 2.2);
      return false;
    }
    final extraGold = AdOffer.welcomeExtraGold(
      _state,
      baseGold,
      minutesAway: secondsAway ~/ 60,
    );
    _armRewardedGrant(rewardGold: extraGold);
    _welcomeBackAdBusy = true;
    showToast('Loading ad…', life: 1.4);
    unawaited(AppAnalytics.welcomeBackAdTap());
    try {
      final result = await AdRewarded.showRewarded(
        placement: AnalyticsEvents.placementWelcomeBack,
      );
      switch (result) {
        case AdWatchResult.rewarded:
          noteCompletedRewardedWatch();
          _welcomeBackAdGranted = true;
          final paidBefore = _welcomeBackAdPaidFor;
          _welcomeBackAdPaidFor = card;
          final beforeGold = _state.gold;
          final beforeEssence = _state.essence;
          _applyUpgrade(
            GameLogic.grantWelcomeBackWatchGold(
              _state,
              baseGold,
              baseEssence: baseEssence,
              minutesAway: secondsAway ~/ 60,
            ),
          );
          final gained = _state.gold - beforeGold;
          final essence = _state.essence - beforeEssence;
          if (gained <= 0 && essence <= 0) {
            _welcomeBackAdGranted = false;
            _welcomeBackAdPaidFor = paidBefore;
            return false;
          }
          GameAudio.gold();
          showToast('Welcome Back · loot ×3', life: 2.4);
          unawaited(
            AppAnalytics.logEvent('welcome_back_ad', {
              'gold': gained,
              'essence': essence,
              'seconds_bucket': AnalyticsEvents.offlineSecondsBucket(
                secondsAway,
              ),
            }),
          );
          return true;
        case AdWatchResult.skipped:
          unawaited(AppAnalytics.welcomeBackAdSkip());
          showToast(
            'Watch the whole ad to triple this trip\'s loot',
            life: 2.2,
          );
          return false;
        case AdWatchResult.failed:
          showToast('Ad not ready — try again in a bit', life: 2.2);
          return false;
        case AdWatchResult.busy:
          return false;
        case AdWatchResult.unavailable:
          showToast('Ads play on the Android app', life: 2.2);
          return false;
      }
    } finally {
      _welcomeBackAdBusy = false;
    }
  }

  /// Rewarded ad for the locked WATCH pile. Plays where the lantern was tapped.
  Future<void> watchWispGiftAd() async {
    if (!wispPendingChoice) return;
    _wispChoiceOpen = true;
    final scripted = debugWispAdResult;
    debugWispAdResult = null;
    if (scripted == null && !AdRewarded.realAdsAvailable) {
      showToast('Ads play on the Android app', life: 2.2);
      _wispChoiceOpen = false;
      return;
    }
    showToast('Loading ad…', life: 1.4);
    if (scripted == null) {
      _armRewardedGrant(rewardGold: _state.metaDepth.wispPendingWatchGold);
    }
    final result = scripted != null
        ? await scripted
        : await AdRewarded.showRewarded(
            placement: AnalyticsEvents.placementWispGift,
          );
    _wispChoiceOpen = false;
    switch (result) {
      case AdWatchResult.rewarded:
        noteCompletedRewardedWatch();
        _grantWispWatchReward();
      case AdWatchResult.skipped:
        showToast('Watch the whole ad for the LANTERN bonus', life: 2.2);
      case AdWatchResult.failed:
        showToast('Ad not ready — try again in a bit', life: 2.2);
      case AdWatchResult.busy:
        showToast('Ad already playing', life: 1.6);
      case AdWatchResult.unavailable:
        showToast('Ads play on the Android app', life: 2.2);
    }
  }

  Future<void> acceptNotifyOptIn() async {
    _applyNotify(LocalReminders.setOptIn(_state, enabled: true));
    unawaited(AppAnalytics.logEvent('notify_opt_in', {'source': 'card'}));
    final granted = await LocalNotify.requestPermission();
    if (!granted) {
      _applyNotify(LocalReminders.setOptIn(_state, enabled: false));
      unawaited(
        AppAnalytics.logEvent('notify_opt_out', {
          'source': 'card',
          'reason': 'os',
        }),
      );
    }
  }

  void declineNotifyOptIn() {
    _applyNotify(LocalReminders.setOptIn(_state, enabled: false));
    unawaited(
      AppAnalytics.logEvent('notify_opt_out', {
        'source': 'card',
        'reason': 'dismiss',
      }),
    );
  }

  Future<void> setNotifyOptIn(bool value) async {
    if (value) {
      final granted = await LocalNotify.requestPermission();
      if (!granted) {
        _applyNotify(LocalReminders.setOptIn(_state, enabled: false));
        unawaited(
          AppAnalytics.logEvent('notify_opt_out', {
            'source': 'settings',
            'reason': 'os',
          }),
        );
        return;
      }
    } else {
      unawaited(LocalNotify.cancelAll());
    }
    _applyNotify(LocalReminders.setOptIn(_state, enabled: value));
    unawaited(
      AppAnalytics.logEvent(value ? 'notify_opt_in' : 'notify_opt_out', {
        'source': 'settings',
      }),
    );
  }

  /// Reminder flags must apply even on [GameDirector.preview] (still loading).
  void _applyNotify(GameState updated) {
    if (identical(updated, _state)) return;
    _state = updated;
    _directorNotify();
    unawaited(_persistFlush());
  }

  Future<void> _syncAwayReminders({required bool backgrounded}) async {
    if (backgrounded) {
      final now = DateTime.now();
      final pings = [
        ...LocalReminders.plan(_state, now),
        ...LocalReminders.lapsePings(_state, now),
      ];
      final tray = LocalReminders.chestTray(_state, now);
      final next = LocalReminders.recordPlan(_state, pings, now: now);
      if (!identical(next, _state)) _applyNotify(next);
      await LocalNotify.present(pings: pings, tray: tray);
    } else {
      await LocalNotify.cancelAll();
      final next = LocalReminders.clearFuture(_state, DateTime.now());
      if (!identical(next, _state)) _applyNotify(next);
    }
  }
  // —— Save export / import ——————————————————————————————————————

  String exportSaveJson() => GameLogic.exportSaveJson(_state);

  /// Returns true on success. On failure the current state is untouched.
  ///
  /// Queued behind grants and other saves. Paid flags already on this device
  /// are kept, so a grant that landed first is not replaced by the clipboard.
  ///
  /// The Play replay starts after this save turn has returned. A grant it
  /// finds queues its own save turn; awaiting the replay inside this turn
  /// would wait on a turn queued behind itself and lock every later save.
  Future<bool> importSaveJson(String raw) async {
    final ok = await _enqueueSave(() async {
      if (_durableSaveBlocked) return false;
      if (_importArmRejected) {
        _importArmRejected = false;
        return false;
      }
      final needsUpdate = GameLogic.rawSaveNeedsAppUpdate(raw);
      final imported = GameLogic.importSaveJson(raw);
      if (imported == null) {
        GameLogic.takeSaveRefusal();
        await _undoImportArm();
        if (needsUpdate) {
          showToast(SaveNeedsAppUpdate.message, replace: true);
        }
        return false;
      }
      // Clipboard JSON does not carry Play ownership. Device flags stay,
      // then Play is asked to restore purchases onto this party.
      final kept = PlayGamesScores.clipboardImport(
        imported: imported,
        device: _state,
      );
      final next = _stampCloudClock(GameLogic.ensureRogueHero(kept));
      final saved = await _storage.save(next);
      if (!saved) {
        await _undoImportArm();
        return false;
      }
      _slotBeforeImportArm = null;
      _awaitingWipeChoice = false;
      _state = next;
      _hasExistingSave = true;
      _syncDevicePrefs();
      if (_state.inDungeon) {
        _rebuildSpatial();
        if (enableSpatialLoop) {
          _startSpatialLoop();
        }
      } else {
        _spatialTimer?.cancel();
        _spatialTimer = null;
        _spatial = null;
      }
      _rememberActiveSummary();
      _directorNotify();
      return true;
    });
    if (ok) unawaited(ShopStore.replayAfterClipboardImport());
    return ok;
  }

  void _rememberActiveSummary() {
    if (_activeSlot < 0 || _activeSlot >= _saveSlots.length) return;
    final next = List<SaveSlotSummary>.from(_saveSlots);
    next[_activeSlot] = SaveSlotSummary.fromState(_activeSlot, _state);
    _saveSlots = next;
  }

  /// Play-installed Android with a newer build on the store — blocks cold start.
  bool get mandatoryPlayUpdateRequired => _mandatoryPlayUpdateRequired;

  /// Probe Play for a mandatory update gate. Sideload / web / tests → false.
  Future<bool> checkMandatoryPlayUpdate() async {
    if (!PlayStoreUpdate.isSupported) {
      _mandatoryPlayUpdateRequired = false;
      return false;
    }
    final code = await PlayStoreUpdate.availableVersionCode();
    _playUpdateVersionCode = code;
    _mandatoryPlayUpdateRequired = code != null && code > 0;
    _directorNotify();
    return _mandatoryPlayUpdateRequired;
  }

  /// Immediate Play update, then flexible, then listing. Stays blocking on deny.
  Future<void> startMandatoryPlayUpdate() async {
    final started = await PlayStoreUpdate.startMandatoryUpdate();
    if (started) {
      showToast('Updating from Google Play…', life: 3.2);
      return;
    }
    showToast('Could not open Google Play', life: 2.4);
  }

  /// True when Play reports a newer version than this install, and LATER was
  /// not tapped for that versionCode.
  bool get showPlayUpdateNotice {
    final code = _playUpdateVersionCode;
    if (code == null || code <= 0) return false;
    return code > _state.metaDepth.dismissedPlayUpdateVersionCode;
  }

  Future<void> refreshPlayUpdateNotice() async {
    final code = await PlayStoreUpdate.availableVersionCode();
    if (code == _playUpdateVersionCode) return;
    _playUpdateVersionCode = code;
    _directorNotify();
  }

  void dismissPlayUpdateNotice() {
    final code = _playUpdateVersionCode;
    if (code == null || code <= 0) return;
    _state = _state.copyWith(
      metaDepth: _state.metaDepth.copyWith(
        dismissedPlayUpdateVersionCode: code,
      ),
    );
    _directorNotify();
    unawaited(_persistFlush());
  }

  Future<void> openPlayUpdate() async {
    final started = await PlayStoreUpdate.startFlexibleUpdate();
    if (started) {
      showToast('Downloading on Google Play…', life: 3.2);
      return;
    }
    final opened = await PlayStoreUpdate.openListing();
    if (!opened) {
      showToast('Could not open Google Play', life: 2.2);
    }
  }

  /// One-time Play in-app review (or listing fallback). Never pays loot.
  Future<void> requestPlayReview({String source = 'card'}) async {
    final already = _state.metaDepth.reviewPrompted;
    _applyNotify(PlayReviewAsk.markPrompted(_state));
    clearReviewWelcome();
    unawaited(AppAnalytics.logEvent('review_prompt', {'source': source}));
    final sheet = await PlayStoreUpdate.requestInAppReview();
    if (sheet) return;
    final opened = await PlayStoreUpdate.openListing();
    if (!opened && source == 'settings' && !already) {
      showToast('Could not open Google Play', life: 2.2);
    }
  }

  void dismissPlayReviewAsk() {
    _applyNotify(PlayReviewAsk.snooze(_state));
    clearReviewWelcome();
    unawaited(
      AppAnalytics.logEvent('review_prompt', {
        'source': 'card',
        'result': 'later',
      }),
    );
  }

  /// Stamp the tomorrow line on the UTC day the first boss is already down.
  void armAwayPromise() {
    final next = AwayFightTip.arm(_state, DateTime.now());
    if (identical(next, _state)) return;
    _applyNotify(next);
  }

  /// Legacy dismiss. The appointment now hides on the next UTC day.
  void dismissAwayFightTip() {
    _applyNotify(AwayFightTip.markSeen(_state));
  }

  /// Debug cold-start gate — pretends Play has a newer build.
  void debugForceMandatoryPlayUpdate() {
    _playUpdateVersionCode = 999999;
    _mandatoryPlayUpdateRequired = true;
    _directorNotify();
  }

  /// Debug hub layout — pretends Play has a newer build.
  void debugForcePlayUpdateNotice() {
    _playUpdateVersionCode = 999999;
    _directorNotify();
  }

  /// Test APK only (`kDebugMode`): one away ping in ~12s to verify notifications.
  Future<void> debugScheduleReturnPing() async {
    assert(() {
      return true;
    }());
    final now = DateTime.now();
    final fireAt = now.add(const Duration(seconds: 12));
    final ping = LocalPing(
      id: LocalPing.debugId,
      fireAt: fireAt,
      title: LocalReminders.title,
      body: 'Debug ping — open Idle Party.',
    );
    final granted = await LocalNotify.requestPermission();
    if (!granted) {
      showToast('Allow notifications to test the ping', life: 2.4);
      return;
    }
    await LocalNotify.present(pings: [ping], tray: null);
    showToast('Return ping in about 12s — background the app', life: 3.2);
  }

  /// Opt-in Play Games sign-in (leaderboards + cloud). Returns true when signed in.
  ///
  /// An empty party is replaced by the cloud snapshot. A party that already
  /// played is left alone so the caller can ask which file to keep. This
  /// does not upload that party.
  Future<bool> signInPlayGames() async {
    _signInRestoredCloud = false;
    final ok = await PlayGamesBridge.signIn();
    if (!ok) {
      showToast(
        PlayGamesBridge.isSupported
            ? 'Play Games sign-in failed'
            : 'Play Games unavailable on this build',
        life: 2.4,
      );
      return false;
    }
    final read = await PlayGamesBridge.loadCloud();
    _lastCloudRead = read;
    final plan = PlayGamesScores.planSignIn(
      read: read,
      hasExistingSave: _hasExistingSave,
      local: _state,
      localIsReplaceable: SaveProgress.isReplaceable(_state),
    );
    if (plan.install && read.state != null) {
      _signInRestoredCloud = await _installCloudSnapshot(read.state!);
      return true;
    }
    if (plan.optIn == true) {
      _state = _state.copyWith(
        metaDepth: _state.metaDepth.copyWith(playGamesOptIn: true),
      );
    }
    if (plan.toast != null) showToast(plan.toast!, life: 2.2);
    if (plan.upload) {
      final uploaded = await PlayGamesBridge.saveCloud(_state);
      if (!uploaded) {
        showToast('Cloud backup failed', life: 2.2);
      }
      unawaited(PlayGamesBridge.flushPendingScores());
      await _persistFlush();
      _saveSlots = await _storage.listSlots();
    }
    _directorNotify();
    return true;
  }

  /// Title screen with no local file. Pulls the Play Games snapshot only.
  Future<bool> restoreCloudOnTitle() async {
    if (_durableSaveBlocked) return false;
    if (await localReadBlocksMutation()) return false;
    _signInRestoredCloud = false;
    final ok = await PlayGamesBridge.signIn();
    if (!ok) {
      showToast(
        PlayGamesBridge.isSupported
            ? 'Play Games sign-in failed'
            : 'Play Games unavailable on this build',
        life: 2.4,
      );
      return false;
    }
    final read = await PlayGamesBridge.loadCloud();
    _lastCloudRead = read;
    if (read.kind != CloudReadKind.ready || read.state == null) {
      showToast(
        read.kind == CloudReadKind.empty
            ? 'No Play Games save found'
            : read.kind == CloudReadKind.needsUpdate
            ? SaveNeedsAppUpdate.message
            : 'Could not read Play Games save. Kept this device.',
        life: 2.2,
      );
      return false;
    }
    _signInRestoredCloud = await _installCloudSnapshot(read.state!);
    return _signInRestoredCloud;
  }

  /// False when the device copy or the new active file did not land.
  /// Memory stays on the pre-restore party in that case.
  Future<bool> _installCloudSnapshot(GameState cloud) {
    return _enqueueSave(() => _installCloudSnapshotTurn(cloud));
  }

  Future<bool> _installCloudSnapshotTurn(GameState cloud) async {
    if (_durableSaveBlocked) return false;
    if (await localReadBlocksMutation()) return false;
    final previous = _state;
    final previousJson = GameLogic.exportSaveJson(previous);
    final merged = PlayGamesScores.withKeptOwnership(
      chosen: cloud,
      other: previous,
    );
    var next = GameLogic.ensureShopHubOffer(
      GameLogic.ensureRogueHero(GameLogic.ensureWeeklyContract(merged)),
    );
    next = _stampCloudClock(
      next.copyWith(metaDepth: next.metaDepth.copyWith(playGamesOptIn: true)),
    );
    final nextJson = GameLogic.exportSaveJson(next);
    final parked = await _storage.loadDisplacedSave();
    if (parked != null &&
        parked.isNotEmpty &&
        parked != previousJson &&
        parked != nextJson) {
      showToast(
        'A device copy is already saved. Swap it back before restoring another cloud save.',
        life: 3.4,
      );
      return false;
    }
    _saveEpoch++;
    final outcome = await SaveSwap.commitReplacement(
      storage: _storage,
      nextJson: nextJson,
      previousJson: previousJson,
    );
    if (outcome == SaveSwapOutcome.unresolved) {
      await _freezeUnresolvedSave(nextJson);
      return false;
    }
    if (outcome != SaveSwapOutcome.committed) {
      showToast(
        'Could not keep a device copy. Cloud restore cancelled.',
        life: 2.6,
      );
      return false;
    }
    _applyCommittedRestore(next, toast: 'Restored from Play Games');
    _hasDisplacedDeviceSave = previousJson.isNotEmpty;
    // The device party is the displaced copy. RESTORE PREVIOUS must not
    // bring an older snapshot of it back over the cloud party.
    await _storage.clearPreviousSlot(_storage.activeSlotIndex);
    _saveSlots = await _storage.listSlots();
    _directorNotify();
    return true;
  }

  void _applyCommittedRestore(GameState committed, {required String toast}) {
    PlayGamesBridge.invalidateUploads();
    _awaitingWipeChoice = false;
    _hasExistingSave = true;
    _state = committed;
    _syncDevicePrefs();
    if (_state.inDungeon) {
      _rebuildSpatial();
      if (enableSpatialLoop) _startSpatialLoop();
    } else {
      _spatialTimer?.cancel();
      _spatialTimer = null;
      _spatial = null;
    }
    _rememberActiveSummary();
    _directorNotify();
    showToast(toast, life: 2.6);
  }

  Future<bool> backupToPlayGames() async {
    if (_durableSaveBlocked) {
      showToast(
        'Saving is paused. Retry recovery before backing up.',
        life: 2.6,
      );
      return false;
    }
    if (await localReadBlocksMutation()) return false;
    final read = await PlayGamesBridge.loadCloud();
    _lastCloudRead = read;
    if (read.kind == CloudReadKind.needsUpdate) {
      showToast(SaveNeedsAppUpdate.message, life: 2.4);
      return false;
    }
    if (read.kind != CloudReadKind.empty && read.kind != CloudReadKind.ready) {
      showToast('Could not read Play Games save. Kept this device.', life: 2.4);
      return false;
    }
    final cloud = read.state;
    final prepared = await _enqueueSave(() async {
      var next = _state;
      if (cloud != null) {
        next = PlayGamesScores.withKeptOwnership(chosen: next, other: cloud);
      }
      next = _stampCloudClock(
        next.copyWith(metaDepth: next.metaDepth.copyWith(playGamesOptIn: true)),
      );
      final saved = await _storage.save(next);
      if (!saved) return false;
      _state = next;
      return true;
    });
    if (!prepared) {
      showToast('Cloud backup failed', life: 2.2);
      return false;
    }
    final ok = await PlayGamesBridge.saveCloud(_state, explicit: true);
    if (!ok) {
      showToast('Cloud backup failed', life: 2.2);
      return false;
    }
    final stored = await _rememberBackupLineage(
      _state,
      replacedCloudSeal: read.seal,
    );
    if (!stored) {
      showToast(
        'Play has the backup. This device could not store that ownership. Retry BACKUP.',
        life: 3.2,
      );
      return false;
    }
    showToast('Backed up to Play Games', life: 2.2);
    return true;
  }

  /// KEEP DEVICE. Local gold and materials stay. Paid ownership on [cloud]
  /// is written onto this device before any later backup.
  Future<bool> keepDeviceAndCloudOwnership(GameState cloud) {
    if (_durableSaveBlocked) return Future<bool>.value(false);
    return _enqueueSave(() async {
      if (_durableSaveBlocked) return false;
      if (await localReadBlocksMutation()) return false;
      final merged = PlayGamesScores.withKeptOwnership(
        chosen: _state,
        other: cloud,
      );
      final next = _stampCloudClock(
        merged.copyWith(
          metaDepth: merged.metaDepth.copyWith(playGamesOptIn: true),
        ),
      );
      final saved = await _storage.save(next);
      if (!saved) return false;
      _state = next;
      _saveEpoch++;
      PlayGamesBridge.invalidateUploads();
      _directorNotify();
      return true;
    });
  }

  /// Opted-in cold start. A fresh read resumes automatic backup when this
  /// device still owns the snapshot lineage. A different cloud stays put
  /// until the player taps BACKUP NOW.
  Future<void> rebindOptedInCloudBackup() async {
    if (_durableSaveBlocked || !_state.metaDepth.playGamesOptIn) return;
    final read = await PlayGamesBridge.loadCloud();
    _lastCloudRead = read;
    if (read.kind == CloudReadKind.needsUpdate) {
      showToast(SaveNeedsAppUpdate.message, life: 3.4);
      return;
    }
    if (read.kind != CloudReadKind.empty && read.kind != CloudReadKind.ready) {
      return;
    }
    if (read.kind == CloudReadKind.ready &&
        read.state != null &&
        !_automaticCloudContinue(read)) {
      showToast(
        'Play Games backup is paused. BACKUP NOW keeps this device and your paid unlocks.',
        life: 3.4,
      );
      return;
    }
    PlayGamesBridge.scheduleCloudUpload(_state);
  }

  bool _automaticCloudContinue(CloudRead read) {
    final cloud = read.state;
    if (cloud == null) return read.kind == CloudReadKind.empty;
    // The downloaded bytes, not the migrated state: a day rollover during
    // decode would otherwise break every stored seal.
    final cloudSeal = read.seal;
    final localSeal = PlayGamesScores.progressSeal(_state);
    if (cloudSeal == localSeal) return true;
    final known = _state.metaDepth.cloudBackupSeal;
    if (known.isNotEmpty && cloudSeal == known) return true;
    final previous = _state.metaDepth.cloudBackupPreviousSeal;
    return previous.isNotEmpty && cloudSeal == previous;
  }

  Future<bool> _rememberBackupLineage(
    GameState uploaded, {
    required String replacedCloudSeal,
  }) {
    final seal = PlayGamesScores.progressSeal(uploaded);
    final previous = replacedCloudSeal == seal ? '' : replacedCloudSeal;
    return _enqueueSave(() async {
      if (_durableSaveBlocked) return false;
      final merged = PlayGamesScores.withKeptOwnership(
        chosen: _state,
        other: uploaded,
      );
      if (merged.metaDepth.cloudBackupSeal == seal &&
          merged.metaDepth.cloudBackupPreviousSeal == previous &&
          PlayGamesScores.progressSeal(merged) ==
              PlayGamesScores.progressSeal(_state)) {
        return true;
      }
      final next = _stampCloudClock(
        merged.copyWith(
          metaDepth: merged.metaDepth.copyWith(
            playGamesOptIn: true,
            cloudBackupSeal: seal,
            cloudBackupPreviousSeal: previous,
          ),
        ),
      );
      final saved = await _storage.save(next);
      if (!saved) return false;
      _state = next;
      return true;
    });
  }

  Future<void> _noteUploadedLineage(GameState uploaded) async {
    if (_directorClosed || _durableSaveBlocked) return;
    final seal = PlayGamesScores.progressSeal(uploaded);
    if (_state.metaDepth.cloudBackupSeal == seal &&
        PlayGamesScores.progressSeal(_state) == seal) {
      return;
    }
    final replaced = _lastCloudRead.seal;
    await _rememberBackupLineage(uploaded, replacedCloudSeal: replaced);
  }

  Future<void> _freezeUnresolvedSave(String committedJson) async {
    _blockSaveRecovery(
      'Saving is paused. An unfinished copy is still on this device. Retry keeps both copies.',
    );
    try {
      await _storage.reloadDurable();
      final raw = await _storage.loadActiveRaw();
      if (raw != null && raw == committedJson) {
        final parsed = GameLogic.importSaveJson(raw);
        if (parsed != null) _state = parsed;
      }
    } catch (error, stack) {
      if (kDebugMode)
        debugPrint(
          'save freeze could not read the durable file: $error\n$stack',
        );
    }
    showToast(
      'Could not finish saving both copies. This device will not overwrite them.',
      life: 3.2,
    );
  }

  Future<bool> restoreFromPlayGames({
    bool force = false,
    GameState? alreadyRead,
  }) async {
    if (_durableSaveBlocked) {
      showToast(
        'Saving is paused. Retry recovery before restoring.',
        life: 2.6,
      );
      return false;
    }
    final read = alreadyRead != null
        ? CloudRead.ready(alreadyRead)
        : await PlayGamesBridge.loadCloud();
    if (alreadyRead != null) PlayGamesBridge.noteConfirmedCloudRead(read);
    _lastCloudRead = read;
    final plan = PlayGamesScores.planRestore(
      read: read,
      local: _state,
      hasExistingSave: _hasExistingSave,
      localIsReplaceable: SaveProgress.isReplaceable(_state),
      force: force,
    );
    switch (plan.choice) {
      case CloudRestoreChoice.installed:
        final cloud = read.state;
        if (cloud == null) return false;
        return _installCloudSnapshot(cloud);
      case CloudRestoreChoice.needChoice:
        return false;
      case CloudRestoreChoice.keptLocal:
      case CloudRestoreChoice.unreadable:
      case CloudRestoreChoice.missing:
        if (plan.toast != null) showToast(plan.toast!, life: 2.4);
        return false;
    }
  }

  /// Hint lines for cloud conflict dialogs.
  String playGamesConflictHint(GameState s) => PlayGamesBridge.conflictHint(s);

  CloudConflict peekCloudConflict(GameState cloud) =>
      PlayGamesScores.resolveConflict(
        localMs: _state.metaDepth.cloudSaveUpdatedMs,
        cloudMs: cloud.metaDepth.cloudSaveUpdatedMs,
        local: _state,
        cloud: cloud,
      );

  Future<CloudRead> loadPlayGamesCloud() => PlayGamesBridge.loadCloud();

  Future<void> refreshDisplacedDeviceSave() async {
    final raw = await _storage.loadDisplacedSave();
    final next = raw != null && raw.isNotEmpty;
    if (next == _hasDisplacedDeviceSave) return;
    _hasDisplacedDeviceSave = next;
    if (!_directorClosed) _directorNotify();
  }

  /// Puts back the file kept before the last cloud restore, and keeps the
  /// current file in that same slot so the player can swap again.
  Future<bool> restoreDisplacedDeviceSave() {
    return _enqueueSave(() async {
      if (_durableSaveBlocked) {
        showToast(
          'Saving is paused. Finish recovery before swapping copies.',
          life: 2.4,
        );
        return false;
      }
      if (await _slotJournalOpen(_storage.activeSlotIndex)) {
        _blockSaveRecovery(
          'Saving is paused. An unfinished copy is still on this device.',
        );
        return false;
      }
      final raw = await _storage.loadDisplacedSave();
      if (raw == null || raw.isEmpty) {
        _hasDisplacedDeviceSave = false;
        showToast('No device copy saved', life: 2.0);
        return false;
      }
      final saved = GameLogic.importSaveJson(raw);
      if (saved == null) {
        showToast(
          'Device copy could not be read. Kept this device.',
          life: 2.4,
        );
        return false;
      }
      return _swapDisplacedTurn(saved);
    });
  }

  Future<bool> _swapDisplacedTurn(GameState saved) async {
    final current = _state;
    final currentJson = GameLogic.exportSaveJson(current);
    final merged = PlayGamesScores.withKeptOwnership(
      chosen: saved,
      other: current,
    );
    var next = GameLogic.ensureShopHubOffer(
      GameLogic.ensureRogueHero(GameLogic.ensureWeeklyContract(merged)),
    );
    next = _stampCloudClock(next);
    final nextJson = GameLogic.exportSaveJson(next);
    _saveEpoch++;
    final outcome = await SaveSwap.commitSwap(
      storage: _storage,
      newActiveJson: nextJson,
      newDisplacedJson: currentJson,
    );
    if (outcome == SaveSwapOutcome.unresolved) {
      await _freezeUnresolvedSave(nextJson);
      return false;
    }
    if (outcome != SaveSwapOutcome.committed) {
      showToast('Could not swap the device copy. Kept this device.', life: 2.4);
      return false;
    }
    _hasDisplacedDeviceSave = true;
    _applyCommittedRestore(next, toast: 'Restored the save from this device');
    await _storage.clearPreviousSlot(_storage.activeSlotIndex);
    _saveSlots = await _storage.listSlots();
    _directorNotify();
    return true;
  }

  /// Title hint only. Does not read or write local saves.
  Future<bool> peekPlayGamesCloudBackup() async {
    if (!PlayGamesBridge.isSupported) return false;
    if (!await PlayGamesBridge.refreshSignedIn()) return false;
    final read = await PlayGamesBridge.loadCloud();
    final cloud = read.state;
    return read.kind == CloudReadKind.ready &&
        cloud != null &&
        PlayGamesScores.localSaveHasProgress(cloud);
  }

  /// One rewarded starter pile after a fresh install with no prior save.
  Future<bool> watchReinstallPouchAd() async {
    if (!ReinstallPouch.showOffer(_state)) return false;
    if (_isLoading) return false;
    final md = _state.metaDepth;
    if (md.adFree || AdBoost.hasPerm(md, AdBoost.permRest)) {
      final gold = ReinstallPouch.goldAmount(_state);
      _applyUpgrade(ReinstallPouch.grant(_state));
      showToast('+$gold gold starter pouch', life: 2.4);
      unawaited(_persistFlush());
      return true;
    }
    if (!AdRewarded.realAdsAvailable) {
      showToast('Ads play on the Android app', life: 2.2);
      return false;
    }
    showToast('Loading ad…', life: 1.4);
    _armRewardedGrant(rewardGold: ReinstallPouch.goldAmount(_state));
    try {
      final result = await AdRewarded.showRewarded(
        placement: AnalyticsEvents.placementReinstallPouch,
      );
      switch (result) {
        case AdWatchResult.rewarded:
          noteCompletedRewardedWatch();
          final gold = ReinstallPouch.goldAmount(_state);
          _applyUpgrade(ReinstallPouch.grant(_state));
          showToast('+$gold gold', life: 2.4);
          unawaited(_persistFlush());
          return true;
        case AdWatchResult.skipped:
          showToast('Watch the full ad for gold', life: 2.2);
          return false;
        case AdWatchResult.busy:
          return false;
        case AdWatchResult.failed:
        case AdWatchResult.unavailable:
          showToast('Ad not ready — try again', life: 2.2);
          return false;
      }
    } finally {
      _directorNotify();
    }
  }
}
