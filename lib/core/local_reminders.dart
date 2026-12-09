import 'package:flutter/foundation.dart';

import 'chase_contract.dart';
import 'funnel_analytics.dart';
import 'game_logic.dart';
import 'game_state.dart';
import 'gold_income.dart';
import 'live_event.dart';
import 'offline_progress.dart';
import 'return_week.dart';

/// One scheduled away ping (id is stable so each kind overwrites itself).
class LocalPing {
  const LocalPing({
    required this.id,
    required this.fireAt,
    required this.title,
    required this.body,
  });

  static const goldId = 1;
  static const morningId = 2;
  static const petId = 3;
  static const eveningId = 4;
  static const capId = 6;
  static const debugId = 7;
  static const lapse3Id = 8;
  static const lapse7Id = 9;
  static const liveEventId = 10;
  static const day1Id = 11;

  final int id;
  final DateTime fireAt;
  final String title;
  final String body;

  /// Analytics `kind` for a notification id: which ping was opened.
  static String kindFor(int? id) => switch (id) {
    goldId => 'gold_full',
    morningId => 'morning',
    petId => 'pet',
    eveningId => 'evening',
    ChestTray.id => 'chest_tray',
    capId => 'fight_cap',
    debugId => 'debug',
    lapse3Id => 'lapse_3d',
    lapse7Id => 'lapse_7d',
    liveEventId => 'live_event',
    day1Id => 'day1_same_hour',
    _ => 'unknown',
  };
}

/// Silent chest line shown while hub gold fills. Not a ping.
class ChestTray {
  const ChestTray({required this.fullAt, required this.body});

  static const id = 5;
  static const title = 'Gold filling';

  final DateTime fullAt;
  final String body;
}

/// Growth-mandate local reminders: opt-in after a milestone, ≤2 pings per UTC day.
abstract final class LocalReminders {
  static const int maxPerUtcDay = 2;
  static const Duration horizon = Duration(hours: 36);
  static const Duration slotLead = Duration(minutes: 45);
  static const int morningHour = 8;
  static const int eveningHour = 20;
  static const int quietStartHour = 22;
  static const Duration capNearLead = Duration(minutes: 45);

  /// One ping after 3 days and one after 7 days of not opening the game.
  /// Nothing after that. Opening the game cancels both.
  /// Day-1 ping: a little before the hour they played today, tomorrow.
  /// A new player's own free time beats the fixed 8:00 / 20:00 slots.
  static const Duration day1Delay = Duration(hours: 23);
  static const int lapseHour = 19;
  static const int lapseFirstDays = 3;
  static const int lapseSecondDays = 7;
  static const String title = 'Idle Party';
  static const String caveBodyNew = 'Your party is ready when you are.';
  static const String optInTitle = 'A quiet ping?';

  static String get optInBody =>
      'Your party keeps fighting while the app is closed. '
      'In the morning: today\'s job. In the evening: a prize is waiting. '
      'Never between 10pm and 8am. Turn off anytime in SETTINGS.';

  static bool milestoneReached(GameState state) {
    if (state.bossVictories < 1) return false;
    return FunnelAnalytics.has(state, FunnelAnalytics.firstEnter) ||
        state.highestFloorCleared >= 1 ||
        state.metaDepth.lifetimeFloorClears >= 1 ||
        state.ascensionLevel >= 1;
  }

  /// A floor is done, or a boss fell. Loot alone is not enough.
  static bool _playedAFloor(GameState state) =>
      state.highestFloorCleared >= 1 ||
      state.metaDepth.lifetimeFloorClears >= 1 ||
      state.bossVictories > 0;

  /// Hub card once the first boss is down, on a calm screen.
  /// Never on install, never on first loot, never in a fight.
  static bool shouldOfferOptIn(GameState state) {
    if (state.inDungeon) return false;
    if (state.bossVictories < 1) return false;
    if (state.metaDepth.notifyPrompted || state.metaDepth.notifyOptIn) {
      return false;
    }
    return _playedAFloor(state);
  }

  /// Same ask when a later floor is clear. The first floor's stairs still
  /// wait — the hub card covers leaving the cave.
  static bool shouldOfferOnFloorClear(
    GameState state, {
    required bool floorClear,
  }) {
    // Town or next session only — never over a floor-clear reward moment.
    return false;
  }

