import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/ad_rewarded.dart' show keepOneRewardedPreload;
import 'package:idle_party/core/crash_report.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/shop_store.dart';
import 'package:idle_party/core/ump_consent_gate.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

/// Regression tests for the 2026-12-07 code review.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a reward that lands during the away credit is kept (review #3)',
    () async {
      final seed = GameLogic.enterDungeon(
        GameLogic.createInitialState(now: DateTime.utc(2026, 12, 7)),
        dungeonId: 'sandy',
      );
      final storage = InMemoryGameStorage(seed);
      final director = GameDirector(
        storage,
        initialState: seed,
        enableSpatialLoop: false,
      );
      director.debugHoldSave(seed);
      await director.setAppPaused(true);
      director.debugStampAway(lastUpdatedAgo: const Duration(minutes: 10));
      final frozen = director.state;

      final gate = Completer<void>();
      director.debugAwayCreditPause = gate.future;
      await director.setAppPaused(false);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // The rewarded ad pays while the credit is still waiting.
      final ticketsBefore = director.state.metaDepth.adTickets;
      director.grantPowerupHour();
      final ticketsAfter = director.state.metaDepth.adTickets;
      expect(ticketsAfter, greaterThan(ticketsBefore));

      gate.complete();
      final deadline = DateTime.now().add(const Duration(seconds: 45));
      while (DateTime.now().isBefore(deadline) &&
          director.state.offlineSecondsRecovered ==
              frozen.offlineSecondsRecovered) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }

      // The time away was still credited…
      expect(
        director.state.offlineSecondsRecovered,
        greaterThan(frozen.offlineSecondsRecovered),
      );
      // …and the reward was not overwritten by the credited copy.
      expect(director.state.metaDepth.adTickets, ticketsAfter);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test('boot does not re-parse unchanged save slots (review #5)', () async {
    final state = GameLogic.createInitialState(now: DateTime.utc(2026, 12, 7));
    final raw = jsonEncode(state.toJson());
    SharedPreferences.setMockInitialValues({
      'idle_party_slots_ready': true,
      'idle_party_save_slot_0': raw,
      'idle_party_save_slot_1': raw,
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesGameStorage(preferences: prefs);

    final first = await storage.listSlots();
    expect(await storage.hasUnadoptedCopy(), isFalse);
    final parsesAfterFirstPass = storage.debugSlotParseCount;

    // The boot pass lists the slots again and probes again.
    final second = await storage.listSlots();
    expect(await storage.hasUnadoptedCopy(), isFalse);
    expect(storage.debugSlotParseCount, parsesAfterFirstPass);
    expect(
      second.map((s) => s.partyLevel),
      first.map((s) => s.partyLevel),
    );

    // New bytes in a slot are read again.
    final leveled = state.copyWith(
      heroRoster: [
        for (final h in state.heroRoster) h.copyWith(level: 9),
      ],
    );
    await prefs.setString('idle_party_save_slot_1', jsonEncode(leveled.toJson()));
    final third = await storage.listSlots();
    expect(storage.debugSlotParseCount, parsesAfterFirstPass + 1);
    expect(third[1].partyLevel, 9);
  });

  group('import failures reach crash reporting (review #4)', () {
    final records = <String?>[];
    setUp(() {
      records.clear();
      CrashReport.debugOnRecord = (_, reason) => records.add(reason);
    });
    tearDown(() => CrashReport.debugOnRecord = null);

    test('a save this build cannot migrate is reported', () {
      final json = GameLogic.createInitialState(
        now: DateTime.utc(2026, 12, 7),
      ).toJson()..['heroRoster'] = 'a field type a migration got wrong';
      expect(GameLogic.importSaveJson(jsonEncode(json)), isNull);
      expect(records, contains('game_logic:import_save_json'));
    });

    test('junk text is not reported as a code bug', () {
      expect(GameLogic.importSaveJson('{not json'), isNull);
      expect(records, isNot(contains('game_logic:import_save_json')));
    });

    test('shipped save fixtures still import', () {
      for (final name in ['save_v1.json', 'save_115_level5.json']) {
        final raw = File('test/fixtures/$name').readAsStringSync();
        expect(GameLogic.importSaveJson(raw), isNotNull, reason: name);
      }
      expect(records, isEmpty);
    });
  });

  group('unproven-write lock on the SharedPreferences store (review #6)', () {
    late _GatedPrefsStore platform;
    late SharedPreferencesGameStorage storage;
    final state = GameLogic.createInitialState(now: DateTime.utc(2026, 12, 7));

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      platform = _GatedPrefsStore();
      SharedPreferencesStorePlatform.instance = platform;
      final prefs = await SharedPreferences.getInstance();
      storage = SharedPreferencesGameStorage(preferences: prefs);
      await storage.listSlots();
      // A slot commit and its restore are both rejected: unproven.
      platform.reject = true;
      expect(await storage.save(state), isFalse);
      expect(storage.hasUnprovenWrite, isTrue);
      platform.reject = false;
      platform.writes.clear();
    });
    tearDown(() => SharedPreferences.setMockInitialValues({}));

    test('a replay into the active slot writes nothing', () async {
      final json = jsonEncode(state.toJson());
      expect(
        await storage.writeSlotRaw(storage.activeSlotIndex, json),
        isFalse,
      );
      expect(platform.writes, isEmpty);
    });

    test('a snapshot of the active slot writes nothing', () async {
      expect(await storage.snapshotActiveSlot(state), isFalse);
      expect(platform.writes, isEmpty);
    });
  });

  _writeActiveRawTests();

  test('saving bytes that are already on disk commits nothing (review #12)', () async {
    SharedPreferences.setMockInitialValues({});
    final platform = _GatedPrefsStore();
    SharedPreferencesStorePlatform.instance = platform;
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    final prefs = await SharedPreferences.getInstance();
    final storage = SharedPreferencesGameStorage(preferences: prefs);
    await storage.listSlots();
    final state = GameLogic.createInitialState(now: DateTime.utc(2026, 12, 7));

    expect(await storage.save(state), isTrue);
    expect(platform.writes, isNotEmpty);
    platform.writes.clear();

    expect(await storage.save(state), isTrue);
    expect(platform.writes, isEmpty);

    // New bytes still go to the slot and the legacy mirror.
    final next = state.copyWith(gold: state.gold + 5);
    expect(await storage.save(next), isTrue);
    expect(
      platform.writes,
      containsAll(['flutter.idle_party_save_slot_0', 'flutter.idle_party_save_v2']),
    );
    expect((await storage.load())!.gold, next.gold);
  });

  test('a burst of save requests writes once with the latest state (review #14)', () async {
    final storage = _CountingStorage();
    final director = GameDirector(storage, enableSpatialLoop: false);
    addTearDown(director.dispose);
    await director.boot();
    await director.startNewGame(HeroSpecs.starterUnlocked);
    await director.debugTryPersist();
    storage.saves = 0;

    // Each grant asks for a save. None of those turns has run yet.
    director.grantPowerupHour();
    director.grantPowerupHour();
    director.grantPowerupHour();
    expect(await director.debugTryPersist(), isTrue);

    expect(storage.saves, 1);
    expect(
      (await storage.load())!.metaDepth.adTickets,
      director.state.metaDepth.adTickets,
    );

    // A request after that write has its bytes still gets its own turn.
    director.grantPowerupHour();
    expect(await director.debugTryPersist(), isTrue);
    expect(storage.saves, 2);
    expect(
      (await storage.load())!.metaDepth.adTickets,
      director.state.metaDepth.adTickets,
    );
  });

  test('an overlapping preload disposes the extra ad (review #16)', () {
    final disposed = <String>[];
    expect(
      keepOneRewardedPreload<String>(
        current: null,
        loaded: 'first',
        dispose: disposed.add,
      ),
      'first',
    );
    expect(disposed, isEmpty);
    expect(
      keepOneRewardedPreload<String>(
        current: 'first',
        loaded: 'second',
        dispose: disposed.add,
      ),
      'first',
    );
    expect(disposed, ['second']);
  });

  test('a Billing call that throws becomes a toast (review #18)', () async {
    final records = <String?>[];
    CrashReport.debugOnRecord = (_, reason) => records.add(reason);
    addTearDown(() => CrashReport.debugOnRecord = null);
    final message = await ShopStore.guardStoreBuy(
      () async => throw StateError('billing client disconnected'),
    );
    expect(message, ShopStore.buyFailedMessage);
    expect(records, ['shop_store:buy']);
    expect(await ShopStore.guardStoreBuy(() async => null), isNull);
  });

  test('unsaved purchases are retried on resume and after recovery (review #19)', () async {
    final storage = InMemoryGameStorage();
    final director = GameDirector(storage, enableSpatialLoop: false);
    addTearDown(director.dispose);
    await director.boot();
    await director.startNewGame(HeroSpecs.starterUnlocked);

    final before = ShopStore.debugRetryUnsavedCalls;
    await director.setAppPaused(true);
    await director.setAppPaused(false);
    expect(ShopStore.debugRetryUnsavedCalls, before + 1);

    expect(await director.retrySaveRecovery(), isTrue);
    expect(ShopStore.debugRetryUnsavedCalls, before + 2);
  });

  group('erasing a slot (review #20)', () {
    final state = GameLogic.createInitialState(now: DateTime.utc(2026, 12, 7));
    tearDown(() => SharedPreferences.setMockInitialValues({}));

    Future<(SharedPreferencesGameStorage, _GatedPrefsStore)> prefsStore() async {
      SharedPreferences.setMockInitialValues({});
      final platform = _GatedPrefsStore();
      SharedPreferencesStorePlatform.instance = platform;
      final prefs = await SharedPreferences.getInstance();
      final storage = SharedPreferencesGameStorage(preferences: prefs);
      await storage.listSlots();
      return (storage, platform);
    }

    test('restore-previous cannot bring back an erased party', () async {
      final (prefsStorage, _) = await prefsStore();
      for (final GameStorage storage in [prefsStorage, InMemoryGameStorage()]) {
        expect(await storage.save(state), isTrue);
        expect(await storage.snapshotActiveSlot(state), isTrue);
        expect(await storage.clearSlot(storage.activeSlotIndex), isTrue);
        expect(await storage.restorePreviousSlot(), isNull);
        expect(await storage.hasSave(), isFalse);
      }
    });

    test('a delete that does not commit is reported', () async {
      final (storage, platform) = await prefsStore();
      expect(await storage.save(state), isTrue);
      platform.reject = true;
      expect(await storage.clearSlot(0), isFalse);
    });

    test('a failed erase keeps the live party', () async {
      final storage = _NoEraseStorage();
      final director = GameDirector(storage, enableSpatialLoop: false);
      addTearDown(director.dispose);
      await director.boot();
      await director.startNewGame(HeroSpecs.starterUnlocked);
      final name = director.state.partyName;
      await director.eraseSaveSlot(storage.activeSlotIndex);
      expect(director.hasExistingSave, isTrue);
      expect(director.state.partyName, name);
      expect(director.toast, contains('Could not erase'));
    });
  });

  test(
    'a credit that shows no new card cannot pay the old card twice (review #21)',
    () async {
      final base = GameLogic.createInitialState(now: DateTime.utc(2026, 12, 7));
      final seed = base.copyWith(
        metaDepth: base.metaDepth.copyWith(
          adFree: true,
          roi2: base.metaDepth.roi2.copyWith(vipPerkSplit: true),
        ),
      );
      final storage = InMemoryGameStorage(seed);
      final director = GameDirector(
        storage,
        initialState: seed,
        enableSpatialLoop: false,
      );
      addTearDown(director.dispose);
      director.debugHoldSave(seed);

      Future<void> waitFor(bool Function() done) async {
        final deadline = DateTime.now().add(const Duration(seconds: 45));
        while (!done() && DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        expect(done(), isTrue);
      }

      await director.setAppPaused(true);
      director.debugStampAway(lastUpdatedAgo: const Duration(hours: 2));
      await director.setAppPaused(false);
      await waitFor(() => director.offlineSummary != null);
      final card = director.offlineSummary!;
      expect(card.goldGained, greaterThan(0));
      expect(await director.watchWelcomeBackGoldAd(card.goldGained), isTrue);

      // A second trip whose credit is redone without a card: a purchase
      // lands while it runs. The first card is still on screen.
      await director.setAppPaused(true);
      director.debugStampAway(lastUpdatedAgo: const Duration(hours: 2));
      final recovered = director.state.offlineSecondsRecovered;
      final gate = Completer<void>();
      director.debugAwayCreditPause = gate.future;
      await director.setAppPaused(false);
      expect(
        await director.debugGrantShopPurchase(
          'cinder_pouch',
          purchaseId: 'GPA.mid',
        ),
        isTrue,
      );
      gate.complete();
      await waitFor(
        () => director.state.offlineSecondsRecovered > recovered,
      );
      expect(identical(director.offlineSummary, card), isTrue);

      final gold = director.state.gold;
      expect(await director.watchWelcomeBackGoldAd(card.goldGained), isFalse);
      expect(director.state.gold, gold);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test('a consent form that never calls back does not hang (review #10)', () async {
    var resynced = false;
    final never = Completer<void>();
    await runUmpConsentGate(
      formTimeout: const Duration(milliseconds: 50),
      requestUpdate: (callbacks) => callbacks.onSuccess(),
      showForm: () => never.future,
      resync: () async => resynced = true,
    ).timeout(const Duration(seconds: 5));
    expect(resynced, isTrue);
  });
}

void _writeActiveRawTests() {
  group('writeActiveRaw tracks a failed commit (review #7)', () {
    late _GatedPrefsStore platform;
    late SharedPreferencesGameStorage storage;
    final json = jsonEncode(
      GameLogic.createInitialState(now: DateTime.utc(2026, 12, 7)).toJson(),
    );

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      platform = _GatedPrefsStore();
      SharedPreferencesStorePlatform.instance = platform;
      final prefs = await SharedPreferences.getInstance();
      storage = SharedPreferencesGameStorage(preferences: prefs);
      await storage.listSlots();
    });
    tearDown(() => SharedPreferences.setMockInitialValues({}));

    test('a rejected commit whose restore also fails is unproven', () async {
      platform.reject = true;
      expect(await storage.writeActiveRaw(json), isFalse);
      expect(storage.hasUnprovenWrite, isTrue);

      platform.reject = false;
      expect(await storage.retryUnprovenRestore(), isTrue);
      expect(storage.hasUnprovenWrite, isFalse);
    });

    test('a thrown commit is unproven', () async {
      platform.throwOnWrite = true;
      await expectLater(storage.writeActiveRaw(json), throwsStateError);
      expect(storage.hasUnprovenWrite, isTrue);
    });

    test('a good commit stays proven', () async {
      expect(await storage.writeActiveRaw(json), isTrue);
      expect(storage.hasUnprovenWrite, isFalse);
    });
  });
}

/// Every slot delete fails to commit.
class _NoEraseStorage extends InMemoryGameStorage {
  @override
  Future<bool> clearSlot(int index) async => false;
}

/// Counts slot saves.
class _CountingStorage extends InMemoryGameStorage {
  int saves = 0;

  @override
  Future<bool> save(GameState state) {
    saves++;
    return super.save(state);
  }
}

/// Rejects every commit while [reject] is on and records the rest.
class _GatedPrefsStore extends InMemorySharedPreferencesStore {
  _GatedPrefsStore() : super.empty();

  bool reject = false;
  bool throwOnWrite = false;
  final List<String> writes = <String>[];

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    if (throwOnWrite) throw StateError('disk full');
    if (reject) return false;
    writes.add(key);
    return super.setValue(valueType, key, value);
  }

  @override
  Future<bool> remove(String key) async {
    if (reject) return false;
    writes.add(key);
    return super.remove(key);
  }
}
