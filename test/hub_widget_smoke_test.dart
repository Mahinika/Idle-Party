import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/ad_boost.dart';
import 'package:idle_party/core/chase_contract.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/hub_chase.dart';
import 'package:idle_party/core/session_telemetry.dart';
import 'package:idle_party/models/meta_depth.dart';
import 'package:idle_party/ui/game_button.dart';
import 'package:idle_party/ui/hub/hub_today_card.dart';
import 'package:idle_party/core/scroll_well.dart';
import 'package:idle_party/core/play_games_scores.dart';
import 'package:idle_party/ui/hub/hub_powerups.dart';
import 'package:idle_party/ui/hub/hub_ranks.dart';
import 'package:idle_party/ui/shell/scroll_buff_stack.dart';

void main() {
  final now = DateTime.utc(2026, 8, 22);

  testWidgets('ready Rebirth stays a button beside other hub jobs', (
    tester,
  ) async {
    expect(
      HubUrgentRow.wantsAscendButton(
        canAscend: true,
        chaseKind: HubChaseKind.keystone,
      ),
      isTrue,
    );
    expect(
      HubUrgentRow.wantsAscendButton(
        canAscend: true,
        chaseKind: HubChaseKind.equipBag,
      ),
      isTrue,
    );
    expect(
      HubUrgentRow.wantsAscendButton(
        canAscend: true,
        chaseKind: HubChaseKind.ascend,
      ),
      isFalse,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HubUrgentRow(
            claimable: 0,
            canAscend: true,
            ascendLabel: 'REBIRTH  +19e',
            onContracts: () {},
            onAscend: () {},
            dailyClaimed: true,
            onDaily: () {},
            weeklyReady: false,
            weeklyProgress: 0,
            weeklyClaimed: true,
            weeklyBestTimedKey: 0,
            vaultClaimEssence: 0,
            onClaimDailyVault: () {},
          ),
        ),
      ),
    );
    expect(find.text('REBIRTH  +19e'), findsOneWidget);
    expect(find.byType(GameButton), findsNothing);
  });

  testWidgets('HubTodayCard shows READY chip for claim chase', (tester) async {
    var state = GameLogic.createInitialState(now: now);
    state = GameLogic.ensureWeeklyContract(state, now: now);
    state = state.copyWith(
      ascensionLevel: 20,
      highestDungeonCleared: 14,
      metaDepth: state.metaDepth.copyWith(
        dailyVaultClears: GameLogic.dailyVaultClearTarget,
        dailyVaultClaimed: false,
      ),
    );
    final chase = ChaseContract.fromState(state).chase;
    expect(chase.urgency, HubChaseUrgency.ready);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HubTodayCard(
            chase: chase,
            actionLabel: 'CLAIM VAULT',
            onAction: () {},
          ),
        ),
      ),
    );

    expect(find.text('READY'), findsOneWidget);
    expect(find.text('CLAIM VAULT'), findsOneWidget);
    expect(find.text('TODAY'), findsNothing);
  });

  testWidgets('HubTodayCard shows detail when chase is not READY', (
    tester,
  ) async {
    var state = GameLogic.createInitialState(now: now);
    state = state.copyWith(
      ascensionLevel: 20,
      highestDungeonCleared: 14,
      heroes: state.heroes
          .map((h) => h.copyWith(level: GameLogic.maxHeroLevel))
          .toList(),
    );
    final chase = HubChase.forState(state, now: now);
    expect(chase.urgency, isNot(HubChaseUrgency.ready));
    expect(chase.detail, isNotEmpty);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HubTodayCard(chase: chase)),
      ),
    );

    expect(find.textContaining(chase.detail.split(' ').first), findsOneWidget);
  });

  test('hubChaseOwnsEndgameRow marks endgame hunt kinds', () {
    expect(hubChaseOwnsEndgameRow(HubChaseKind.gauntletMilestone), isTrue);
    expect(hubChaseOwnsEndgameRow(HubChaseKind.keystone), isTrue);
    expect(hubChaseOwnsEndgameRow(HubChaseKind.greaterRiftMilestone), isTrue);
    expect(hubChaseOwnsEndgameRow(HubChaseKind.riftMilestone), isTrue);
    expect(hubChaseOwnsEndgameRow(HubChaseKind.ashenCrown), isTrue);
    expect(hubChaseOwnsEndgameRow(HubChaseKind.dailyRun), isFalse);
  });

  test('HubMetaPulse stays quiet on KEY / Gauntlet / Ranked GR hunts', () {
    var state = GameLogic.createInitialState(now: now);
    state = state.copyWith(
      ascensionLevel: 20,
      bossVictories: 3,
      highestDungeonCleared: 14,
      heroRoster: [
        for (final h in state.heroRoster)
          h.copyWith(level: GameLogic.maxHeroLevel, xp: 0),
      ],
    );
    expect(GameLogic.showDailyChase(state), isTrue);
    expect(GameLogic.showKeystoneJargon(state), isTrue);
    for (final kind in <HubChaseKind>[
      HubChaseKind.keystone,
      HubChaseKind.gauntletMilestone,
      HubChaseKind.greaterRiftMilestone,
      HubChaseKind.riftMilestone,
      HubChaseKind.ashenCrown,
      HubChaseKind.doneForToday,
    ]) {
      expect(
        HubMetaPulse.crumbsFor(
          state: state,
          chaseKind: kind,
          chaseUrgency: HubChaseUrgency.almost,
          now: now,
        ),
        ['Vault 0/${GameLogic.dailyVaultClearTarget}'],
        reason: '$kind keeps an unfilled vault visible',
      );
    }
  });

  test('HubMetaPulse still names Vault on a non-endgame grind', () {
    final state = GameLogic.createInitialState(
      now: now,
    ).copyWith(ascensionLevel: 20, bossVictories: 3);
    final bits = HubMetaPulse.crumbsFor(
      state: state,
      chaseKind: HubChaseKind.clearFloors,
      now: now,
    );
    expect(bits.join(' '), contains('Vault'));
    expect(bits.join(' '), isNot(contains('not Daily Run')));
    expect(bits.join(' '), isNot(contains('Week')));
  });

  testWidgets('HubMetaPulse shows unfilled vault on Ranked GR hunt', (
    tester,
  ) async {
    var state = GameLogic.createInitialState(now: now);
    state = state.copyWith(
      ascensionLevel: 20,
      bossVictories: 3,
      highestDungeonCleared: 14,
      heroRoster: [
        for (final h in state.heroRoster)
          h.copyWith(level: GameLogic.maxHeroLevel, xp: 0),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HubMetaPulse(
            state: state,
            chaseKind: HubChaseKind.greaterRiftMilestone,
            chaseUrgency: HubChaseUrgency.almost,
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(HubMetaPulse)).height, greaterThan(0));
    expect(find.textContaining('Vault'), findsOneWidget);
    expect(find.textContaining('KEY'), findsNothing);
  });

  testWidgets('HubMetaPulse hides crumbs when chase is READY', (tester) async {
    var state = GameLogic.createInitialState(now: now);
    state = GameLogic.ensureWeeklyContract(state, now: now);
    state = state.copyWith(
      ascensionLevel: 20,
      highestDungeonCleared: 14,
      metaDepth: state.metaDepth.copyWith(
        dailyVaultClears: GameLogic.dailyVaultClearTarget,
        dailyVaultClaimed: false,
      ),
    );
    final chase = ChaseContract.fromState(state).chase;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HubMetaPulse(
            state: state,
            chaseKind: chase.kind,
            chaseUrgency: chase.urgency,
          ),
        ),
      ),
    );

    expect(find.textContaining('Vault'), findsNothing);
    expect(find.textContaining('KEY'), findsNothing);
  });

  test('session telemetry stays local until opt-in', () {
    var state = GameLogic.createInitialState(now: now);
    state = SessionTelemetry.append(state, 'wipe', 'test');
    expect(state.sessionTelemetryLog, isEmpty);

    state = SessionTelemetry.setOptIn(state, true);
    state = SessionTelemetry.append(state, 'hub_chase', 'keystone|ready');
    expect(state.sessionTelemetryLog.length, 2);
    expect(SessionTelemetry.exportText(state), contains('hub_chase'));
  });

  test('offline Up next uses same chase title as hub', () {
    var state = GameLogic.createInitialState(now: now);
    state = GameLogic.ensureWeeklyContract(state, now: now);
    state = state.copyWith(
      ascensionLevel: 20,
      highestDungeonCleared: 14,
      metaDepth: state.metaDepth.copyWith(
        dailyVaultClears: GameLogic.dailyVaultClearTarget,
        dailyVaultClaimed: false,
      ),
    );
    final hub = HubChase.forState(state, now: now);
    final contract = ChaseContract.fromState(state, now: now);
    expect(contract.title, hub.title);
    expect(contract.upNextLine.toLowerCase(), contains('up next'));
  });

  testWidgets('Hub SCROLLS row is labeled SCROLLS', (
    tester,
  ) async {
    final state = GameLogic.createInitialState(now: now);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HubPowerupsFab(state: state, onOpen: () {}),
        ),
      ),
    );

    expect(find.bySemanticsLabel('SCROLLS. READY'), findsOneWidget);
    expect(find.text('OPEN'), findsOneWidget);
    expect(find.text('Free ticket in SCROLLS'), findsOneWidget);
  });

  testWidgets('Hub RANKS button opens the season list', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Board month is the save's season key. An empty key follows the wall
    // clock, and a month with no Console ids hides this preview list.
    final seeded = GameLogic.createInitialState(now: now);
    final director = GameDirector.preview(
      initialState: seeded.copyWith(
        metaDepth: seeded.metaDepth.copyWith(
          leaderboardSeasonKey: GameLogic.isoMonthKey(now),
        ),
      ),
    );
    addTearDown(director.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return HubRanksFab(
                onOpen: () => openHubRanksSheet(context, director),
              );
            },
          ),
        ),
      ),
    );

    expect(find.bySemanticsLabel('RANKS. Season boards'), findsOneWidget);
    expect(find.text('RANKS'), findsWidgets);

    await tester.tap(find.bySemanticsLabel('RANKS. Season boards'));
    await tester.pumpAndSettle();

    expect(
      find.text('KEY, Gauntlet, Ranked GR, or party power.'),
      findsOneWidget,
    );
    expect(
      tester.getSize(find.byKey(const Key('hub-ranks-sheet'))),
      const Size(360, 780),
    );
    expect(find.text(PlayBoardPreview.notice), findsOneWidget);
    expect(find.text('KEY +20 · 01:30'), findsOneWidget);

    await tester.tap(find.text('GAUNTLET'));
    await tester.pumpAndSettle();
    expect(find.text('F120'), findsOneWidget);
    expect(find.text('#18'), findsOneWidget);

    await tester.tap(find.text('GR'));
    await tester.pumpAndSettle();
    expect(find.textContaining('GR20'), findsOneWidget);

    await tester.tap(find.text('PARTY'));
    await tester.pumpAndSettle();
    expect(find.text('4800'), findsOneWidget);
    expect(
      find.textContaining('Levels, worn gear, Rebirth, blessings'),
      findsOneWidget,
    );

    await tester.tap(find.text('BACK'));
    await tester.pumpAndSettle();
    expect(find.text(PlayBoardPreview.notice), findsNothing);
  });

  testWidgets('HubPowerupsFab shows ticket count when banked', (tester) async {
    final utcNow = DateTime.now().toUtc();
    var state = GameLogic.createInitialState(now: utcNow);
    state = state.copyWith(
      metaDepth: state.metaDepth.copyWith(
        adTickets: 3,
        scrollWellUtcDay: AdBoost.utcDayKey(utcNow),
        scrollWellBonusClaims: ScrollWell.bonusSteps,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HubPowerupsFab(state: state, onOpen: () {}),
        ),
      ),
    );

    expect(find.bySemanticsLabel('SCROLLS. 3 TICKETS'), findsOneWidget);
    expect(find.text('Spend a ticket on a scroll'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('POWERUPS sheet lists compact boosts and a ticket bank', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final director = GameDirector.preview(
      initialState: GameLogic.createInitialState(now: now),
    );
    addTearDown(director.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return TextButton(
                onPressed: () => openPowerupsSheet(context, director),
                child: const Text('OPEN'),
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('OPEN'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('SCROLLS'), findsWidgets);
    expect(find.text('Ad Tickets'), findsOneWidget);
    expect(
      find.textContaining('Timed ticket scrolls live here.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Forever scrolls are bought in SHOP'),
      findsNothing,
    );
    expect(find.textContaining('Same scrolls'), findsNothing);
    expect(find.text('USE'), findsOneWidget);
    expect(find.text('Scroll of Damage'), findsOneWidget);
    expect(find.text('Scroll of Gold'), findsOneWidget);
    expect(find.textContaining('+40% ATK'), findsWidgets);
  });

  testWidgets('ScrollBuffStack shows remaining time for ATK then gold', (
    tester,
  ) async {
    const nowMs = 1_700_000_000_000;
    const md = MetaDepthState(
      adAtkUntilMs: nowMs + AdBoost.splitMs,
      adGoldUntilMs: nowMs + AdBoost.splitMs,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ScrollBuffStack(meta: md, nowMs: nowMs),
        ),
      ),
    );

    expect(find.text('2:00'), findsNWidgets(2));
  });

  testWidgets('ScrollBuffStack hides when no buffs are on', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ScrollBuffStack(meta: MetaDepthState(), nowMs: 1)),
      ),
    );

    expect(find.byType(ScrollBuffStack), findsOneWidget);
    expect(tester.getSize(find.byType(ScrollBuffStack)).height, 0);
    expect(find.text('2:00'), findsNothing);
  });
}
