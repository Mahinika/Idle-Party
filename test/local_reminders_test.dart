import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/chase_contract.dart';
import 'package:idle_party/core/funnel_analytics.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/gold_income.dart';
import 'package:idle_party/core/local_reminders.dart';
import 'package:idle_party/core/offline_progress.dart';
import 'package:idle_party/models/pet.dart';
import 'package:idle_party/models/meta_depth.dart';
import 'package:idle_party/ui/meta/notify_opt_in.dart';

GameState _afterFirstLoot({bool inDungeon = false}) {
  final now = DateTime.utc(2026, 9, 12, 14);
  var state = FunnelAnalytics.onNewInstall(
    GameLogic.createInitialState(now: now),
    now,
  ).state;
  state = FunnelAnalytics.onFirstEnter(state, now, dungeonId: 'sandy').state;
  state = FunnelAnalytics.onFirstReward(state).state;
  if (inDungeon) {
    state = state.copyWith(inDungeon: true);
  }
  return state;
}

GameState _afterFirstBoss({bool inDungeon = false}) =>
    _afterFirstLoot(inDungeon: inDungeon).copyWith(
      bossVictories: 1,
      highestFloorCleared: 1,
    );

/// Same party, installed a week earlier: past the day-1 ping window.
GameState _pastDay1(GameState state) => state.copyWith(
  metaDepth: state.metaDepth.copyWith(
    funnelInstallMs: DateTime.utc(2026, 9, 5, 14).millisecondsSinceEpoch,
  ),
);