  /// SETTINGS row after the milestone (or after they already answered).
  static bool showSettingsToggle(GameState state) =>
      milestoneReached(state) ||
      state.metaDepth.notifyPrompted ||
      state.metaDepth.notifyOptIn;

  /// Morning ping names the same job the hub TODAY card shows.
  static String morningChaseBody(GameState state) {
    final title = ChaseContract.fromState(state).title.trim();
    if (title.isEmpty) return appointmentBody(state);
    return 'Today: $title';
  }

  static String appointmentBody(GameState state) {
    if (!GameLogic.showDailyChase(state)) return caveBodyNew;
    final pay = GameLogic.checkInPayout(state);
    if (state.metaDepth.dailyVaultClaimed) {
      if (ReturnWeek.active(state)) {
        return 'Tomorrow: ${ReturnWeek.caveName(state)}. '
            '${pay.name}, ${pay.hookPrize}.';
      }
      return 'Tomorrow: ${pay.name}, ${pay.hookPrize}.';
    }
    if (GameLogic.canClaimDailyVault(state)) {
      return 'Claim ${pay.hookPrize} before the day ends.';
    }
    if (ReturnWeek.active(state)) {
      return 'One cave, ${ReturnWeek.caveName(state)}, fills today\'s vault.';
    }
    return 'One cave fills today\'s vault.';
  }

  static String chestFullBody(GameState state) {
    final gold = _chestGold(state);
    return '${GoldIncome.groupDigits(gold)} gold is waiting. '
        'The chest is full and takes no more.';
  }

  static String chestFillBody(GameState state) {
    final gold = _chestGold(state);
    return 'Chest fills to ${GoldIncome.groupDigits(gold)} gold, then stops.';
  }

  /// Ongoing tray while the hub chest fills. Null in a fight.
  static ChestTray? chestTray(GameState state, DateTime now) {
    if (!state.metaDepth.notifyOptIn) return null;
    if (!milestoneReached(state)) return null;
    if (state.inDungeon) return null;
    return ChestTray(
      fullAt: now.add(Duration(seconds: GoldIncome.hubChestCapSecFor(state))),
      body: chestFillBody(state),
    );
  }

  static List<LocalPing> plan(GameState state, DateTime now) {
    if (!state.metaDepth.notifyOptIn) return const [];
    if (!milestoneReached(state)) return const [];
    final fired = <int>[
      for (final ms in state.metaDepth.notifyPingMs)
        if (ms <= now.millisecondsSinceEpoch) ms,
    ];
    final candidates = <({LocalPing ping, int rank})>[];
    final day1 = day1Ping(state, now);
    if (day1 != null) candidates.add((ping: day1, rank: 0));
    final petAt = _petFireAt(state, now);
    if (petAt != null) {
      candidates.add((
        ping: LocalPing(
          id: LocalPing.petId,
          fireAt: petAt,
          title: title,
          body: _petBody(state),
        ),
        rank: 0,
      ));
    }
    final eventPing = _liveEventPing(now);
    if (eventPing != null) candidates.add((ping: eventPing, rank: 0));
    if (_schedulesFightCap(state)) {
      final capSec = OfflineProgress.dungeonAwayCapSec(state);
      final capAt = state.lastUpdated.add(Duration(seconds: capSec));
      final hours = capSec ~/ 3600;
      var desired = capAt.subtract(capNearLead);
      if (!desired.isAfter(now)) desired = capAt;
      final fireAt = _deliverAt(desired, now);
      if (fireAt != null) {
        candidates.add((
          ping: LocalPing(
            id: LocalPing.capId,
            fireAt: fireAt,
            title: title,
            body: 'Your party is near the ${hours}h cap.',
          ),
          rank: 0,
        ));
      }
    }
    if (!state.inDungeon) {
      final fullAt = now.add(
        Duration(seconds: GoldIncome.hubChestCapSecFor(state)),
      );
      candidates.add((
        ping: LocalPing(
          id: LocalPing.goldId,
          fireAt: fullAt,
          title: title,
          body: chestFullBody(state),
        ),
        rank: 1,
      ));
    }
    for (final slot in <(int, int)>[
      (morningHour, LocalPing.morningId),
      (eveningHour, LocalPing.eveningId),
    ]) {
      final at = nextClock(now, slot.$1);
      if (at.difference(now) < slotLead) continue;
      final body = slot.$2 == LocalPing.morningId
          ? morningChaseBody(state)
          : appointmentBody(state);
      candidates.add((
        ping: LocalPing(id: slot.$2, fireAt: at, title: title, body: body),
        rank: 2,
      ));
    }
    candidates.sort((a, b) {
      final rank = a.rank.compareTo(b.rank);
      if (rank != 0) return rank;
      return a.ping.fireAt.compareTo(b.ping.fireAt);
    });
    final counted = <int>[...fired];
    final accepted = <LocalPing>[];
    for (final candidate in candidates) {
      final at = _deliverAt(candidate.ping.fireAt, now);
      if (at == null) continue;
      if (_countOnUtcDay(counted, at) >= maxPerUtcDay) continue;
      final ping = at == candidate.ping.fireAt
          ? candidate.ping
          : LocalPing(
              id: candidate.ping.id,
              fireAt: at,
              title: candidate.ping.title,
              body: candidate.ping.body,
            );
      accepted.add(ping);
      counted.add(at.millisecondsSinceEpoch);
    }
    accepted.sort((a, b) => a.fireAt.compareTo(b.fireAt));
    return accepted;
  }

