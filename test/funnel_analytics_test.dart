import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/app_analytics.dart';
import 'package:idle_party/core/boot_funnel.dart';
import 'package:idle_party/core/funnel_analytics.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/models/meta_depth.dart';

void main() {
  final install = DateTime.utc(2026, 9, 12, 14, 0);

  tearDown(() {
    AppAnalytics.debugSink = null;
  });

  test('mandate funnel names are the live event ids', () {
    expect(
      FunnelAnalytics.allNames,
      containsAll([
        'first_open',
        'app_ready',
        'first_enter',
        'first_reward',
        'first_boss',
        'd1_return',
        'time_to_combat',
        'first_upgrade',
      ]),
    );
  });

  test('new install emits first_open then app_ready once', () {
    final state = GameLogic.createInitialState(now: install);
    final first = FunnelAnalytics.onNewInstall(state, install);
    expect(first.events.map((e) => e.name), [
      FunnelAnalytics.firstOpen,
      FunnelAnalytics.appReady,
    ]);
    expect(
      first.state.metaDepth.funnelInstallMs,
      install.millisecondsSinceEpoch,
    );
    expect(FunnelAnalytics.onNewInstall(first.state, install).events, isEmpty);
  });

  test('first_enter logs seconds_to_combat once', () {
    var state = FunnelAnalytics.onNewInstall(
      GameLogic.createInitialState(now: install),
      install,
    ).state;
    final enterAt = install.add(const Duration(seconds: 47));
    final tick = FunnelAnalytics.onFirstEnter(
      state,
      enterAt,
      dungeonId: 'sandy',
      sessionReadyMs: install.millisecondsSinceEpoch,
    );
    expect(tick.events.map((e) => e.name), [
      FunnelAnalytics.firstEnter,
      FunnelAnalytics.timeToCombat,
    ]);
    expect(tick.events.first.params['dungeon_id'], 'sandy');
    expect(tick.events.first.params['seconds_to_combat'], 47);
    expect(tick.events[1].params['seconds'], 47);
    expect(
      FunnelAnalytics.onFirstEnter(
        tick.state,
        enterAt.add(const Duration(seconds: 10)),
        dungeonId: 'sandy',
        sessionReadyMs: install.millisecondsSinceEpoch,
      ).events,
      isEmpty,
    );
  });

  test('first_reward and first_boss fire once', () {
    var state = FunnelAnalytics.onNewInstall(
      GameLogic.createInitialState(now: install),
      install,
    ).state;
    final reward = FunnelAnalytics.onFirstReward(state);
    expect(reward.events.single.name, FunnelAnalytics.firstReward);
    expect(FunnelAnalytics.onFirstReward(reward.state).events, isEmpty);

    final boss = FunnelAnalytics.onFirstBoss(reward.state);
    expect(boss.events.single.name, FunnelAnalytics.firstBoss);
    expect(FunnelAnalytics.onFirstBoss(boss.state).events, isEmpty);
  });

  test('offline_hold fires once when the card paid no gold', () {
    var state = FunnelAnalytics.onNewInstall(
      GameLogic.createInitialState(now: install),
      install,
    ).state;
    final hold = FunnelAnalytics.onOfflineHold(state);
    expect(hold.events.single.name, FunnelAnalytics.offlineHold);
    expect(hold.events.single.params['gold'], 0);
    expect(FunnelAnalytics.onOfflineHold(hold.state).events, isEmpty);
    expect(FunnelAnalytics.has(hold.state, FunnelAnalytics.offlineGold), isFalse);
    final paid = FunnelAnalytics.onOfflineGold(hold.state, gold: 40);
    expect(paid.events.single.name, FunnelAnalytics.offlineGold);
    expect(paid.events.single.params['gold'], 40);
    final again = FunnelAnalytics.onOfflineGold(paid.state, gold: 12);
    expect(again.events.single.params['gold'], 12);
    expect(FunnelAnalytics.has(again.state, FunnelAnalytics.offlineGold), isTrue);
  });

  test('d7 d14 d30 return fire once when days_since_install crosses', () {
    var state = FunnelAnalytics.onNewInstall(
      GameLogic.createInitialState(now: install),
      install,
    ).state;
    final d7Day = FunnelAnalytics.onExistingSession(
      state,
      install.add(const Duration(days: 7)),
    );
    expect(
      d7Day.events.map((e) => e.name),
      containsAll([
        FunnelAnalytics.d1Return,
        FunnelAnalytics.d7Return,
      ]),
    );
    state = d7Day.state;
    final d14 = FunnelAnalytics.onExistingSession(
      state,
      install.add(const Duration(days: 14)),
    );
    expect(d14.events.single.name, FunnelAnalytics.d14Return);
    final d30 = FunnelAnalytics.onExistingSession(
      d14.state,
      install.add(const Duration(days: 30)),
    );
    expect(d30.events.single.name, FunnelAnalytics.d30Return);
    expect(
      FunnelAnalytics.onExistingSession(
        d30.state,
        install.add(const Duration(days: 31)),
      ).events,
      isEmpty,
    );
  });

  test('d1_return fires on the next UTC day, not the same day', () {
    var state = FunnelAnalytics.onNewInstall(
      GameLogic.createInitialState(now: install),
      install,
    ).state;
    final sameDay = FunnelAnalytics.onExistingSession(
      state,
      install.add(const Duration(hours: 8)),
    );
    expect(sameDay.events, isEmpty);

    final nextDay = FunnelAnalytics.onExistingSession(
      state,
      DateTime.utc(2026, 9, 13, 8),
    );
    expect(nextDay.events.single.name, FunnelAnalytics.d1Return);
    expect(nextDay.events.single.params['days_since_install'], 1);
    expect(
      FunnelAnalytics.onExistingSession(
        nextDay.state,
        DateTime.utc(2026, 9, 14),
      ).events,
      isEmpty,
    );
  });

  test('legacy save backfills funnel flags without emitting', () {
    final veteran = GameLogic.createInitialState(
      now: install,
    ).copyWith(lifetimeGoldEarned: 9000, bossVictories: 4);
    final tick = FunnelAnalytics.onExistingSession(veteran, install);
    expect(tick.events, isEmpty);
    expect(tick.state.metaDepth.funnelInstallMs, greaterThan(0));
    expect(
      tick.state.metaDepth.funnelLogged,
      containsAll([
        FunnelAnalytics.firstOpen,
        FunnelAnalytics.appReady,
        FunnelAnalytics.firstEnter,
        FunnelAnalytics.firstReward,
        FunnelAnalytics.firstBoss,
        FunnelAnalytics.d1Return,
      ]),
    );
  });

  test('funnel fields round-trip and survive Rebirth', () {
    var state = FunnelAnalytics.onNewInstall(
      GameLogic.createInitialState(now: install),
      install,
    ).state;
    state = FunnelAnalytics.onFirstEnter(
      state,
      install.add(const Duration(seconds: 30)),
      dungeonId: 'sandy',
      sessionReadyMs: install.millisecondsSinceEpoch,
    ).state;
    final loaded = GameLogic.stateFromJson(state.toJson());
    expect(loaded.metaDepth.funnelInstallMs, state.metaDepth.funnelInstallMs);
    expect(loaded.metaDepth.funnelLogged, state.metaDepth.funnelLogged);

    final raw = GameLogic.createInitialState(now: install).toJson();
    final md = Map<String, dynamic>.from(raw['metaDepth'] as Map);
    md.remove('funnelInstallMs');
    md.remove('funnelLogged');
    raw['metaDepth'] = md;
    final legacy = GameLogic.stateFromJson(raw);
    expect(legacy.metaDepth.funnelInstallMs, 0);
    expect(legacy.metaDepth.funnelLogged, isEmpty);

    final ascended = GameLogic.ascend(loaded, now: install);
    expect(
      ascended.metaDepth.funnelLogged,
      contains(FunnelAnalytics.firstEnter),
    );
    expect(
      ascended.metaDepth.funnelInstallMs,
      loaded.metaDepth.funnelInstallMs,
    );
  });

  test(
    'New Game then enter dungeon records the funnel via AppAnalytics',
    () async {
      final hits = <String>[];
      AppAnalytics.debugSink = (name, _) => hits.add(name);

      final director = GameDirector(
        InMemoryGameStorage(),
        enableSpatialLoop: false,
      );
      await director.boot();
      await director.startNewGame(HeroSpecs.starterUnlocked);
      expect(
        hits,
        containsAll([FunnelAnalytics.firstOpen, FunnelAnalytics.appReady]),
      );
      director.enterDungeon(dungeonId: 'sandy');
      expect(hits, contains(FunnelAnalytics.firstEnter));
      expect(hits, contains(FunnelAnalytics.timeToCombat));
      expect(
        director.state.metaDepth.funnelLogged,
        containsAll([
          FunnelAnalytics.firstOpen,
          FunnelAnalytics.appReady,
          FunnelAnalytics.firstEnter,
          FunnelAnalytics.timeToCombat,
        ]),
      );
      director.dispose();
    },
  );

  test('boot screens log once per install', () async {
    SharedPreferences.setMockInitialValues({});
    final hits = <String>[];
    AppAnalytics.debugSink = (name, _) => hits.add(name);
    await BootFunnel.note(FunnelAnalytics.startMenuShown);
    await BootFunnel.note(FunnelAnalytics.startMenuShown);
    expect(hits, [FunnelAnalytics.startMenuShown]);
  });

  test('fight speed clamps to 1–2 or 1–3 with season pass', () {
    final fast = GameLogic.createInitialState().copyWith(combatPace: 2);
    expect(GameState.fromJson(fast.toJson()).combatPace, 2);
    final old = Map<String, dynamic>.from(fast.toJson())..remove('combatPace');
    expect(GameState.fromJson(old).combatPace, 1);
    expect(
      GameLogic.createInitialState().copyWith(combatPace: 9).combatPace,
      2,
    );
    final triple = GameLogic.createInitialState().copyWith(
      combatPace: 3,
      metaDepth: MetaDepthState(paidSeasonPass: true),
    );
    expect(triple.combatPace, 3);
    expect(GameState.fromJson(triple.toJson()).combatPace, 3);
  });

  test('AppAnalytics no-ops safely under flutter test', () async {
    await AppAnalytics.init();
    await AppAnalytics.syncConsent();
    await AppAnalytics.enterDungeon(dungeonId: 'sandy', keyLevel: 0, floor: 1);
    await AppAnalytics.leaveDungeon(dungeonId: 'sandy', floor: 1);
    await AppAnalytics.partyWipe(dungeonId: 'sandy', floor: 1, streak: 1);
    await AppAnalytics.ascend(fromAl: 0, toAl: 1);
    await AppAnalytics.logEvent(FunnelAnalytics.appReady);
  });
}