void main() {
  test('new save never offers the ping card', () {
    final state = GameLogic.createInitialState(now: DateTime.utc(2026, 9, 12));
    expect(LocalReminders.shouldOfferOptIn(state), isFalse);
    expect(LocalReminders.showSettingsToggle(state), isFalse);
    expect(LocalReminders.plan(state, DateTime.utc(2026, 9, 12)), isEmpty);
  });

  test('first_enter alone is not enough — wait for a reward', () {
    final now = DateTime.utc(2026, 9, 12, 14);
    var state = FunnelAnalytics.onNewInstall(
      GameLogic.createInitialState(now: now),
      now,
    ).state;
    state = FunnelAnalytics.onFirstEnter(state, now, dungeonId: 'sandy').state;
    expect(LocalReminders.shouldOfferOptIn(state), isFalse);
  });

  test('first loot is not the ping — wait until a floor is cleared', () {
    final hub = _afterFirstLoot();
    expect(LocalReminders.shouldOfferOptIn(hub), isFalse);
    expect(
      LocalReminders.shouldOfferOptIn(
        hub.copyWith(
          highestFloorCleared: 1,
          bossVictories: 1,
          metaDepth: hub.metaDepth.copyWith(dungeonEnterCount: 1),
        ),
      ),
      isTrue,
      reason: 'the first boss is down and the player is on a calm hub',
    );
    expect(
      LocalReminders.shouldOfferOptIn(
        hub.copyWith(
          metaDepth: hub.metaDepth.copyWith(hubAfkSec: 60),
        ),
      ),
      isFalse,
    );
    expect(LocalReminders.showSettingsToggle(hub), isFalse);
    expect(
      LocalReminders.showSettingsToggle(
        hub.copyWith(highestFloorCleared: 1, bossVictories: 1),
      ),
      isTrue,
    );
  });

  test('after the first boss, offer once — never in a fight', () {
    final ticking = _afterFirstLoot().copyWith(
      bossVictories: 1,
      metaDepth: _afterFirstLoot().metaDepth.copyWith(dungeonEnterCount: 2),
    );
    expect(LocalReminders.shouldOfferOptIn(ticking), isTrue);
    expect(LocalReminders.showSettingsToggle(ticking), isTrue);
    expect(
      LocalReminders.shouldOfferOptIn(ticking.copyWith(inDungeon: true)),
      isFalse,
    );
    expect(
      LocalReminders.shouldOfferOnFloorClear(
        ticking.copyWith(inDungeon: true),
        floorClear: false,
      ),
      isFalse,
    );
    expect(
      LocalReminders.shouldOfferOnFloorClear(
        ticking.copyWith(inDungeon: true),
        floorClear: true,
      ),
      isFalse,
    );
    expect(
      LocalReminders.shouldOfferOnFloorClear(
        _afterFirstLoot().copyWith(inDungeon: true),
        floorClear: true,
      ),
      isFalse,
    );

    final dismissed = LocalReminders.setOptIn(ticking, enabled: false);
    expect(LocalReminders.shouldOfferOptIn(dismissed), isFalse);
    expect(dismissed.metaDepth.notifyPrompted, isTrue);
    expect(dismissed.metaDepth.notifyOptIn, isFalse);
  });

  test('opt-in plans chest full and morning or evening, never KEY', () {
    final now = DateTime.utc(2026, 9, 12, 8);
    final opted = LocalReminders.setOptIn(
      _pastDay1(_afterFirstBoss().copyWith(autoCaveOnLeave: false)),
      enabled: true,
    );
    final pings = LocalReminders.plan(opted, now);
    expect(pings.map((p) => p.id), contains(LocalPing.goldId));
    expect(
      pings.map((p) => p.id),
      containsAll([LocalPing.morningId, LocalPing.eveningId]),
    );
    final byDay = <DateTime, int>{};
    for (final ping in pings) {
      expect(ping.fireAt.difference(now) <= LocalReminders.horizon, isTrue);
      final day = LocalReminders.utcDay(ping.fireAt);
      byDay[day] = (byDay[day] ?? 0) + 1;
    }
    expect(byDay.values.every((n) => n <= LocalReminders.maxPerUtcDay), isTrue);
    final gold = pings.firstWhere((p) => p.id == LocalPing.goldId);
    expect(
      gold.fireAt.difference(now),
      Duration(seconds: GoldIncome.hubChestCapSec),
    );
    final amount = GoldIncome.groupDigits(
      GoldIncome.hubGoldForSeconds(opted, GoldIncome.hubChestCapSec),
    );
    expect(gold.body, contains(amount));
    expect(gold.body.toLowerCase(), contains('full'));
    expect(pings.map((p) => p.id), isNot(contains(LocalPing.capId)));
    final tray = LocalReminders.chestTray(opted, now);
    expect(tray, isNotNull);
    expect(tray!.body, contains(amount));
    final blob = pings
        .map((p) => '${p.title} ${p.body}')
        .join(' ')
        .toLowerCase();
    expect(blob, contains('gold'));
    expect(blob, isNot(contains('key')));
    expect(blob, isNot(contains('essence')));
    expect(blob, isNot(contains('combat')));
    expect(LocalReminders.optInBody.toLowerCase(), contains('settings'));
    expect(LocalReminders.optInBody.toLowerCase(), contains('today\'s job'));
    expect(LocalReminders.optInBody.toLowerCase(), contains('evening'));
    expect(LocalReminders.optInBody.toLowerCase(), contains('keeps fighting'));
    expect(LocalReminders.optInBody.toLowerCase(), isNot(contains('key')));
  });

  test('a live cave schedules the fight cap ping', () {
    final now = DateTime.utc(2026, 9, 12, 8);
    final cave = LocalReminders.setOptIn(
      _afterFirstBoss(inDungeon: true).copyWith(lastUpdated: now),
      enabled: true,
    );
    final pings = LocalReminders.plan(cave, now);
    final cap = pings.where((p) => p.id == LocalPing.capId);
    expect(cap, isNotEmpty);
    expect(cap.first.body, 'Your party is near the 8h cap.');
    expect(
      cap.first.fireAt.difference(now),
      Duration(seconds: OfflineProgress.dungeonAwayCapSec(cave)) -
          LocalReminders.capNearLead,
    );
  });

  test('hub with auto cave schedules the fight cap ping', () {
    final now = DateTime.utc(2026, 9, 12, 10);
    final hub = LocalReminders.setOptIn(
      _afterFirstBoss().copyWith(
        lastUpdated: now,
        autoCaveOnLeave: true,
      ),
      enabled: true,
    );
    final cap = LocalReminders.plan(hub, now).where((p) => p.id == LocalPing.capId);
    expect(cap, isNotEmpty);
    expect(cap.first.body, contains('near'));
  });

  test('auto cave off on the hub skips the fight cap ping', () {
    final now = DateTime.utc(2026, 9, 12, 10);
    final hub = LocalReminders.setOptIn(
      _afterFirstBoss().copyWith(
        lastUpdated: now,
        autoCaveOnLeave: false,
      ),
      enabled: true,
    );
    expect(
      LocalReminders.plan(hub, now).map((p) => p.id),
      isNot(contains(LocalPing.capId)),
    );
  });

  test('quiet hours bump a late-night gold ping to morning', () {
    final now = DateTime.utc(2026, 9, 12, 14);
    final opted = LocalReminders.setOptIn(_afterFirstBoss(), enabled: true);
    final rawFull = now.add(Duration(seconds: GoldIncome.hubChestCapSec));
    expect(LocalReminders.isQuietLocalHour(rawFull), isTrue);
    final gold = LocalReminders.plan(opted, now).firstWhere(
      (p) => p.id == LocalPing.goldId,
    );
    expect(LocalReminders.isQuietLocalHour(gold.fireAt), isFalse);
    expect(gold.fireAt.hour, LocalReminders.morningHour);
    expect(gold.fireAt.day, greaterThan(now.day));
  });

  test('after the first boss the prize ping names the check-in', () {
    final now = DateTime.utc(2026, 9, 12, 8);
    final opted = LocalReminders.setOptIn(
      _afterFirstLoot().copyWith(bossVictories: 1),
      enabled: true,
    );
    expect(
      LocalReminders.appointmentBody(opted).toLowerCase(),
      contains('one cave'),
    );
    expect(
      LocalReminders.appointmentBody(opted).toLowerCase(),
      isNot(contains('check-in')),
    );
    expect(
      LocalReminders.appointmentBody(opted).toLowerCase(),
      isNot(contains('key')),
    );

    final ready = opted.copyWith(
      metaDepth: opted.metaDepth.copyWith(
        dailyVaultClears: GameLogic.dailyVaultClearTarget,
      ),
    );
    expect(
      LocalReminders.appointmentBody(ready).toLowerCase(),
      contains('before the day ends'),
    );
    expect(LocalReminders.appointmentBody(ready).toLowerCase(), contains('essence'));

    final claimed = opted.copyWith(
      metaDepth: opted.metaDepth.copyWith(dailyVaultClaimed: true),
    );
    expect(LocalReminders.appointmentBody(claimed), contains('Check-in'));
    expect(
      LocalReminders.appointmentBody(claimed).toLowerCase(),
      contains('tomorrow'),
    );

    for (final sample in [opted, ready, claimed]) {
      for (final ping in LocalReminders.plan(sample, now)) {
        if (ping.id == LocalPing.morningId) {
          expect(ping.body, LocalReminders.morningChaseBody(sample));
        }
        if (ping.id == LocalPing.eveningId) {
          expect(ping.body, LocalReminders.appointmentBody(sample));
        }
      }
    }
  });

  test('the morning ping names today\'s chase', () {
    final now = DateTime.utc(2026, 9, 12, 6);
    final opted = LocalReminders.setOptIn(
      _afterFirstLoot(inDungeon: true).copyWith(
        bossVictories: 1,
        highestFloorCleared: 2,
      ),
      enabled: true,
    );
    final morning = LocalReminders.plan(opted, now).firstWhere(
      (p) => p.id == LocalPing.morningId,
    );
    final title = ChaseContract.fromState(opted).title;
    expect(morning.body, 'Today: $title');
    expect(morning.fireAt.hour, LocalReminders.morningHour);
    expect(morning.body.toLowerCase(), contains('cave'));
  });

  test('a dungeon leave does not promise hub gold', () {
    final now = DateTime.utc(2026, 9, 12, 8);
    final opted = LocalReminders.setOptIn(
      _afterFirstLoot(inDungeon: true),
      enabled: true,
    );
    final pings = LocalReminders.plan(opted, now);
    expect(pings.where((p) => p.id == LocalPing.goldId), isEmpty);
    expect(LocalReminders.chestTray(opted, now), isNull);
  });

  test('a pet coming home keeps a ping slot over the evening prize', () {
    final now = DateTime.utc(2026, 9, 12, 8);
    const pet = Pet(
      id: 'cave_bat_1',
      name: 'Cave Bat',
      attackBonus: 3,
      speciesId: 'cave_bat',
    );
    var state = _afterFirstBoss().copyWith(ownedPets: const [pet]);
    state = GameLogic.sendPetErrand(state, pet.id, 4, now: now);
    state = LocalReminders.setOptIn(state, enabled: true);
    final pings = LocalReminders.plan(state, now);
    expect(pings.map((p) => p.id), contains(LocalPing.petId));
    expect(pings.map((p) => p.id), contains(LocalPing.goldId));
    expect(pings.map((p) => p.id), isNot(contains(LocalPing.eveningId)));
    expect(
      pings.firstWhere((p) => p.id == LocalPing.petId).body,
      contains('Cave Bat is home'),
    );
  });

  test('UTC day cap skips a same-day gold ping when two already fired', () {
    final now = DateTime.utc(2026, 9, 12, 10);
    var state = LocalReminders.setOptIn(
      _pastDay1(_afterFirstBoss()),
      enabled: true,
    );
    state = state.copyWith(
      metaDepth: state.metaDepth.copyWith(
        notifyPingMs: [
          DateTime.utc(2026, 9, 12, 1).millisecondsSinceEpoch,
          DateTime.utc(2026, 9, 12, 2).millisecondsSinceEpoch,
        ],
      ),
    );
    final pings = LocalReminders.plan(state, now);
    expect(pings.map((p) => p.id), contains(LocalPing.morningId));
    for (final ping in pings) {
      if (ping.id == LocalPing.goldId) {
        // Quiet hours moved chest-full off the capped UTC day.
        expect(
          LocalReminders.utcDay(ping.fireAt),
          isNot(LocalReminders.utcDay(now)),
        );
      } else {
        expect(
          LocalReminders.utcDay(ping.fireAt),
          isNot(LocalReminders.utcDay(now)),
        );
      }
    }
  });

  test('legacy metaDepth omits reminder fields', () {
    final md = MetaDepthState.fromJson(<String, dynamic>{'weeklyProgress': 1});
    expect(md.notifyOptIn, isFalse);
    expect(md.notifyPrompted, isFalse);
    expect(md.notifyPingMs, isEmpty);

    final opted = LocalReminders.setOptIn(_afterFirstBoss(), enabled: true);
    final round = MetaDepthState.fromJson(opted.metaDepth.toJson());
    expect(round.notifyOptIn, isTrue);
    expect(round.notifyPrompted, isTrue);
  });

  test('Rebirth keeps notify opt-in', () {
    final now = DateTime.utc(2026, 9, 12, 14);
    var state = LocalReminders.setOptIn(_afterFirstBoss(), enabled: true);
    state = GameLogic.ascend(state, now: now);
    expect(state.metaDepth.notifyOptIn, isTrue);
    expect(state.metaDepth.notifyPrompted, isTrue);
  });

  test(
    'background pause records the plan; resume drops unsent futures',
    () async {
      final opted = LocalReminders.setOptIn(_afterFirstBoss(), enabled: true);
      final director = GameDirector.preview(initialState: opted);
      addTearDown(director.dispose);
      director.setAppPaused(true);
      await Future<void>.delayed(Duration.zero);
      expect(director.state.metaDepth.notifyPingMs, isNotEmpty);
      // Up to 4 pings inside the 36 h horizon plus the day 3 and day 7 win-backs.
      expect(
        director.state.metaDepth.notifyPingMs.length,
        lessThanOrEqualTo(4 + 2),
      );
      director.setAppPaused(false);
      await Future<void>.delayed(Duration.zero);
      expect(director.state.metaDepth.notifyPingMs, isEmpty);
    },
  );

  testWidgets('NOT NOW marks prompted and does not enable pings', (
    tester,
  ) async {
    final director = GameDirector.preview(initialState: _afterFirstLoot());
    addTearDown(director.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => TextButton(
            onPressed: () => NotifyOptInOverlay.show(ctx, director),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text(LocalReminders.optInTitle), findsOneWidget);
    expect(find.textContaining('KEY'), findsNothing);
    await tester.tap(find.text('LATER'));
    await tester.pumpAndSettle();
    expect(director.state.metaDepth.notifyPrompted, isTrue);
    expect(director.state.metaDepth.notifyOptIn, isFalse);
  });

  testWidgets('YES closes the card before OS permission returns', (
    tester,
  ) async {
    final director = GameDirector.preview(initialState: _afterFirstLoot());
    addTearDown(director.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => TextButton(
            onPressed: () => NotifyOptInOverlay.show(ctx, director),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('YES'));
    await tester.pumpAndSettle();
    expect(find.text(LocalReminders.optInTitle), findsNothing);
  });
  test('win-back pings: day 3 and day 7, only after opt-in, never in quiet hours', () {
    final now = DateTime(2026, 9, 12, 14);
    final plain = _afterFirstBoss();
    expect(LocalReminders.lapsePings(plain, now), isEmpty);

    final opted = LocalReminders.setOptIn(plain, enabled: true);
    final pings = LocalReminders.lapsePings(opted, now);
    expect(pings.map((p) => p.id), [LocalPing.lapse3Id, LocalPing.lapse7Id]);
    for (final ping in pings) {
      expect(LocalReminders.isQuietLocalHour(ping.fireAt), isFalse);
      expect(ping.fireAt.hour, LocalReminders.lapseHour);
    }
    final first = pings.first.fireAt.difference(now);
    final second = pings.last.fireAt.difference(now);
    expect(first.inHours, inInclusiveRange(2 * 24 + 4, 3 * 24 + 5));
    expect(second.inHours, inInclusiveRange(6 * 24 + 4, 7 * 24 + 5));
    expect(first > LocalReminders.horizon, isTrue);

    final off = LocalReminders.setOptIn(opted, enabled: false);
    expect(LocalReminders.lapsePings(off, now), isEmpty);
  });

  test('install day plans a day-1 ping near the same hour tomorrow', () {
    final now = DateTime.utc(2026, 9, 12, 16);
    final opted = LocalReminders.setOptIn(_afterFirstBoss(), enabled: true);
    final pings = LocalReminders.plan(opted, now);
    final day1 = pings.firstWhere((p) => p.id == LocalPing.day1Id);
    final want = LocalReminders.bumpOutOfQuietHours(
      now.add(LocalReminders.day1Delay),
    );
    expect(day1.fireAt, want);
    expect(LocalReminders.isQuietLocalHour(day1.fireAt), isFalse);
    expect(day1.body, contains('kept fighting'));
    expect(day1.body, contains('Check-in'));
    final byDay = <DateTime, int>{};
    for (final ping in pings) {
      final day = LocalReminders.utcDay(ping.fireAt);
      byDay[day] = (byDay[day] ?? 0) + 1;
    }
    expect(byDay.values.every((n) => n <= LocalReminders.maxPerUtcDay), isTrue);
    expect(LocalPing.kindFor(LocalPing.day1Id), 'day1_same_hour');
  });

  test('day after install still gets the day-1 ping; day 2 does not', () {
    final opted = LocalReminders.setOptIn(_afterFirstBoss(), enabled: true);
    final nextDay = DateTime.utc(2026, 9, 13, 18);
    expect(LocalReminders.day1Ping(opted, nextDay), isNotNull);
    final dayTwo = DateTime.utc(2026, 9, 14, 9);
    expect(LocalReminders.day1Ping(opted, dayTwo), isNull);
    expect(
      LocalReminders.plan(opted, dayTwo).map((p) => p.id),
      isNot(contains(LocalPing.day1Id)),
    );
  });

  test('day-1 ping needs the opt-in and an install clock', () {
    final now = DateTime.utc(2026, 9, 12, 16);
    final plain = _afterFirstBoss();
    expect(LocalReminders.plan(plain, now), isEmpty);
    final noClock = plain.copyWith(
      metaDepth: plain.metaDepth.copyWith(funnelInstallMs: 0),
    );
    expect(LocalReminders.day1Ping(noClock, now), isNull);
  });

  test('every scheduled ping id has its own analytics kind', () {
    for (final id in [
      LocalPing.goldId,
      LocalPing.morningId,
      LocalPing.petId,
      LocalPing.eveningId,
      LocalPing.capId,
      LocalPing.lapse3Id,
      LocalPing.lapse7Id,
      LocalPing.day1Id,
    ]) {
      expect(LocalPing.kindFor(id), isNot('unknown'), reason: 'id $id');
    }
  });
}
