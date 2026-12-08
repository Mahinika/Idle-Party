import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/ad_boost.dart';
import 'package:idle_party/core/app_analytics.dart';
import 'package:idle_party/core/build_stamp.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/gear/gear_stash.dart';
import 'package:idle_party/core/gold_income.dart';
import 'package:idle_party/core/offline_progress.dart';
import 'package:idle_party/core/play_games_scores.dart';
import 'package:idle_party/core/remote_tune.dart';
import 'package:idle_party/core/shop_billing.dart';
import 'package:idle_party/core/shop_catalog.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/models/meta_depth.dart';
import 'package:idle_party/ui/shell/shop_dock.dart';

void main() {
  final now = DateTime.utc(2026, 9, 5, 12);

  test('ad-free copy names the approved rewards and does not change the sku', () {
    final item = ShopCatalog.byId['ad_free']!;
    expect(item.id, 'ad_free');
    expect(item.name, 'Ad-free');
    expect(item.oneTime, isTrue);
    expect(item.kind, ShopOfferKind.adFree);
    expect(item.description, contains('same reward'));
    expect(item.description, contains('Ad Ticket'));
    expect(item.description.toLowerCase(), isNot(contains('price')));
    expect(ShopCatalog.byId.containsKey('vip_pass'), isTrue);
    expect(ShopCatalog.mayBuy('vip_pass', playLists: true), isFalse);
  });

  test('ad_free persists without the old ticket grant', () {
    var state = GameLogic.createInitialState(now: now);
    final item = ShopCatalog.offered.firstWhere((e) => e.id == 'ad_free');
    state = ShopBilling.applyPurchase(state, item, now: now);
    expect(state.metaDepth.adFree, isTrue);
    expect(state.metaDepth.roi2.vipPass, isFalse);
    expect(state.metaDepth.roi2.vipPerkSplit, isTrue);
    expect(ShopBilling.isOwned(state, item), isTrue);
    expect(state.metaDepth.adTickets, 0);
  });

  test('retired hour packs are absent and unknown to the catalog', () {
    expect(ShopCatalog.byId.containsKey('starter_boost_6h'), isFalse);
    expect(ShopCatalog.byId.containsKey('boost_12h'), isFalse);
    expect(ShopCatalog.byId.containsKey('day_boost_24h'), isFalse);
    expect(ShopCatalog.retiredProductIds, contains('starter_boost_6h'));
    expect(ShopCatalog.timePacks, isEmpty);
  });

  test('supporter_qol adds bag slots once (restore-safe)', () {
    var state = GameLogic.createInitialState(now: now);
    final before = GearStash.maxGearStashFor(state);
    final item = ShopCatalog.offered.firstWhere((e) => e.id == 'supporter_qol');
    state = ShopBilling.applyPurchase(state, item, now: now);
    expect(state.metaDepth.shopBagBonusSlots, item.bagSlots);
    expect(GearStash.maxGearStashFor(state), before + item.bagSlots);
    final after = ShopBilling.applyPurchase(state, item, now: now);
    expect(after.metaDepth.shopBagBonusSlots, item.bagSlots);
  });

  test('ad_free restore does not re-grant tickets', () {
    var state = GameLogic.createInitialState(now: now);
    final item = ShopCatalog.offered.firstWhere((e) => e.id == 'ad_free');
    state = ShopBilling.applyPurchase(state, item, now: now);
    expect(state.metaDepth.adTickets, 0);
    state = state.copyWith(metaDepth: state.metaDepth.copyWith(adTickets: 5));
    state = ShopBilling.applyPurchase(state, item, now: now);
    expect(state.metaDepth.adTickets, 5);
    expect(state.metaDepth.adFree, isTrue);
  });

  test('boost hours respect 24h cap on both timers', () {
    var state = GameLogic.createInitialState(now: now);
    final md = GameLogic.grantFullBoostHours(
      state.metaDepth,
      24,
      nowMs: now.millisecondsSinceEpoch,
    );
    state = state.copyWith(metaDepth: md);
    expect(
      AdBoost.remainingMs(
        state.metaDepth.adAtkUntilMs,
        nowMs: now.millisecondsSinceEpoch,
      ),
      lessThanOrEqualTo(AdBoost.maxStackMs),
    );
    expect(
      AdBoost.remainingMs(
        state.metaDepth.adGoldUntilMs,
        nowMs: now.millisecondsSinceEpoch,
      ),
      lessThanOrEqualTo(AdBoost.maxStackMs),
    );
    final again = GameLogic.grantFullBoostHours(
      md,
      12,
      nowMs: now.millisecondsSinceEpoch,
    );
    expect(again.adAtkUntilMs, lessThanOrEqualTo(md.adAtkUntilMs));
  });

  test('old saves default shop billing fields', () {
    final state = GameLogic.createInitialState(now: now);
    expect(state.metaDepth.adFree, isFalse);
    expect(state.metaDepth.shopStarterClaimed, isFalse);
    expect(state.metaDepth.shopBagBonusSlots, 0);
    expect(state.metaDepth.adTickets, 0);
    final round = GameLogic.stateFromJson(state.toJson());
    expect(round.metaDepth.adFree, isFalse);
    expect(round.metaDepth.adTickets, 0);
  });

  test('forever scroll SKU grants perm bit and marks owned', () {
    var state = GameLogic.createInitialState(now: now);
    final atk = ShopCatalog.byId['perm_scroll_atk']!;
    state = ShopBilling.applyPurchase(state, atk, now: now);
    expect(state.metaDepth.shopPermScrolls & AdBoost.permAtk, AdBoost.permAtk);
    expect(ShopBilling.isOwned(state, atk), isTrue);
    expect(AdBoost.atkActive(state.metaDepth), isTrue);
    final again = ShopBilling.applyPurchase(state, atk, now: now);
    expect(again.metaDepth.shopPermScrolls, state.metaDepth.shopPermScrolls);
  });

  test(
    'forever bundle owns all scrolls and stays off the shelf until Play lists it',
    () {
      expect(ShopCatalog.foreverSingles.length, 7);
      expect(ShopCatalog.foreverBundle.single.id, 'perm_scrolls_all');
      expect(ShopCatalog.timePacks, isEmpty);
      expect(ShopCatalog.shelf().map((e) => e.id), [
        'ad_free',
        'long_away',
        'supporter_qol',
      ]);
      expect(
        ShopCatalog.shelf().every(
          (e) =>
              e.kind != ShopOfferKind.boostHours &&
              e.kind != ShopOfferKind.permScroll,
        ),
        isTrue,
      );
      expect(ShopCatalog.extraPacks.map((e) => e.id), [
        'ad_free',
        'long_away',
        'cinder_pouch',
        'season_pass_premium',
        'supporter_qol',
      ]);
      expect(
        ShopCatalog.shelf(
          playListed: {
            'perm_scroll_atk',
            'cinder_pouch',
            'season_pass_premium',
            'ad_free',
          },
        ).map((e) => e.id),
        [
          'perm_scroll_atk',
          'ad_free',
          'long_away',
          'cinder_pouch',
          'season_pass_premium',
          'supporter_qol',
        ],
      );
      expect(ShopCatalog.mayBuy('boost_12h', playLists: true), isFalse);
      expect(ShopCatalog.mayBuy('perm_scrolls_all', playLists: false), isFalse);
      expect(ShopCatalog.mayBuy('perm_scroll_atk', playLists: false), isFalse);
      expect(ShopCatalog.mayBuy('perm_scroll_atk', playLists: true), isTrue);
      expect(ShopCatalog.mayBuy('cinder_pouch', playLists: false), isTrue);
      expect(
        ShopCatalog.mayBuy('season_pass_premium', playLists: false),
        isTrue,
      );
      expect(ShopCatalog.mayBuy('ad_free', playLists: false), isTrue);
      expect(ShopBilling.grantOnRestore(ShopCatalog.byId['ad_free']!), isTrue);
      expect(
        ShopBilling.grantOnRestore(ShopCatalog.byId['long_away']!),
        isTrue,
      );
      expect(
        ShopBilling.grantOnRestore(ShopCatalog.byId['supporter_qol']!),
        isTrue,
      );
      expect(
        ShopBilling.grantOnRestore(ShopCatalog.byId['perm_scrolls_all']!),
        isTrue,
      );
      expect(
        ShopBilling.grantOnRestore(ShopCatalog.byId['cinder_pouch']!),
        isFalse,
      );
      expect(
        ShopBilling.grantOnRestore(ShopCatalog.byId['season_pass_premium']!),
        isTrue,
      );
      final bundle = ShopCatalog.byId['perm_scrolls_all']!;
      var state = GameLogic.createInitialState(now: now);
      state = ShopBilling.applyPurchase(state, bundle, now: now);
      expect(state.metaDepth.shopPermScrolls, AdBoost.permAll);
      for (final item in ShopCatalog.offered.where(
        (e) => e.kind == ShopOfferKind.permScroll,
      )) {
        expect(ShopBilling.isOwned(state, item), isTrue, reason: item.id);
      }
    },
  );

  test('season pass premium is once and owned', () {
    var state = GameLogic.createInitialState(now: now);
    final item = ShopCatalog.byId['season_pass_premium']!;
    state = ShopBilling.applyPurchase(state, item, now: now);
    expect(state.metaDepth.paidSeasonPass, isTrue);
    expect(ShopBilling.isOwned(state, item), isTrue);
    final again = ShopBilling.applyPurchase(state, item, now: now);
    expect(identical(again, state), isTrue);
  });

  test('cinder pouch grants once per purchase id', () {
    var state = GameLogic.createInitialState(now: now);
    final item = ShopCatalog.byId['cinder_pouch']!;
    expect(
      ShopBilling.shouldGrantPurchase(
        item: item,
        restored: true,
        purchaseId: 'GPA.1',
        alreadyGranted: false,
      ),
      isTrue,
    );
    state = ShopBilling.applyTrackedPurchase(
      state,
      item,
      purchaseId: 'GPA.1',
      now: now,
    );
    expect(state.metaDepth.cinders, 16);
    expect(state.metaDepth.cinderPouchDoubled, isTrue);
    expect(state.metaDepth.grantedShopPurchaseIds, ['GPA.1']);
    expect(
      ShopBilling.shouldGrantPurchase(
        item: item,
        restored: true,
        purchaseId: 'GPA.1',
        alreadyGranted: ShopBilling.alreadyGranted(state, 'GPA.1'),
      ),
      isFalse,
    );
    final again = ShopBilling.applyTrackedPurchase(
      state,
      item,
      purchaseId: 'GPA.1',
      now: now,
    );
    expect(identical(again, state), isTrue);
    state = ShopBilling.applyTrackedPurchase(
      state,
      item,
      purchaseId: 'GPA.2',
      now: now,
    );
    expect(state.metaDepth.cinders, 24);
    expect(state.metaDepth.grantedShopPurchaseIds, ['GPA.1', 'GPA.2']);
    final round = GameLogic.stateFromJson(state.toJson());
    expect(round.metaDepth.cinders, 24);
    expect(round.metaDepth.grantedShopPurchaseIds, ['GPA.1', 'GPA.2']);
    expect(MetaDepthState.fromJson(const {}).grantedShopPurchaseIds, isEmpty);
    expect(
      ShopBilling.shouldGrantPurchase(
        item: item,
        restored: true,
        purchaseId: '',
        alreadyGranted: false,
      ),
      isFalse,
    );
    final ascended = GameLogic.ascend(
      state.copyWith(bossVictories: 2),
      now: now,
    );
    expect(ascended.metaDepth.cinders, 24);
    expect(ascended.metaDepth.grantedShopPurchaseIds, ['GPA.1', 'GPA.2']);
  });

  test('a paid Cinder pack near the cap is credited in full (review #2)', () {
    final item = ShopCatalog.byId['cinder_pouch']!;
    var state = GameLogic.createInitialState(now: now);
    state = state.copyWith(
      metaDepth: state.metaDepth.copyWith(
        cinders: 9995,
        cinderPouchDoubled: true,
        adTickets: 10,
      ),
    );
    state = ShopBilling.applyTrackedPurchase(
      state,
      item,
      purchaseId: 'GPA.cap',
      now: now,
    );
    final paid = 9995 + item.cinderGrant;
    expect(state.metaDepth.cinders, paid);
    expect(state.metaDepth.cinders, greaterThan(9999));

    // An earned Cinder must never pull a paid wallet back down to the cap.
    final traded = GameLogic.buyCinderWithTickets(state);
    expect(traded.metaDepth.cinders, paid);

    final round = GameLogic.stateFromJson(state.toJson());
    expect(round.metaDepth.cinders, paid);
  });

  test('earned Cinders still stop at the cap', () {
    var state = GameLogic.createInitialState(now: now);
    state = state.copyWith(
      metaDepth: state.metaDepth.copyWith(cinders: 9999, adTickets: 10),
    );
    expect(GameLogic.buyCinderWithTickets(state).metaDepth.cinders, 9999);
  });

  test('old saves default shopPermScrolls to 0', () {
    expect(const MetaDepthState().shopPermScrolls, 0);
    expect(MetaDepthState.fromJson(const {}).shopPermScrolls, 0);
    expect(const MetaDepthState().shopLongAway, isFalse);
    expect(MetaDepthState.fromJson(const {}).shopLongAway, isFalse);
  });

  test('long away is once, owned, and kept on ascend', () {
    var state = GameLogic.createInitialState(now: now);
    final item = ShopCatalog.byId['long_away']!;
    expect(item.oneTime, isTrue);
    expect(item.isConsumable, isFalse);
    state = ShopBilling.applyPurchase(state, item, now: now);
    expect(state.metaDepth.shopLongAway, isTrue);
    expect(ShopBilling.isOwned(state, item), isTrue);
    expect(GoldIncome.hubChestCapSecFor(state), 24 * 3600);
    expect(OfflineProgress.dungeonAwayCapSec(state), 16 * 3600);
    expect(OfflineProgress.offlineRoomCapFor(state), 240);
    expect(OfflineProgress.offlineStepCapFor(state), 24000);
    final again = ShopBilling.applyPurchase(state, item, now: now);
    expect(again.metaDepth.shopLongAway, isTrue);
    final round = GameLogic.stateFromJson(state.toJson());
    expect(round.metaDepth.shopLongAway, isTrue);
    final ascended = GameLogic.ascend(
      state.copyWith(bossVictories: 2),
      now: now,
    );
    expect(ascended.metaDepth.shopLongAway, isTrue);
    expect(GameLogic.offlineFloorBudget(16 * 3600, roomCap: 240), 240);
    expect(GameLogic.offlineFloorBudget(8 * 3600), lessThanOrEqualTo(120));
  });

  testWidgets('SHOP shelf lists chargeable packs and BUY does not grant', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final director = GameDirector.preview();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ShopDock(director: director)),
        ),
      );
      await tester.pump();

      expect(find.textContaining('Supporter'), findsWidgets);
      expect(find.textContaining('Play connect'), findsOneWidget);

      final scroll = find.byType(Scrollable).first;
      for (final label in [
        'Ad-free',
        'Long Away',
        'Supporter pack',
      ]) {
        await tester.scrollUntilVisible(
          find.text(label),
          120,
          scrollable: scroll,
        );
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('Cinder pouch'), findsNothing);
      expect(find.text('Season pass premium'), findsNothing);
      expect(find.text('UNAVAILABLE'), findsWidgets);
      expect(find.text(ShopDock.needsPlay), findsNothing);
      expect(find.text(ShopDock.noPrice), findsNothing);
      expect(find.text('BUY'), findsNothing);
      expect(find.textContaining('\$'), findsNothing);
      expect(find.text('NOT ON PLAY'), findsNothing);
      expect(find.textContaining('Forever'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('RESTORE'),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('RESTORE'), findsOneWidget);
      expect(find.text('REDEEM CODE'), findsOneWidget);

      expect(director.state.metaDepth.adFree, isFalse);
      expect(director.state.metaDepth.shopLongAway, isFalse);
      expect(director.state.metaDepth.shopBagBonusSlots, 0);

      await director.buyShopItem('perm_scroll_atk');
      await director.buyShopItem('cinder_pouch');
      await director.buyShopItem('boost_12h');
      await tester.pump();
      expect(director.state.metaDepth.shopPermScrolls, 0);
      expect(director.state.metaDepth.cinders, 0);
      expect(director.state.metaDepth.adAtkUntilMs, 0);
    } finally {
      director.dispose();
    }
  });

  test('build stamp hides until a SHA is compiled in', () {
    expect(BuildStamp.versionLabel('1.13.5'), '1.13.5');
    expect(
      BuildStamp.versionLabel('1.13.5', sha: '56b634e1abcd'),
      '1.13.5 · 56b634e',
    );
    expect(BuildStamp.shortShaOf(''), isEmpty);
  });

  test('past query counts as existing even when Play status is purchased', () {
    expect(
      ShopBilling.countsAsExistingPurchase(
        fromPastQuery: true,
        statusRestored: false,
      ),
      isTrue,
    );
    expect(
      ShopBilling.countsAsExistingPurchase(
        fromPastQuery: false,
        statusRestored: true,
      ),
      isTrue,
    );
    expect(
      ShopBilling.countsAsExistingPurchase(
        fromPastQuery: false,
        statusRestored: false,
      ),
      isFalse,
    );
  });

  test('a failed save does not keep the grant', () async {
    final storage = _DenySaveStorage();
    final director = GameDirector(storage, enableSpatialLoop: false);
    await director.boot();
    await director.startNewGame(HeroSpecs.starterUnlocked);
    expect(director.hasExistingSave, isTrue);
    final goldBefore = director.state.gold;
    storage.duringSave = () => director.debugSetGold(director.state.gold + 40);

    final events = <String>[];
    final previous = AppAnalytics.debugSink;
    AppAnalytics.debugSink = (name, _) {
      if (name == 'store_purchase') events.add(name);
    };
    try {
      director.clearToast();
      final first = await director.debugGrantShopPurchase(
        'ad_free',
        purchaseId: 'GPA.fail',
      );
      expect(first, isFalse);
      expect(director.state.metaDepth.adFree, isFalse);
      expect(director.state.metaDepth.grantedShopPurchaseIds, isEmpty);
      expect(director.state.gold, greaterThan(goldBefore));
      expect(director.toast, isNot(contains('Purchased')));
      expect(events, isEmpty);
      final disk = await storage.load();
      expect(disk, isNotNull);
      expect(disk!.metaDepth.adFree, isFalse);

      final again = await director.debugGrantShopPurchase(
        'ad_free',
        purchaseId: 'GPA.fail',
      );
      expect(again, isFalse);
      expect(director.state.metaDepth.adFree, isFalse);
    } finally {
      AppAnalytics.debugSink = previous;
      director.dispose();
    }
  });

  test('a thrown save does not keep the grant', () async {
    final storage = InMemoryGameStorage();
    final director = GameDirector(storage, enableSpatialLoop: false);
    await director.boot();
    await director.startNewGame(HeroSpecs.starterUnlocked);
    expect(director.hasExistingSave, isTrue);
    await director.debugTryPersist();
    storage.throwNextActiveWrite = true;

    final ok = await director.debugGrantShopPurchase(
      'cinder_pouch',
      purchaseId: 'GPA.throw',
    );
    expect(ok, isFalse);
    expect(director.state.metaDepth.cinders, 0);
    expect(director.state.metaDepth.grantedShopPurchaseIds, isEmpty);
    director.dispose();
  });

  test('an existing purchase does not toast or log a buy', () async {
    final storage = InMemoryGameStorage();
    final director = GameDirector(storage, enableSpatialLoop: false);
    await director.boot();
    await director.startNewGame(HeroSpecs.starterUnlocked);

    final events = <String>[];
    final previous = AppAnalytics.debugSink;
    AppAnalytics.debugSink = (name, _) {
      if (name == 'store_purchase') events.add(name);
    };
    try {
      director.clearToast();
      final restored = await director.debugGrantShopPurchase(
        'ad_free',
        purchaseId: 'GPA.past',
        restored: true,
      );
      expect(restored, isTrue);
      expect(director.state.metaDepth.adFree, isTrue);
      expect(director.toast, isNull);
      expect(events, isEmpty);
      expect((await storage.load())!.metaDepth.adFree, isTrue);

      director.clearToast();
      final live = await director.debugGrantShopPurchase(
        'long_away',
        purchaseId: 'GPA.live',
      );
      expect(live, isTrue);
      expect(director.state.metaDepth.shopLongAway, isTrue);
      expect(director.toast, 'Purchased Long Away');
      expect(events, ['store_purchase']);

      director.clearToast();
      final pouch = await director.debugGrantShopPurchase(
        'cinder_pouch',
        purchaseId: 'GPA.pouch',
        restored: true,
        recovered: true,
      );
      expect(pouch, isTrue);
      expect(director.state.metaDepth.cinders, 16);
      expect(director.toast, 'Purchase restored');
      expect(events, ['store_purchase']);
    } finally {
      AppAnalytics.debugSink = previous;
      director.dispose();
    }
  });

  test(
    'an unconsumed pouch replayed in another slot does not pay again',
    () async {
      final storage = InMemoryGameStorage();
      final first = GameDirector(storage, enableSpatialLoop: false);
      await first.boot();
      await first.startNewGame(HeroSpecs.starterUnlocked);
      expect(
        await first.debugGrantShopPurchase(
          'cinder_pouch',
          purchaseId: 'GPA.dup',
        ),
        isTrue,
      );
      expect(first.state.metaDepth.cinders, greaterThan(0));
      first.dispose();

      // The consume failed, so Play replays the pouch on the next boot
      // while a different slot is open.
      await storage.setActiveSlot(1);
      final other = GameDirector(storage, enableSpatialLoop: false);
      await other.boot();
      await other.startNewGame(HeroSpecs.starterUnlocked);
      final replayed = await other.debugGrantShopPurchase(
        'cinder_pouch',
        purchaseId: 'GPA.dup',
        restored: true,
        recovered: true,
      );
      expect(replayed, isTrue, reason: 'the consume must still go ahead');
      expect(other.state.metaDepth.cinders, 0);
      expect(other.state.metaDepth.grantedShopPurchaseIds, isEmpty);

      // A new pouch id still pays, and an entitlement still restores.
      expect(
        await other.debugGrantShopPurchase(
          'cinder_pouch',
          purchaseId: 'GPA.new',
        ),
        isTrue,
      );
      expect(other.state.metaDepth.cinders, greaterThan(0));
      other.dispose();

      await storage.setActiveSlot(2);
      final third = GameDirector(storage, enableSpatialLoop: false);
      await third.boot();
      await third.startNewGame(HeroSpecs.starterUnlocked);
      expect(
        await third.debugGrantShopPurchase(
          'ad_free',
          purchaseId: 'GPA.adfree',
          restored: true,
        ),
        isTrue,
      );
      expect(third.state.metaDepth.adFree, isTrue);
      // Ad-free was granted in slot 2; it must still restore in slot 3.
      third.dispose();
      await storage.setActiveSlot(3);
      final fourth = GameDirector(storage, enableSpatialLoop: false);
      await fourth.boot();
      await fourth.startNewGame(HeroSpecs.starterUnlocked);
      expect(
        await fourth.debugGrantShopPurchase(
          'ad_free',
          purchaseId: 'GPA.adfree',
          restored: true,
        ),
        isTrue,
      );
      expect(fourth.state.metaDepth.adFree, isTrue);
      fourth.dispose();
    },
  );

  test('device purchase list ignores missing or unreadable data', () {
    expect(ShopBilling.decodeDeviceGrants(null), isEmpty);
    expect(ShopBilling.decodeDeviceGrants('not json'), isEmpty);
    expect(ShopBilling.decodeDeviceGrants('{}'), isEmpty);
    final ids = {'GPA.b', 'GPA.a'};
    expect(
      ShopBilling.decodeDeviceGrants(ShopBilling.encodeDeviceGrants(ids)),
      ids,
    );
  });

  group('VIP pass grant and ownership', () {
    tearDown(RemoteTune.reset);

    GameState withVip(
      GameState state, {
      required bool vipPass,
      required bool vipPerkSplit,
      bool adFree = false,
      int cinders = 0,
    }) {
      final md = state.metaDepth;
      return state.copyWith(
        metaDepth: md.copyWith(
          adFree: adFree,
          cinders: cinders,
          roi2: md.roi2.copyWith(vipPass: vipPass, vipPerkSplit: vipPerkSplit),
        ),
      );
    }

    test('a paid VIP pass is granted before Remote Config lists it', () {
      RemoteTune.reset();
      expect(RemoteTune.vipPassListed, isFalse);
      final item = ShopCatalog.byId['vip_pass']!;
      // The listing flag still keeps it off the shelf and the BUY path.
      expect(
        ShopCatalog.shelf(playListed: {'vip_pass'}),
        isNot(contains(item)),
      );
      expect(ShopCatalog.mayBuy('vip_pass', playLists: true), isFalse);

      var state = GameLogic.createInitialState(now: now);
      state = ShopBilling.applyTrackedPurchase(
        state,
        item,
        purchaseId: 'GPA.vip',
        now: now,
      );
      expect(state.metaDepth.roi2.vipPass, isTrue);
      expect(state.metaDepth.roi2.vipPerkSplit, isTrue);
      expect(state.metaDepth.hasVipPerks, isTrue);
      expect(ShopBilling.isOwned(state, item), isTrue);
      expect(state.metaDepth.grantedShopPurchaseIds, ['GPA.vip']);
    });

    test('a past VIP purchase saves before Play is told it is done', () async {
      RemoteTune.reset();
      final storage = InMemoryGameStorage();
      final director = GameDirector(storage, enableSpatialLoop: false);
      try {
        await director.boot();
        await director.startNewGame(HeroSpecs.starterUnlocked);
        final ok = await director.debugGrantShopPurchase(
          'vip_pass',
          purchaseId: 'GPA.vip.past',
          restored: true,
          recovered: true,
        );
        expect(ok, isTrue);
        expect(director.state.metaDepth.roi2.vipPass, isTrue);
        expect(
          director.state.metaDepth.grantedShopPurchaseIds,
          contains('GPA.vip.past'),
        );
        expect((await storage.load())!.metaDepth.roi2.vipPass, isTrue);
      } finally {
        director.dispose();
      }
    });

    test('a purchase that grants nothing does not record its id', () {
      const emptyPouch = ShopCatalogItem(
        id: 'test_empty_pouch',
        name: 'Empty pouch',
        description: 'Grants nothing.',
        kind: ShopOfferKind.cinders,
      );
      const emptyScroll = ShopCatalogItem(
        id: 'test_empty_scroll',
        name: 'Empty scroll',
        description: 'Grants nothing.',
        kind: ShopOfferKind.permScroll,
        oneTime: true,
      );
      final state = GameLogic.createInitialState(now: now);
      for (final item in [emptyPouch, emptyScroll]) {
        final next = ShopBilling.applyTrackedPurchase(
          state,
          item,
          purchaseId: 'GPA.${item.id}',
          now: now,
        );
        expect(identical(next, state), isTrue, reason: item.id);
        expect(
          ShopBilling.alreadyGranted(next, 'GPA.${item.id}'),
          isFalse,
          reason: item.id,
        );
      }
    });

    test('an already-owned pack still records its restore id', () {
      final item = ShopCatalog.byId['ad_free']!;
      var state = GameLogic.createInitialState(now: now);
      state = ShopBilling.applyPurchase(state, item, now: now);
      final next = ShopBilling.applyTrackedPurchase(
        state,
        item,
        purchaseId: 'GPA.owned',
        now: now,
      );
      expect(next.metaDepth.adFree, isTrue);
      expect(next.metaDepth.adTickets, state.metaDepth.adTickets);
      expect(next.metaDepth.grantedShopPurchaseIds, ['GPA.owned']);

      final noId = ShopBilling.applyTrackedPurchase(
        state,
        item,
        purchaseId: '',
        now: now,
      );
      expect(identical(noId, state), isTrue);
    });

    test('an owned pack with no id still toasts restored', () async {
      final storage = InMemoryGameStorage();
      final director = GameDirector(storage, enableSpatialLoop: false);
      try {
        await director.boot();
        await director.startNewGame(HeroSpecs.starterUnlocked);
        expect(
          await director.debugGrantShopPurchase('ad_free', purchaseId: 'GPA.a'),
          isTrue,
        );
        director.clearToast();
        final again = await director.debugGrantShopPurchase(
          'ad_free',
          purchaseId: '',
        );
        expect(again, isTrue);
        expect(director.toast, 'Ad-free restored');
      } finally {
        director.dispose();
      }
    });

    test('a cloud replace keeps a VIP pass from either file', () {
      final base = GameLogic.createInitialState(now: now);
      final device = withVip(base, vipPass: true, vipPerkSplit: true);
      final cloud = withVip(base, vipPass: false, vipPerkSplit: true);
      for (final merged in [
        PlayGamesScores.withKeptOwnership(chosen: cloud, other: device),
        PlayGamesScores.withKeptOwnership(chosen: device, other: cloud),
      ]) {
        expect(merged.metaDepth.roi2.vipPass, isTrue);
        expect(merged.metaDepth.hasVipPerks, isTrue);
      }
      final neither = PlayGamesScores.withKeptOwnership(
        chosen: cloud,
        other: cloud,
      );
      expect(neither.metaDepth.roi2.vipPass, isFalse);
    });

    test('a cloud replace does not turn Ad-free into VIP perks', () {
      final base = GameLogic.createInitialState(now: now);
      final buyer = withVip(
        base,
        vipPass: false,
        vipPerkSplit: true,
        adFree: true,
      );
      final unsplit = withVip(base, vipPass: false, vipPerkSplit: false);
      for (final merged in [
        PlayGamesScores.withKeptOwnership(chosen: unsplit, other: buyer),
        PlayGamesScores.withKeptOwnership(chosen: buyer, other: unsplit),
      ]) {
        expect(merged.metaDepth.adFree, isTrue);
        expect(merged.metaDepth.roi2.vipPass, isFalse);
        expect(merged.metaDepth.hasVipPerks, isFalse);
      }
      final grandfathered = withVip(
        base,
        vipPass: false,
        vipPerkSplit: false,
        adFree: true,
      );
      final kept = PlayGamesScores.withKeptOwnership(
        chosen: buyer,
        other: grandfathered,
      );
      expect(kept.metaDepth.hasVipPerks, isTrue);
    });

    test('clipboard import keeps device VIP and Cinders, grants neither', () {
      final base = GameLogic.createInitialState(now: now);
      final device = withVip(
        base,
        vipPass: false,
        vipPerkSplit: true,
        cinders: 5,
      );
      final pasted = withVip(
        base.copyWith(gold: 777),
        vipPass: true,
        vipPerkSplit: false,
        adFree: true,
        cinders: 900,
      );
      final stripped = PlayGamesScores.clipboardImport(
        imported: pasted,
        device: device,
      );
      expect(stripped.gold, 777);
      expect(stripped.metaDepth.adFree, isFalse);
      expect(stripped.metaDepth.roi2.vipPass, isFalse);
      expect(stripped.metaDepth.roi2.vipPerkSplit, isTrue);
      expect(stripped.metaDepth.hasVipPerks, isFalse);
      expect(stripped.metaDepth.cinders, 5);

      final unsplitPaste = withVip(
        base,
        vipPass: false,
        vipPerkSplit: false,
        cinders: 1,
      );
      final buyer = withVip(
        base,
        vipPass: true,
        vipPerkSplit: true,
        adFree: true,
        cinders: 7,
      );
      final kept = PlayGamesScores.clipboardImport(
        imported: unsplitPaste,
        device: buyer,
      );
      expect(kept.metaDepth.roi2.vipPass, isTrue);
      expect(kept.metaDepth.roi2.vipPerkSplit, isTrue);
      expect(kept.metaDepth.adFree, isTrue);
      expect(kept.metaDepth.hasVipPerks, isTrue);
      expect(kept.metaDepth.cinders, 1);
    });
  });
}

class _DenySaveStorage extends InMemoryGameStorage {
  void Function()? duringSave;

  @override
  Future<bool> save(GameState state) async {
    if (duringSave != null) {
      duringSave!.call();
      return false;
    }
    return super.save(state);
  }
}
