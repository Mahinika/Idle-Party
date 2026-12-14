import '../models/meta_depth.dart';

/// Grants on [MetaDepthState.paidSeasonPass] (`season_pass_premium`). One-time
/// Play SKU; not the consumable [MonthPass] row.
abstract final class SeasonPassPremium {
  /// Permanent combat AP on every spec (not a kit edit).
  static const int attackPercent = 100;

  /// Permanent party XP from kills (stacks additively with SCROLLS %).
  static const int xpPercent = 100;

  /// Story-cave catch-up and hub chest use the same caps as SHOP Long Away.
  static bool longAwayCaps(MetaDepthState md) =>
      md.shopLongAway || md.paidSeasonPass;

  static int maxCombatPace(MetaDepthState md) => md.paidSeasonPass ? 3 : 2;

  static int clampCombatPace(MetaDepthState md, int pace) =>
      pace.clamp(1, maxCombatPace(md));

  static String combatPaceLabel(int pace) {
    final p = pace < 1 ? 1 : pace;
    return 'Fight speed $p×';
  }

  static String paceChipLabel(int pace) {
    final p = pace < 1 ? 1 : pace;
    return 'PACE $p×';
  }
}