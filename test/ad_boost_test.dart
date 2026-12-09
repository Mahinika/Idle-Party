import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/ad_boost.dart';
import 'package:idle_party/core/ad_offer.dart';
import 'package:idle_party/core/encounter_factory.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/gold_income.dart';
import 'package:idle_party/core/offline_progress.dart';
import 'package:idle_party/models/meta_depth.dart';

void main() {
  const now = 1_700_000_000_000;

  test('one ad grants a ticket; spend Full Boost adds hoursPerAd', () {
    var state = GameLogic.createInitialState(now: DateTime.utc(2026, 8, 21));
    state = GameLogic.grantAdTicket(state);
    expect(state.metaDepth.adTickets, 1);
    state = GameLogic.grantAdTicket(state);
    expect(state.metaDepth.adTickets, 2);
    state = GameLogic.spendAdBuff(state, AdBuffId.bundle, nowMs: now);
    expect(state.metaDepth.adTickets, 0);
    expect(state.metaDepth.adAtkUntilMs, now + AdBoost.rewardMs);
    expect(state.metaDepth.adGoldUntilMs, now + AdBoost.rewardMs);
    expect(
      AdBoost.formatRemaining(state.metaDepth.adAtkUntilMs, nowMs: now),
      '4h',
    );
  });

  test('Sharp Edge stacks duration and caps at 24h', () {
    var state = GameLogic.createInitialState(now: DateTime.utc(2026, 8, 21));
    for (var i = 0; i < 30; i++) {
      state = GameLogic.grantAdTicket(state);
      state = GameLogic.spendAdBuff(state, AdBuffId.atk, nowMs: now);
    }
    expect(
      AdBoost.remainingMs(state.metaDepth.adAtkUntilMs, nowMs: now),
      AdBoost.maxStackMs,
    );
    expect(
      AdBoost.atStackCap(state.metaDepth.adAtkUntilMs, nowMs: now),
      isTrue,
    );
  });

  test('legacy adBoostUntilMs migrates into both timers', () {
    final legacy = MetaDepthState.fromJson({
      'adBoostUntilMs': now + AdBoost.hourMs,
    });
    expect(legacy.adAtkUntilMs, now + AdBoost.hourMs);
    expect(legacy.adGoldUntilMs, now + AdBoost.hourMs);
    expect(legacy.adTickets, 0);
  });

  test('tickets and timers persist on JSON round-trip', () {
    var state = GameLogic.createInitialState(now: DateTime.utc(2026, 8, 21));
    state = GameLogic.grantAdTicket(state, count: 3);
    state = GameLogic.spendAdBuff(state, AdBuffId.atk, nowMs: now);
    final loaded = MetaDepthState.fromJson(state.metaDepth.toJson());
    expect(loaded.adTickets, 2);
    expect(loaded.adAtkUntilMs, state.metaDepth.adAtkUntilMs);
  });

  test('active gold boost doubles hub gold and combat gold', () {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final base = GameLogic.createInitialState(now: DateTime.utc(2026, 8, 21));
    var boosted = GameLogic.grantAdTicket(base);
    boosted = GameLogic.spendAdBuff(boosted, AdBuffId.gold, nowMs: nowMs);
    expect(
      GoldIncome.hubGoldPerMinute(boosted),
      2 * GoldIncome.hubGoldPerMinute(base),
    );
    expect(
      GameLogic.applyGoldGain(boosted, 100),
      2 * GameLogic.applyGoldGain(base, 100),
    );
    expect(
      GoldIncome.multiplierLine(boosted),
      contains('Ad ×${AdBoost.goldMul} gold'),
    );
  });

  test('active ATK boost raises party attack by AdBoost.attackPercent', () {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final base = GameLogic.createInitialState(now: DateTime.utc(2026, 8, 21));
    final hero = base.heroes.first;
    final raw = base.ratingsFor(hero).effectiveAttack;
    var boosted = GameLogic.grantAdTicket(base);
    boosted = GameLogic.spendAdBuff(boosted, AdBuffId.atk, nowMs: nowMs);
    expect(
      boosted.ratingsFor(hero).effectiveAttack,
      raw + (raw * AdBoost.attackPercent) ~/ 100,
    );
  });

  test('Away Bonus multiplies next offline gold once', () {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    var state = GameLogic.createInitialState(now: DateTime.utc(2026, 8, 21));
    state = GameLogic.grantAdTicket(state);
    state = GameLogic.spendAdBuff(state, AdBuffId.offline, nowMs: nowMs);
    expect(AdBoost.awayBonusReady(state.metaDepth, nowMs: nowMs), isTrue);
    final afterIdle = GameLogic.applyHubIdleProgress(state, 3600);
    final withBonus = GameLogic.applyAwayBonusToOfflineGold(
      state,
      afterIdle,
      nowMs: nowMs,
    );
    final plain = afterIdle.gold - state.gold;
    expect(withBonus.gold - state.gold, plain * AdBoost.awayGoldMul);
    expect(withBonus.metaDepth.adOfflineMulPending, isFalse);
  });

  test('Rebirth keeps tickets and remaining POWERUPS time', () {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    var state = GameLogic.createInitialState(
      now: DateTime.utc(2026, 8, 21),
    ).copyWith(bossVictories: 2);
    state = GameLogic.grantAdTicket(state, count: 4);
    state = GameLogic.spendAdBuff(state, AdBuffId.bundle, nowMs: nowMs);
    final tickets = state.metaDepth.adTickets;
    final atk = state.metaDepth.adAtkUntilMs;
    final after = GameLogic.ascend(state, now: DateTime.utc(2026, 8, 21));
    expect(after.ascensionLevel, 1);
    expect(after.metaDepth.adTickets, tickets);
    expect(after.metaDepth.adAtkUntilMs, atk);
  });

  test('ad-free daily tickets are five, once per UTC day', () {
    var state = GameLogic.createInitialState(now: DateTime.utc(2026, 8, 21));
    state = state.copyWith(metaDepth: state.metaDepth.copyWith(adFree: true));
    final day = DateTime.utc(2026, 9, 6, 12);
    state = GameLogic.claimAdFreeDailyTicket(state, now: day);
    expect(state.metaDepth.adTickets, AdBoost.adFreeDailyTickets);
    expect(AdBoost.adFreeDailyTickets, 5);
    final again = GameLogic.claimAdFreeDailyTicket(state, now: day);
    expect(again.metaDepth.adTickets, AdBoost.adFreeDailyTickets);
    final nextDay = GameLogic.claimAdFreeDailyTicket(
      state,
      now: DateTime.utc(2026, 9, 7, 1),
    );
    expect(nextDay.metaDepth.adTickets, AdBoost.adFreeDailyTickets * 2);
  });

  test('Scroll of Gold lasts 4h and the other splits stay 2h', () {
    expect(AdBoost.goldRushHours, 4);
    expect(AdBoost.splitHours, 2);
    expect(AdBoost.maxStackMs, 24 * AdBoost.hourMs);
    final gold = AdBuffCatalog.byId(AdBuffId.gold);
    final atk = AdBuffCatalog.byId(AdBuffId.atk);
    expect(gold.durationMs, AdBoost.goldRushMs);
    expect(gold.effect, contains('4h'));
    expect(atk.durationMs, AdBoost.splitMs);
    expect(atk.effect, contains('2h'));
    var state = GameLogic.createInitialState(now: DateTime.utc(2026, 8, 21));
    state = GameLogic.grantAdTicket(state);
    state = GameLogic.spendAdBuff(state, AdBuffId.gold, nowMs: now);
    expect(
      state.metaDepth.adGoldUntilMs - now,
      AdBoost.goldRushMs,
    );
    expect(
      AdBoost.remainingMs(state.metaDepth.adGoldUntilMs, nowMs: now),
      lessThanOrEqualTo(AdBoost.maxStackMs),
    );
  });

  test('extendUntil helper still caps at 24h', () {
    var until = 0;
    for (var i = 0; i < 30; i++) {
      until = AdBoost.addHour(until, nowMs: now);
    }
    expect(AdBoost.remainingMs(until, nowMs: now), AdBoost.maxStackMs);
    expect(AdBoost.addHour(until, nowMs: now), until);
  });

  test(
    'SCROLLS fab spend-check is quiet only when ad-free with nothing to do',
    () {
      final state = GameLogic.createInitialState(
        now: DateTime.utc(2026, 8, 21),
      );
      expect(AdBoost.showHubFab(state.metaDepth), isTrue);
      final adFreeQuiet = state.metaDepth.copyWith(
        adFree: true,
        adFreeDailyClaimUtc: AdBoost.utcDayKey(DateTime.utc(2026, 8, 21)),
      );
      expect(
        AdBoost.showHubFab(adFreeQuiet, now: DateTime.utc(2026, 8, 21)),
        isFalse,
      );

      // F2P still sees SCROLLS after the free well claim is used up.
      final f2pWellDone = state.metaDepth.copyWith(
        scrollWellUtcDay: AdBoost.utcDayKey(DateTime.utc(2026, 8, 21)),
        scrollWellBonusClaims: 3,
        adTickets: 0,
      );
      expect(
        AdBoost.showHubFab(f2pWellDone, now: DateTime.utc(2026, 8, 21)),
        isTrue,
      );

      final adFreeCanClaim = state.metaDepth.copyWith(
        adFree: true,
        adFreeDailyClaimUtc: '',
      );
      expect(
        AdBoost.showHubFab(adFreeCanClaim, now: DateTime.utc(2026, 8, 21)),
        isTrue,
      );
    },
  );

  test(
    'Study Rush, Fleet Foot, Lucky Bag, and Time Warp persist and apply',
    () {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      var state = GameLogic.createInitialState(now: DateTime.utc(2026, 8, 21));
      state = GameLogic.grantAdTicket(state, count: 4);
      state = GameLogic.spendAdBuff(state, AdBuffId.xp, nowMs: nowMs);
      state = GameLogic.spendAdBuff(state, AdBuffId.move, nowMs: nowMs);
      state = GameLogic.spendAdBuff(state, AdBuffId.loot, nowMs: nowMs);
      state = GameLogic.spendAdBuff(state, AdBuffId.speed, nowMs: nowMs);
      expect(state.metaDepth.adTickets, 0);
      expect(AdBoost.xpActive(state.metaDepth, nowMs: nowMs), isTrue);
      expect(AdBoost.moveActive(state.metaDepth, nowMs: nowMs), isTrue);
      expect(AdBoost.lootActive(state.metaDepth, nowMs: nowMs), isTrue);
      expect(AdBoost.speedActive(state.metaDepth, nowMs: nowMs), isTrue);
      expect(
        AdBoost.rowTimer(AdBuffId.xp, state.metaDepth, nowMs: nowMs),
        isNotNull,
      );
      expect(AdBoost.combatDtMul(state.metaDepth, nowMs: nowMs), 1.25);

      final loaded = MetaDepthState.fromJson(state.metaDepth.toJson());
      expect(loaded.adXpUntilMs, state.metaDepth.adXpUntilMs);
      expect(loaded.adMoveUntilMs, state.metaDepth.adMoveUntilMs);
      expect(loaded.adLootUntilMs, state.metaDepth.adLootUntilMs);
      expect(loaded.adSpeedUntilMs, state.metaDepth.adSpeedUntilMs);

      final missing = MetaDepthState.fromJson({'adTickets': 1});
      expect(missing.adXpUntilMs, 0);
      expect(missing.adSpeedUntilMs, 0);

      final hero = state.heroes.first;
      final baseMove = GameLogic.createInitialState(
        now: DateTime.utc(2026, 8, 21),
      ).effectiveHeroMoveSpeed(hero);
      expect(
        state.effectiveHeroMoveSpeed(hero),
        closeTo(baseMove * (1 + AdBoost.movePercent / 100), 0.0001),
      );
      expect(state.combatLootFindPercent, AdBoost.lootFindPercent);

      final plain = GameLogic.createInitialState(
        now: DateTime.utc(2026, 8, 21),
      );
      final afterPlain = EncounterFactory.awardPartyXp(plain, 100);
      final afterBoost = EncounterFactory.awardPartyXp(state, 100);
      final plainGain = afterPlain.heroes.first.xp - plain.heroes.first.xp;
      final boostGain = afterBoost.heroes.first.xp - state.heroes.first.xp;
      expect(boostGain, greaterThan(plainGain));
    },
  );

  test('hudChips lists all scrolls; only live ones are active', () {
    var md = const MetaDepthState();
    var chips = AdBoost.hudChips(md, nowMs: now);
    expect(chips.length, 7);
    expect(chips.every((c) => !c.active), isTrue);
    md = md.copyWith(
      adAtkUntilMs: now + AdBoost.splitMs,
      adGoldUntilMs: now + AdBoost.splitMs,
      adMoveUntilMs: now + AdBoost.minuteMs * 40,
    );
    chips = AdBoost.hudChips(md, nowMs: now);
    expect(chips.map((c) => c.id).toList(), [
      AdBuffId.atk,
      AdBuffId.gold,
      AdBuffId.xp,
      AdBuffId.move,
      AdBuffId.loot,
      AdBuffId.speed,
      AdBuffId.offline,
    ]);
    expect(chips.where((c) => c.active).map((c) => c.id).toList(), [
      AdBuffId.atk,
      AdBuffId.gold,
      AdBuffId.move,
    ]);
    expect(chips.first.timeLabel, '2:00');
    expect(chips[3].timeLabel, '40m');
  });

  test(
    'welcome back watch triples gold and essence and keeps the old save',
    () {
      final fresh = GameLogic.createInitialState(
        now: DateTime.utc(2026, 8, 21),
      );
      expect(GameLogic.grantWelcomeBackWatchGold(fresh, 40).gold, fresh.gold);

      final state = fresh.copyWith(
        bossVictories: 1,
        gold: 100,
        essence: 5,
        lifetimeGoldEarned: 100,
      );
      final extra = AdOffer.welcomeExtraGold(state, 40);
      expect(extra, greaterThanOrEqualTo(40 * (AdOffer.welcomeMul - 1)));
      expect(
        extra,
        greaterThanOrEqualTo(
          GoldIncome.hubGoldPerMinute(state) * AdOffer.welcomeFloorMinutes,
        ),
      );
      final next = GameLogic.grantWelcomeBackWatchGold(
        state,
        40,
        baseEssence: 2,
      );
      expect(next.gold, 100 + extra);
      expect(next.essence, 5 + AdOffer.welcomeExtraEssence(2));
      expect(next.lifetimeGoldEarned, 100 + extra);
      expect(next.metaDepth.adTickets, 0);
      expect(next.metaDepth.adOfflineMulPending, isFalse);
      expect(next.metaDepth.toJson().containsKey('welcomeBackAd'), isFalse);
      final loaded = GameLogic.stateFromJson(next.toJson());
      expect(loaded.gold, 100 + extra);
      expect(loaded.lifetimeGoldEarned, 100 + extra);

      final free = state.copyWith(
        metaDepth: state.metaDepth.copyWith(adFree: true),
      );
      expect(GameLogic.grantWelcomeBackWatchGold(free, 40).gold, free.gold);
      final forever = state.copyWith(
        metaDepth: state.metaDepth.copyWith(shopPermScrolls: AdBoost.permRest),
      );
      expect(
        GameLogic.grantWelcomeBackWatchGold(forever, 40).gold,
        forever.gold,
      );
      expect(GameLogic.grantWelcomeBackWatchGold(state, 0).gold, state.gold);
    },
  );

  test('welcome back offers a watch only after a boss and unpaid gold', () {
    final now = DateTime.utc(2026, 8, 21, 12);
    final fresh = GameLogic.createInitialState(
      now: now,
    ).copyWith(autoCaveOnLeave: false);
    final early = OfflineProgress.applyOfflineProgress(
      fresh,
      const Duration(hours: 1),
    );
    expect(early.goldGained, greaterThan(0));
    expect(early.awayGoldMultiplied, isFalse);
    expect(early.welcomeBackAdOffer, isFalse);

    final played = fresh.copyWith(bossVictories: 1);
    final open = OfflineProgress.applyOfflineProgress(
      played,
      const Duration(hours: 1),
    );
    expect(open.goldGained, greaterThan(0));
    expect(open.awayGoldMultiplied, isFalse);
    expect(open.welcomeBackAdOffer, isTrue);
    expect(open.welcomeBackAdLabel, AdOffer.welcomeLabel);
    expect(open.welcomeBackAdLabel, 'Watch ad: 3× offline loot');

    final armed = GameLogic.spendAdBuff(
      GameLogic.grantAdTicket(played),
      AdBuffId.offline,
      nowMs: DateTime.now().millisecondsSinceEpoch,
    );
    final tripled = OfflineProgress.applyOfflineProgress(
      armed,
      const Duration(hours: 1),
    );
    expect(tripled.goldGained, greaterThan(open.goldGained));
    expect(tripled.awayGoldMultiplied, isTrue);
    expect(tripled.welcomeBackAdOffer, isFalse);
    expect(tripled.state.metaDepth.adOfflineMulPending, isFalse);

    final adFree = OfflineProgressResult(
      state: played.copyWith(
        metaDepth: played.metaDepth.copyWith(adFree: true),
      ),
      secondsApplied: 3600,
      secondsAway: 3600,
      goldGained: 40,
      essenceGained: 0,
      roomsCleared: 0,
      highestFloorDelta: 0,
      bossDelta: 0,
    );
    expect(adFree.welcomeBackAdOffer, isFalse);
  });
}
