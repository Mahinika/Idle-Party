import 'game_state.dart';
import 'remote_tune.dart';
import '../models/meta_depth.dart';

/// R2-124: 30-day pass sold beside VIP, not instead of it.
///
/// Five daily Ad Tickets (the VIP daily claim) and +[vaultEssence] on each
/// Daily Vault claim while it runs. No gold multiplier, no gear, no Ad-free.
/// A purchase is a Play consumable: each buy adds [days] to the end date, so
/// buying early never wastes days. The row stays off until Remote Config
/// `month_pass_listed` is on and Play returns `month_pass`. No price here.
abstract final class MonthPass {
  static const String productId = 'month_pass';
  static const int days = 30;
  static const int durationMs = days * 24 * 60 * 60 * 1000;

  /// Extra essence on a Daily Vault claim. Not a change to the vault formula.
  static const int vaultEssence = 10;

  static int _nowMs(DateTime? now) =>
      (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch;

  static bool active(MetaDepthState md, {DateTime? now}) =>
      md.roi2.monthPassUntilMs > _nowMs(now);

  /// Whole days left, rounded up. 0 when off.
  static int daysLeft(MetaDepthState md, {DateTime? now}) {
    final left = md.roi2.monthPassUntilMs - _nowMs(now);
    if (left <= 0) return 0;
    return (left / (24 * 60 * 60 * 1000)).ceil();
  }

  /// SHOP shows the row. Play listing is checked by the caller.
  static bool get listed => RemoteTune.monthPassListed;

  /// Adds [days] from the later of now and the current end.
  static GameState grant(GameState state, {DateTime? now}) {
    final md = state.metaDepth;
    final nowMs = _nowMs(now);
    final from = md.roi2.monthPassUntilMs > nowMs
        ? md.roi2.monthPassUntilMs
        : nowMs;
    return state.copyWith(
      metaDepth: md.copyWith(
        roi2: md.roi2.copyWith(monthPassUntilMs: from + durationMs),
      ),
    );
  }

  static String statusLine(MetaDepthState md, {DateTime? now}) {
    final left = daysLeft(md, now: now);
    if (left <= 0) return '';
    return left == 1 ? '30-day pass · last day' : '30-day pass · ${left}d left';
  }
}
