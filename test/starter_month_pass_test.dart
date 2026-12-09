import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/ad_boost.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/month_pass.dart';
import 'package:idle_party/core/play_games_scores.dart';
import 'package:idle_party/core/remote_tune.dart';
import 'package:idle_party/core/shop_billing.dart';
import 'package:idle_party/core/shop_catalog.dart';
import 'package:idle_party/core/shop_hub_offer.dart';
import 'package:idle_party/core/starter_pack.dart';
import 'package:idle_party/models/roi2_persist.dart';

void main() {
  final now = DateTime.utc(2026, 12, 9, 12);
  const hour = Duration(hours: 1);

  setUp(RemoteTune.reset);
  tearDown(RemoteTune.reset);

  /// A save that killed the first boss at [bossAt].
  GameState afterFirstBoss(DateTime bossAt) {
    final s = GameLogic.createInitialState(now: bossAt);
    return ShopHubOffer.ensureWindow(s.copyWith(bossVictories: 1), now: bossAt);
  }

  group('R2-047 starter pack', () {
    final item = ShopCatalog.byId[StarterPack.productId]!;

    test('catalog row is a one-time pack with the proposed contents', () {
      expect(item.kind, ShopOfferKind.starterPack);
      expect(item.oneTime, isTrue);
      expect(item.isConsumable, isFalse);
      expect(item.description, contains('6 hours Scroll of Battle'));
      expect(item.description, contains('2 Ad Tickets'));
      expect(item.description, contains('500 gold'));
      expect(StarterPack.productId, isNot('ad_free'));
    });

    test('hidden while the Remote Config flag is off', () {
      final state = afterFirstBoss(now);
      expect(RemoteTune.starterPackListed, isFalse);
      expect(
        ShopCatalog.shelf(playListed: {item.id}, state: state, now: now),
        isNot(contains(item)),
      );
      expect(ShopCatalog.mayBuy(item.id, playLists: true), isFalse);
      expect(
        ShopHubOffer.featuredItem(
          state,
          now: now,
          playListsAdFree: false,
          playListsStarter: true,
        )?.id,
        isNot(item.id),
      );
    });

    test('flag on: shown for 48 hours after the first boss, then hidden', () {
      RemoteTune.apply(starterPackListed: true);
      final state = afterFirstBoss(now);
      List<ShopCatalogItem> shelfAt(DateTime t) =>
          ShopCatalog.shelf(playListed: {item.id}, state: state, now: t);

      expect(shelfAt(now), contains(item));
      expect(shelfAt(now.add(hour * 47)), contains(item));
      expect(shelfAt(now.add(hour * 48)), isNot(contains(item)));
      // Play must list it, and the shelf needs the save.
      expect(
        ShopCatalog.shelf(playListed: const {}, state: state, now: now),
        isNot(contains(item)),
      );
      expect(ShopCatalog.shelf(playListed: {item.id}), isNot(contains(item)));
      expect(ShopCatalog.mayBuy(item.id, playLists: true), isTrue);
      expect(ShopCatalog.mayBuy(item.id, playLists: false), isFalse);
    });

    test('flag on: leads the hub offer and its countdown past 24h', () {
      RemoteTune.apply(starterPackListed: true);
      final state = afterFirstBoss(now);
      final at30h = now.add(hour * 30);
      expect(
        ShopHubOffer.featuredItem(
          state,
          now: at30h,
          playListsStarter: true,
        )?.id,
        item.id,
      );
      expect(
        ShopHubOffer.countdownLine(state, now: at30h, playListsStarter: true),
        'Starter pack · 18h left',
      );
      expect(
        ShopHubOffer.featuredItem(state, now: at30h, playListsStarter: false),
        isNull,
      );
    });

    test('not before the first boss', () {
      RemoteTune.apply(starterPackListed: true);
      final fresh = GameLogic.createInitialState(now: now);
      expect(StarterPack.windowOpen(fresh, now: now), isFalse);
      expect(
        ShopCatalog.shelf(playListed: {item.id}, state: fresh, now: now),
        isNot(contains(item)),
      );
    });

    test('purchase pays 6h Battle, 2 tickets, 500 gold once', () {
      var state = afterFirstBoss(now);
      final gold = state.gold;
      final tickets = state.metaDepth.adTickets;
      state = ShopBilling.applyTrackedPurchase(
        state,
        item,
        purchaseId: 'GPA.starter',
        now: now,
      );
      final md = state.metaDepth;
      expect(state.gold, gold + 500);
      expect(md.adTickets, tickets + 2);
      final sixHours = now.millisecondsSinceEpoch + 6 * AdBoost.hourMs;
      expect(md.adAtkUntilMs, sixHours);
      expect(md.adGoldUntilMs, sixHours);
      expect(md.roi2.starterPackOwned, isTrue);
      expect(ShopBilling.isOwned(state, item), isTrue);

      // A restore of the same entitlement pays nothing more.
      final again = ShopBilling.applyPurchase(state, item, now: now);
      expect(again.gold, state.gold);
      expect(again.metaDepth.adTickets, md.adTickets);

      RemoteTune.apply(starterPackListed: true);
      expect(
        ShopCatalog.shelf(playListed: {item.id}, state: state, now: now),
        isNot(contains(item)),
      );
    });
  });

  group('R2-124 30-day pass', () {
    final item = ShopCatalog.byId[MonthPass.productId]!;

    test('catalog row: consumable, hidden while the flag is off', () {
      expect(item.kind, ShopOfferKind.monthPass);
      expect(item.isConsumable, isTrue);
      expect(item.description, contains('Not Ad-free'));
      expect(item.description, contains('Not a subscription'));
      expect(ShopCatalog.shelf(playListed: {item.id}), isNot(contains(item)));
      expect(ShopCatalog.mayBuy(item.id, playLists: true), isFalse);
      RemoteTune.apply(monthPassListed: true);
      expect(ShopCatalog.shelf(playListed: {item.id}), contains(item));
      expect(ShopCatalog.mayBuy(item.id, playLists: true), isTrue);
    });

    test('each purchase adds 30 days from the later of now and the end', () {
      var state = GameLogic.createInitialState(now: now);
      state = ShopBilling.applyTrackedPurchase(
        state,
        item,
        purchaseId: 'GPA.m1',
        now: now,
      );
      final end1 = now.millisecondsSinceEpoch + MonthPass.durationMs;
      expect(state.metaDepth.roi2.monthPassUntilMs, end1);
      expect(MonthPass.daysLeft(state.metaDepth, now: now), 30);

      // Same purchase id again: no extra days.
      final dup = ShopBilling.applyTrackedPurchase(
        state,
        item,
        purchaseId: 'GPA.m1',
        now: now,
      );
      expect(dup.metaDepth.roi2.monthPassUntilMs, end1);

      // Early renewal stacks on the end date.
      final later = now.add(const Duration(days: 10));
      state = ShopBilling.applyTrackedPurchase(
        state,
        item,
        purchaseId: 'GPA.m2',
        now: later,
      );
      expect(
        state.metaDepth.roi2.monthPassUntilMs,
        end1 + MonthPass.durationMs,
      );
      expect(ShopBilling.isOwned(state, item), isFalse);
    });

    test('daily five tickets while active; ads are not skipped', () {
      var state = GameLogic.createInitialState(now: now);
      expect(AdBoost.canClaimAdFreeDaily(state.metaDepth, now: now), isFalse);
      state = MonthPass.grant(state, now: now);
      final md = state.metaDepth;
      expect(md.hasVipPerks, isFalse);
      expect(md.adFree, isFalse);
      expect(AdBoost.canClaimAdFreeDaily(md, now: now), isTrue);

      final before = md.adTickets;
      state = GameLogic.claimAdFreeDailyTicket(state, now: now);
      expect(state.metaDepth.adTickets, before + AdBoost.adFreeDailyTickets);
      expect(AdBoost.canClaimAdFreeDaily(state.metaDepth, now: now), isFalse);

      final after = now.add(const Duration(days: 31));
      expect(AdBoost.canClaimAdFreeDaily(state.metaDepth, now: after), isFalse);
      expect(MonthPass.active(state.metaDepth, now: after), isFalse);
    });

    test('Daily Vault pays +10 essence while active', () {
      GameState ready(GameState s) {
        final w = GameLogic.ensureWeeklyContract(s, now: now);
        return w.copyWith(
          bossVictories: 1,
          metaDepth: w.metaDepth.copyWith(
            dailyVaultClears: GameLogic.dailyVaultClearTarget,
            dailyVaultClaimed: false,
          ),
        );
      }

      final base = ready(GameLogic.createInitialState(now: now));
      final plain = GameLogic.claimDailyVault(base, now: now);
      final withPass = GameLogic.claimDailyVault(
        MonthPass.grant(base, now: now),
        now: now,
      );
      expect(plain.metaDepth.dailyVaultClaimed, isTrue);
      expect(withPass.essence - plain.essence, MonthPass.vaultEssence);
    });
  });

  test('save round-trip keeps both fields; old JSON defaults off', () {
    const roi = Roi2Persist(starterPackOwned: true, monthPassUntilMs: 1234);
    final back = Roi2Persist.fromJson(roi.toJson(), adFree: false);
    expect(back.starterPackOwned, isTrue);
    expect(back.monthPassUntilMs, 1234);
    final old = Roi2Persist.fromJson(<String, dynamic>{
      'vipPerkSplit': true,
    }, adFree: false);
    expect(old.starterPackOwned, isFalse);
    expect(old.monthPassUntilMs, 0);
  });

  test('cloud merge keeps the paid starter pack and the later pass end', () {
    final base = GameLogic.createInitialState(now: now);
    final a = base.copyWith(
      metaDepth: base.metaDepth.copyWith(
        roi2: base.metaDepth.roi2.copyWith(
          starterPackOwned: true,
          monthPassUntilMs: 100,
        ),
      ),
    );
    final b = base.copyWith(
      metaDepth: base.metaDepth.copyWith(
        roi2: base.metaDepth.roi2.copyWith(monthPassUntilMs: 500),
      ),
    );
    for (final merged in [
      PlayGamesScores.withKeptOwnership(chosen: a, other: b),
      PlayGamesScores.withKeptOwnership(chosen: b, other: a),
    ]) {
      expect(PlayGamesScores.hasPaidOwnership(merged), isTrue);
      expect(merged.metaDepth.roi2.starterPackOwned, isTrue);
      expect(merged.metaDepth.roi2.monthPassUntilMs, 500);
    }
  });
}
