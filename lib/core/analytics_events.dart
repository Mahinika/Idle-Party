import 'funnel_analytics.dart';

/// Firebase Analytics event ids and GA4-safe param helpers.
abstract final class AnalyticsEvents {
  static const appColdStart = 'app_cold_start';
  static const coachStep = 'coach_step';
  static const firstUpgrade = 'first_upgrade';

  static const tutorialStart = 'tutorial_start';
  static const tutorialStepShown = 'tutorial_step_shown';
  static const tutorialStepComplete = 'tutorial_step_complete';
  static const tutorialSkip = 'tutorial_skip';
  static const tutorialComplete = 'tutorial_complete';
  static const tutorialTipShown = 'tutorial_tip_shown';
  static const earnVirtualCurrency = 'earn_virtual_currency';
  static const tutorialGoldSource = 'tutorial';

  static const welcomeBackAdTap = 'welcome_back_ad_tap';
  static const welcomeBackAdSkip = 'welcome_back_ad_skip';

  static const rewardedOffer = 'rewarded_offer';
  static const rewardedTap = 'rewarded_tap';
  static const rewardedComplete = 'rewarded_complete';
  static const rewardedSkip = 'rewarded_skip';
  static const rewardedLoadFail = 'rewarded_load_fail';

  /// A daily rewarded cap blocked another grant, or the grant that filled it.
  static const adDailyCapHit = 'ad_daily_cap_hit';

  /// A SCROLLS ticket was spent on a buff.
  static const scrollSpent = 'scroll_spent';

  static const storeProductView = 'store_product_view';
  static const storePurchaseStart = 'store_purchase_start';
  static const storePurchaseCancel = 'store_purchase_cancel';
  static const storePurchaseFail = 'store_purchase_fail';

  /// User properties. Names stay within the 24-character Firebase limit.
  static const propInstallCohort = 'install_cohort';
  static const propDaysSinceInstall = 'days_since_install';
  static const propAdFree = 'ad_free';
  static const propSeasonPass = 'season_pass';
  static const propBuildMode = 'build_mode';

  /// Play Billing's user-cancel response is code 1, often on an error status.
  static bool billingUserCanceled(String code) {
    final lower = code.toLowerCase();
    return lower == '1' || lower.contains('usercancel');
  }

  /// SCROLLS or CAMP Ad-free line. Once per save. Not a buy sheet.
  static const adFreeNudgeView = 'ad_free_nudge_view';
  static const adFreeNudgeTap = 'ad_free_nudge_tap';

  static const scrollWellFree = 'scroll_well_free';
  static const scrollWellAd = 'scroll_well_ad';

  static const questReroll = 'quest_reroll';

  /// The launch rank line was shown / tapped (param `dir`: up or down).
  /// Tells us whether the line brings players back to RANKS.
  static const rankChangeShown = 'rank_change_shown';
  static const rankChangeTap = 'rank_change_tap';

  static const notifyOpen = 'notify_open';
  static const notifyPromptShown = 'notify_prompt_shown';
  static const notifyLater = 'notify_later';

  /// TIP A FRIEND: the share sheet opened with this save's code.
  static const friendInviteShare = 'friend_invite_share';

  /// A friend code was claimed. `source` is `typed` or `install`, `status`
  /// is a [FriendClaimStatus] name.
  static const friendCodeApply = 'friend_code_apply';

  /// New friends were paid out to the inviter. `friends` is the count.
  static const friendInvitePaid = 'friend_invite_paid';
  static const bossClear = 'boss_clear';
  static const dailyRunComplete = 'daily_run_complete';

  /// Matches [FirstSessionTips.tips] ids (coach only, not boot intro).
  static const Set<String> coachTipIds = {
    'first_run',
    'hub_enter',
    'godhand',
    'farm_push',
    'kit_abilities',
    'bag',
    'forge',
    'sanctuary',
  };

  static const placementWelcomeBack = 'welcome_back';
  static const placementReinstallPouch = 'reinstall_pouch';
  static const placementWispGift = 'wisp_gift';
  static const placementPowerups = 'powerups';
  static const placementCampAd = 'camp_ad';
  static const placementScrollWell = 'scroll_well';
  static const placementQuestReroll = 'quest_reroll';
  static const placementWipeRetry = 'wipe_retry';
  static const placementWipeRevive = 'wipe_revive';

  /// E2: the HUD WATCH chip right after a boss dies (same Ad Ticket).
  static const placementBossDown = 'boss_down';

  /// Hub-income minutes a gold reward is worth. Sent as [incomeMinutesBucket].
  static String incomeMinutesBucket(int minutes) {
    final m = minutes < 0 ? 0 : minutes;
    if (m <= 0) return '0';
    if (m < 30) return 'lt_30m';
    if (m < 60) return '30_60m';
    if (m < 120) return '1_2h';
    if (m < 240) return '2_4h';
    return '4h_plus';
  }

  /// Offline away time on Welcome Back (seconds).
  static String offlineSecondsBucket(int seconds) {
    final s = seconds.clamp(0, 86400 * 14);
    if (s < 60) return 'lt_1m';
    if (s < 300) return '1_5m';
    if (s < 900) return '5_15m';
    if (s < 3600) return '15_60m';
    if (s < 14400) return '1_4h';
    if (s < 28800) return '4_8h';
    return '8h_cap';
  }

  /// Welcome Back gold credited this trip.
  static String offlineGoldBucket(int gold) {
    final g = gold.clamp(0, 999999999);
    if (g <= 0) return '0';
    if (g < 50) return '1_49';
    if (g < 200) return '50_199';
    if (g < 1000) return '200_999';
    if (g < 5000) return '1k_5k';
    return '5k_plus';
  }

  static int? daysSinceInstallMs(int installMs, DateTime now) {
    if (installMs <= 0) return null;
    final install = DateTime.fromMillisecondsSinceEpoch(installMs, isUtc: true);
    return FunnelAnalytics.utcCalendarDaysApart(install, now.toUtc());
  }
}