  /// Install day and the day after: one ping about a day after this
  /// session, at nearly the same clock time. Null later. Rank 0 in [plan],
  /// so it takes one of the two daily slots that day.
  static LocalPing? day1Ping(GameState state, DateTime now) {
    final installMs = state.metaDepth.funnelInstallMs;
    if (installMs <= 0) return null;
    final install = DateTime.fromMillisecondsSinceEpoch(installMs, isUtc: true);
    if (FunnelAnalytics.utcCalendarDaysApart(install, now.toUtc()) > 1) {
      return null;
    }
    return LocalPing(
      id: LocalPing.day1Id,
      fireAt: now.add(day1Delay),
      title: title,
      body: day1Body(state),
    );
  }

  /// Names what waits: the gold the cave earned and today's vault prize.
  static String day1Body(GameState state) {
    const lead = 'Your party kept fighting while you were away.';
    if (!GameLogic.showDailyChase(state)) return '$lead Come collect the gold.';
    final pay = GameLogic.checkInPayout(state);
    return '$lead Gold is waiting, and ${pay.name} pays ${pay.hookPrize}.';
  }

  /// Two win-back pings for a player who stops opening the game: one at
  /// [lapseFirstDays] and one at [lapseSecondDays], at [lapseHour] local time.
  /// Scheduled each time the app goes to the background and cancelled when it
  /// opens, so they only fire for a player who stayed away. These sit beyond
  /// [horizon] on purpose and are not part of [plan].
  static List<LocalPing> lapsePings(GameState state, DateTime now) {
    if (!state.metaDepth.notifyOptIn) return const [];
    if (!milestoneReached(state)) return const [];
    return [
      LocalPing(
        id: LocalPing.lapse3Id,
        fireAt: bumpOutOfQuietHours(
          nextClock(now.add(const Duration(days: lapseFirstDays)), lapseHour),
        ),
        title: title,
        body:
            'Your party has been busy for 3 days. '
            'Open the game to collect what it earned.',
      ),
      LocalPing(
        id: LocalPing.lapse7Id,
        fireAt: bumpOutOfQuietHours(
          nextClock(now.add(const Duration(days: lapseSecondDays)), lapseHour),
        ),
        title: title,
        body:
            'A week away. Your party is waiting, '
            'and what it earned is still yours.',
      ),
    ];
  }

  /// One ping when a published live event opens. Quiet hours still apply;
  /// a window that would be over by the time the ping lands gets none.
  static LocalPing? _liveEventPing(DateTime now) {
    final startUtc = LiveEvent.upcomingStart(now);
    final endUtc = LiveEvent.windowEnd();
    if (startUtc == null || endUtc == null) return null;
    final start = now.isUtc ? startUtc : startUtc.toLocal();
    final at = _deliverAt(start, now);
    if (at == null || !at.toUtc().isBefore(endUtc)) return null;
    return LocalPing(
      id: LocalPing.liveEventId,
      fireAt: start,
      title: title,
      body: LiveEvent.startPingBody(),
    );
  }

