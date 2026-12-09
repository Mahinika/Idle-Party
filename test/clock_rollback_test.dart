import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/ad_boost.dart';
import 'package:idle_party/core/clock_guard.dart';
import 'package:idle_party/core/day_clock.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/game_storage.dart';
import 'package:idle_party/core/meta_systems.dart';
import 'package:idle_party/core/offline_progress.dart';
import 'package:idle_party/core/pet_errand_stock.dart';
import 'package:idle_party/core/wisp_gift.dart';
import 'package:idle_party/models/meta_depth.dart';

/// A hub save that was last stamped at [lastUpdated], with [highestWallMs]
/// as the highest wall time the clock guard has seen.
GameState _hubSave({
  required DateTime lastUpdated,
  int highestWallMs = 0,
  int lastSessionWallMs = 0,
  int lastSessionUptimeMs = 0,
}) {
  final base = GameLogic.createInitialState();
  return base.copyWith(
    inDungeon: false,
    autoCaveOnLeave: false,
    lastUpdated: lastUpdated,
    metaDepth: base.metaDepth.copyWith(
      roi2: base.metaDepth.roi2.copyWith(
        highestWallMs: highestWallMs,
        lastSessionWallMs: lastSessionWallMs,
        lastSessionUptimeMs: lastSessionUptimeMs,
      ),
    ),
  );
}

/// The same save as seen by a device clock [shift] later.
GameState _shiftBack(GameState saved, Duration shift) {
  final roi = saved.metaDepth.roi2;
  int back(int ms) => ms <= 0 ? ms : ms - shift.inMilliseconds;
  return saved.copyWith(
    lastUpdated: saved.lastUpdated.subtract(shift),
    metaDepth: saved.metaDepth.copyWith(
      roi2: roi.copyWith(
        highestWallMs: back(roi.highestWallMs),
        lastSessionWallMs: back(roi.lastSessionWallMs),
      ),
    ),
  );
}

