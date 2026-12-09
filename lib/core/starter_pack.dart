import 'ad_boost.dart';
import 'game_logic.dart';
import 'game_state.dart';
import 'remote_tune.dart';

/// R2-047: one-time starter pack offered for 48 hours after the first boss.
///
/// The window starts at the same moment as the 24h SHOP hub offer
/// ([MetaDepthState.shopOfferStartedMs]), so no new clock is saved. The row
/// stays off until Remote Config `starter_pack_listed` is on and Play returns
/// the `starter_pack` product. Nothing here sets a price.
abstract final class StarterPack {
  static const String productId = 'starter_pack';

  static const int windowMs = 48 * 60 * 60 * 1000;

  /// Scroll of Battle hours (same ×2 gold and ATK as a ticket).
  static const int battleHours = 6;
  static const int adTickets = 2;
  static const int gold = 500;

  static bool owned(GameState state) => state.metaDepth.roi2.starterPackOwned;

  static int _nowMs(DateTime? now) =>
      (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch;

  static int endsAtMs(GameState state) =>
      state.metaDepth.shopOfferStartedMs + windowMs;

  static bool windowOpen(GameState state, {DateTime? now}) {
    if (!GameLogic.showDailyChase(state)) return false;
    final start = state.metaDepth.shopOfferStartedMs;
    if (start <= 0) return false;
    final ms = _nowMs(now);
    return ms >= start && ms < start + windowMs;
  }

  /// Show the row: flag on, inside the window, not bought yet.
  /// Play listing is checked by the caller.
  static bool offerable(GameState state, {DateTime? now}) =>
      RemoteTune.starterPackListed &&
      !owned(state) &&
      windowOpen(state, now: now);

  /// Pays the pack once. A restore or a second grant changes nothing.
  static GameState grant(GameState state, {DateTime? now}) {
    if (owned(state)) return state;
    final nowMs = _nowMs(now);
    var md = GameLogic.grantFullBoostHours(
      state.metaDepth,
      battleHours,
      nowMs: nowMs,
    );
    md = md.copyWith(
      adTickets: (md.adTickets + adTickets).clamp(0, 9999),
      roi2: md.roi2.copyWith(starterPackOwned: true),
    );
    return state.copyWith(
      metaDepth: md,
      gold: state.gold + gold,
      lifetimeGoldEarned: state.lifetimeGoldEarned + gold,
    );
  }

  static String countdownLine(GameState state, {DateTime? now}) {
    final left = endsAtMs(state) - _nowMs(now);
    if (left <= 0) return '';
    final hours = (left / AdBoost.hourMs).ceil().clamp(1, 48);
    return 'Starter pack · ${hours}h left';
  }
}