  static GameState recordPlan(
    GameState state,
    List<LocalPing> pings, {
    required DateTime now,
  }) {
    final kept = <int>[
      for (final ms in state.metaDepth.notifyPingMs)
        if (ms <= now.millisecondsSinceEpoch) ms,
    ];
    final next = <int>[
      ...kept,
      ...pings.map((p) => p.fireAt.millisecondsSinceEpoch),
    ];
    final cutoff = now
        .toUtc()
        .subtract(const Duration(days: 3))
        .millisecondsSinceEpoch;
    next.removeWhere((ms) => ms < cutoff);
    if (_sameInts(next, state.metaDepth.notifyPingMs)) return state;
    return state.copyWith(
      metaDepth: state.metaDepth.copyWith(notifyPingMs: List<int>.from(next)),
    );
  }

  static GameState clearFuture(GameState state, DateTime now) {
    final kept = <int>[
      for (final ms in state.metaDepth.notifyPingMs)
        if (ms <= now.millisecondsSinceEpoch) ms,
    ];
    if (_sameInts(kept, state.metaDepth.notifyPingMs)) return state;
    return state.copyWith(
      metaDepth: state.metaDepth.copyWith(notifyPingMs: kept),
    );
  }

  static GameState setOptIn(GameState state, {required bool enabled}) {
    final prompted = true;
    if (state.metaDepth.notifyOptIn == enabled &&
        state.metaDepth.notifyPrompted == prompted &&
        (enabled || state.metaDepth.notifyPingMs.isEmpty)) {
      return state;
    }
    return state.copyWith(
      metaDepth: state.metaDepth.copyWith(
        notifyOptIn: enabled,
        notifyPrompted: prompted,
        notifyPingMs: enabled ? state.metaDepth.notifyPingMs : const <int>[],
      ),
    );
  }

  static DateTime utcDay(DateTime t) {
    final u = t.toUtc();
    return DateTime.utc(u.year, u.month, u.day);
  }

  /// Next [hour]:00 in the same zone as [now]. At least [slotLead] ahead.
  /// Hub with auto cave: the fight sim runs while away even though the save
  /// still says hub until the player returns.
  static bool _schedulesFightCap(GameState state) {
    if (state.inDungeon) return true;
    if (!state.autoCaveOnLeave) return false;
    return _playedAFloor(state);
  }

  /// Local wall clock — no pings between [quietStartHour] and [morningHour].
  @visibleForTesting
  static bool isQuietLocalHour(DateTime t) {
    final h = t.hour;
    return h >= quietStartHour || h < morningHour;
  }

  @visibleForTesting
  static DateTime bumpOutOfQuietHours(DateTime t) {
    if (!isQuietLocalHour(t)) return t;
    if (t.hour >= quietStartHour) {
      return DateTime(t.year, t.month, t.day + 1, morningHour);
    }
    return DateTime(t.year, t.month, t.day, morningHour);
  }

  static DateTime? _deliverAt(DateTime desired, DateTime now) {
    var at = bumpOutOfQuietHours(desired);
    if (!at.isAfter(now.add(slotLead))) {
      at = bumpOutOfQuietHours(now.add(slotLead));
    }
    if (!at.isAfter(now)) return null;
    if (at.difference(now) > horizon) return null;
    return at;
  }

  static DateTime nextClock(DateTime now, int hour) {
    final DateTime slot;
    if (now.isUtc) {
      slot = DateTime.utc(now.year, now.month, now.day, hour);
    } else {
      slot = DateTime(now.year, now.month, now.day, hour);
    }
    if (slot.isAfter(now.add(slotLead))) return slot;
    return slot.add(const Duration(days: 1));
  }

  static int _chestGold(GameState state) =>
      GoldIncome.hubGoldForSeconds(state, GoldIncome.hubChestCapSecFor(state));

  static DateTime? _petFireAt(GameState state, DateTime now) {
    final endsMs = state.metaDepth.petErrandEndsMs;
    final id = state.metaDepth.petErrandPetId;
    if (id.isEmpty || endsMs <= 0) return null;
    final at = DateTime.fromMillisecondsSinceEpoch(endsMs, isUtc: now.isUtc);
    if (!at.isAfter(now)) return null;
    return at;
  }

  static String _petBody(GameState state) {
    final id = state.metaDepth.petErrandPetId;
    for (final pet in state.ownedPets) {
      if (pet.id == id) return '${pet.name} is home. Open and claim.';
    }
    return 'Your pet is home. Open and claim.';
  }

  static int _countOnUtcDay(List<int> pingMs, DateTime fireAt) {
    final day = utcDay(fireAt);
    var n = 0;
    for (final ms in pingMs) {
      final t = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
      if (utcDay(t) == day) n++;
    }
    return n;
  }

  static bool _sameInts(List<int> a, List<int> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