Future<GameDirector> _boot(GameState seed, [InMemoryGameStorage? storage]) async {
  final director = GameDirector(
    storage ?? InMemoryGameStorage(seed),
    initialState: seed,
    enableSpatialLoop: false,
  );
  addTearDown(director.dispose);
  await director.boot(deferCombatLoop: true);
  return director;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    ClockGuard.debugUptimeMs = null;
    DayClock.debugOffsetMinutes = null;
  });

  group('clock guard helpers', () {
    test('credit starts at the later of the save clock and the high mark', () {
      final saved = DateTime.utc(2026, 12, 1, 12);
      final ms = saved.millisecondsSinceEpoch;
      expect(
        ClockGuard.creditFrom(lastUpdated: saved, highestWallMs: 0),
        saved,
      );
      expect(
        ClockGuard.creditFrom(lastUpdated: saved, highestWallMs: ms - 1000),
        saved,
      );
      expect(
        ClockGuard.creditFrom(
          lastUpdated: saved,
          highestWallMs: ms + 3600000,
        ).millisecondsSinceEpoch,
        ms + 3600000,
      );
    });

    test('a save never stamps behind the high mark while the clock is behind', () {
      final floor = DateTime.utc(2026, 12, 1, 12).millisecondsSinceEpoch;
      final rewound = DateTime.fromMillisecondsSinceEpoch(floor - 3600000);
      expect(
        ClockGuard.saveStamp(
          rewound,
          nowMs: floor - 3600000,
          floorMs: floor,
        ).millisecondsSinceEpoch,
        floor,
      );
      // An honest clock is left alone, even with an old stamp.
      expect(
        ClockGuard.saveStamp(rewound, nowMs: floor + 1, floorMs: floor),
        rewound,
      );
      expect(
        ClockGuard.saveStamp(rewound, nowMs: floor - 3600000, floorMs: 0),
        rewound,
      );
    });
  });

  group('offline progress on a rolled-back clock', () {
    test('pays nothing and leaves lastUpdated alone, even at zero', () {
      final stamp = DateTime.now().add(const Duration(hours: 6));
      final saved = _hubSave(lastUpdated: stamp).copyWith(gold: 40);
      for (final elapsed in const [
        Duration.zero,
        Duration(hours: 2),
        Duration(hours: -2),
      ]) {
        final result = OfflineProgress.applyOfflineProgress(
          saved,
          elapsed,
          clockRolledBack: true,
        );
        expect(result.secondsApplied, 0);
        expect(result.goldGained, 0);
        expect(result.state.lastUpdated, stamp);
        expect(result.state.metaDepth.comebackTier, 0);
      }
    });

    test('async path also leaves lastUpdated alone', () async {
      final stamp = DateTime.now().add(const Duration(hours: 6));
      final saved = _hubSave(lastUpdated: stamp);
      final result = await OfflineProgress.applyOfflineProgressAsync(
        saved,
        Duration.zero,
        clockRolledBack: true,
      );
      expect(result.secondsApplied, 0);
      expect(result.state.lastUpdated, stamp);
    });
  });

  group('director away credit', () {
    test('clock set back, then put right, pays only the real gap', () async {
      // The honest last save was 6h "ahead" of this device clock: the
      // player set the clock back 6h and opened the game.
      final honest = DateTime.now().add(const Duration(hours: 6));
      final seed = _hubSave(
        lastUpdated: honest,
        highestWallMs: honest.millisecondsSinceEpoch,
      ).copyWith(gold: 40, lifetimeGoldEarned: 40);
      final storage = InMemoryGameStorage(seed);
      final director = await _boot(seed, storage);
      expect(director.offlineSummary, isNull);

      // A live action during the rolled-back session stamps the device
      // clock. The save must not keep that rewound stamp.
      director.debugHoldSave(
        director.state.copyWith(lastUpdated: DateTime.now()),
      );
      expect(await director.debugTryPersist(), isTrue);
      final saved = (await storage.load())!;
      expect(
        saved.lastUpdated.millisecondsSinceEpoch,
        greaterThanOrEqualTo(honest.millisecondsSinceEpoch),
      );

      // The clock is put right 5 minutes after the honest save.
      final shift = honest.difference(
        DateTime.now().subtract(const Duration(minutes: 5)),
      );
      final corrected = _shiftBack(saved, shift);
      final again = await _boot(corrected);
      final applied = again.offlineSummary?.secondsApplied ?? 0;
      expect(applied, lessThanOrEqualTo(5 * 60 + 30));
    });

    test('a save stamped behind the high mark credits from the high mark', () async {
      // An older build saved a rewound lastUpdated. The high mark still
      // knows the party was paid up to 10 minutes ago.
      final now = DateTime.now();
      final seed = _hubSave(
        lastUpdated: now.subtract(const Duration(hours: 20)),
        highestWallMs:
            now.subtract(const Duration(minutes: 10)).millisecondsSinceEpoch,
      );
      final director = await _boot(seed);
      final applied = director.offlineSummary?.secondsApplied ?? 0;
      expect(applied, lessThanOrEqualTo(10 * 60 + 30));
    });

    test('a genuine 4-day absence leaves a 3-day comeback chest', () async {
      final seed = _hubSave(
        lastUpdated: DateTime.now().subtract(const Duration(days: 4)),
      );
      final director = await _boot(seed);
      expect(director.state.metaDepth.comebackTier, 3);
      expect(director.offlineSummary, isNotNull);
    });

    test('a clock set back opens no comeback chest', () async {
      final now = DateTime.now();
      final seed = _hubSave(
        lastUpdated: now.subtract(const Duration(days: 4)),
        highestWallMs: now.add(const Duration(hours: 1)).millisecondsSinceEpoch,
      );
      final director = await _boot(seed);
      expect(director.state.metaDepth.comebackTier, 0);
      expect(director.offlineSummary, isNull);
    });

    test('a forward jump without uptime opens no comeback chest', () async {
      DayClock.debugOffsetMinutes = 0;
      final now = DateTime.now();
      final last = now.subtract(const Duration(days: 4));
      // Only 20 minutes of uptime passed, but the calendar moved 4 days.
      ClockGuard.debugUptimeMs = 50 * 60 * 1000;
      final seed = _hubSave(
        lastUpdated: last,
        highestWallMs: last.millisecondsSinceEpoch,
        lastSessionWallMs: last.millisecondsSinceEpoch,
        lastSessionUptimeMs: 30 * 60 * 1000,
      );
      final director = await _boot(seed);
      expect(director.state.metaDepth.comebackTier, 0);
      // The capped gold window still pays as before.
      expect(director.offlineSummary, isNotNull);
    });
  });

  group('daily counters do not refill on a clock set back', () {
    final day = DateTime.utc(2026, 8, 9, 12);
    final yesterday = day.subtract(const Duration(days: 1));
    final tomorrow = day.add(const Duration(days: 1));

    test('day keys only roll forward', () {
      expect(DayClock.isLaterDay('', '2026-12-07'), isTrue);
      expect(DayClock.isLaterDay('junk', '2026-12-07'), isTrue);
      expect(DayClock.isLaterDay('2026-12-07', '2026-12-07'), isFalse);
      expect(DayClock.isLaterDay('2026-12-07', '2026-12-06'), isFalse);
      expect(DayClock.isLaterDay('2026-12-07', '2026-12-08'), isTrue);
      expect(DayClock.isLaterDay('2026-11-30', '2026-12-01'), isTrue);
      expect(DayClock.isLaterDay('2026-12-31', '2027-01-01'), isTrue);
      expect(DayClock.laterDayKey('2026-12-07', '2026-12-06'), '2026-12-07');
      expect(DayClock.laterDayKey('2026-12-07', '2026-12-08'), '2026-12-08');
      expect(DayClock.laterDayKey('', '2026-12-08'), '2026-12-08');
    });

    test('a claimed vault and check-in stay claimed after a date set back', () {
      final ready = GameLogic.createInitialState(now: day).copyWith(
        bossVictories: 1,
        metaDepth: MetaDepthState(
          dailyVaultDate: MetaSystems.dailyDateKey(day),
          dailyVaultClears: GameLogic.dailyVaultClearTarget,
          dailyVaultClaimed: false,
          checkInDay: 2,
          claimedSeasonRewards: [GameLogic.isoMonthKey(day)],
        ),
      );
      final claimed = GameLogic.claimDailyVault(ready, now: day);
      expect(claimed.metaDepth.dailyVaultClaimed, isTrue);
      expect(claimed.metaDepth.checkInDay, 3);

      final back = GameLogic.ensureDailyVault(claimed, now: yesterday);
      expect(back.metaDepth.dailyVaultClaimed, isTrue);
      expect(back.metaDepth.dailyVaultDate, MetaSystems.dailyDateKey(day));
      final reclaim = GameLogic.claimDailyVault(back, now: yesterday);
      expect(reclaim.metaDepth.checkInDay, 3);
      expect(reclaim.essence, back.essence);
      expect(reclaim.gold, back.gold);

      // Putting the clock right is still the same day.
      final forward = GameLogic.ensureDailyVault(back, now: day);
      expect(forward.metaDepth.dailyVaultClaimed, isTrue);

      // The real next day still opens a fresh vault.
      final next = GameLogic.ensureDailyVault(back, now: tomorrow);
      expect(next.metaDepth.dailyVaultClaimed, isFalse);
      expect(next.metaDepth.checkInDay, 3);
    });

    test('free CAMP ad claims survive a date set back and forward', () {
      var state = GameLogic.createInitialState(now: day).copyWith(
        essence: 40,
        ascensionLevel: 1,
      );
      for (var i = 0; i < 3; i++) {
        state = GameLogic.grantCampAdLevel(state, now: day);
      }
      expect(GameLogic.campAdClaimsToday(state, now: day), 3);
      expect(GameLogic.campAdClaimsToday(state, now: yesterday), 3);
      state = GameLogic.grantCampAdLevel(state, now: yesterday);
      expect(state.metaDepth.campAdUtc, AdBoost.utcDayKey(day));
      expect(GameLogic.campAdClaimsToday(state, now: day), 4);
      expect(GameLogic.campAdClaimsToday(state, now: tomorrow), 0);
    });

    test('LANTERN, pet stock, and the VIP ticket do not refill backwards', () {
      final todayKey = AdBoost.utcDayKey(day);
      const md = MetaDepthState();
      final wisp = md.copyWith(
        wispGiftUtcDay: todayKey,
        wispGiftClaimsToday: 2,
      );
      expect(WispGift.claimsToday(wisp, now: yesterday), 2);
      expect(WispGift.claimsToday(wisp, now: tomorrow), 0);

      final pets = md.copyWith(
        petErrandStockUtcDay: MetaSystems.dailyDateKey(day),
        petErrandStockRemaining: 0,
      );
      expect(
        PetErrandStock.rollDay(pets, now: yesterday).petErrandStockRemaining,
        0,
      );
      expect(
        PetErrandStock.rollDay(pets, now: tomorrow).petErrandStockRemaining,
        PetErrandStock.maxCredits(pets),
      );

      final vip = md.copyWith(adFree: true, adFreeDailyClaimUtc: todayKey);
      expect(AdBoost.canClaimAdFreeDaily(vip, now: day), isFalse);
      expect(AdBoost.canClaimAdFreeDaily(vip, now: yesterday), isFalse);
      expect(AdBoost.canClaimAdFreeDaily(vip, now: tomorrow), isTrue);
    });

    test('a claimed Daily Run is not reopened by a date set back', () {
      final claimed = GameLogic.createInitialState(now: day).copyWith(
        lastDailyDate: MetaSystems.dailyDateKey(day),
        dailyClaimed: true,
      );
      expect(MetaSystems.isDailyClaimedToday(claimed, now: yesterday), isTrue);
      final entered = GameLogic.enterDaily(claimed, now: yesterday);
      expect(entered.inDungeon, isFalse);
      expect(entered.lastDailyDate, MetaSystems.dailyDateKey(day));
      expect(MetaSystems.isDailyClaimedToday(claimed, now: tomorrow), isFalse);
    });
  });
}
