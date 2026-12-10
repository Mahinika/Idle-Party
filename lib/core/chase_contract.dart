import 'ascend_roadmap.dart';
import 'first_climb_coach.dart';
import 'game_logic.dart';
import 'game_state.dart';
import 'hub_chase.dart';
import 'next_goal.dart';
import 'return_week.dart';

/// Shared “what am I chasing?” for hub TODAY, offline Up next, and Ascend copy.
///
/// Selection lives in [HubChase.forState]; this facade keeps every surface on
/// the same title / urgency / teaser (see docs/CHASE_CONTRACT.md).
class ChaseContract {
  const ChaseContract({required this.chase, this.ascendTeaser});

  final HubChase chase;

  /// Next kit / Gauntlet unlock blurb when the chase is Ascend-related.
  final String? ascendTeaser;

  HubChaseKind get kind => chase.kind;
  String get title => chase.title;
  String get detail => chase.detail;
  String? get progressLabel => chase.progressLabel;
  HubChaseUrgency get urgency => chase.urgency;
  String? get zoneId => chase.zoneId;

  bool get isReady => urgency == HubChaseUrgency.ready;
  bool get isAlmost => urgency == HubChaseUrgency.almost;
  bool get isClaimable =>
      kind == HubChaseKind.claimDailyVault ||
      kind == HubChaseKind.claimMissions ||
      (kind == HubChaseKind.monthGoal && isReady) ||
      (kind == HubChaseKind.weekGoal && isReady) ||
      kind == HubChaseKind.meetHero ||
      kind == HubChaseKind.equipBag ||
      kind == HubChaseKind.marketUpgrade ||
      kind == HubChaseKind.ascend;

  /// Offline welcome + any “Up next” chrome — same words as hub TODAY.
  /// Urgency stays on the hub chip; this line is title-only (no READY echo).
  String get upNextLine => 'Up next: $title';

  /// One-line “why this job” — same contract, not a second chase.
  String get whyLine {
    if (kind == HubChaseKind.clearFloors) {
      final t = title;
      if (t.startsWith('Almost every hero') ||
          t.startsWith('Almost every active hero') ||
          t.startsWith('Almost party') ||
          t.startsWith('Level every hero') ||
          t.startsWith('Level every active hero') ||
          t.startsWith('Level the party')) {
        return 'Why: those levels open the hunts.';
      }
      if (t.startsWith('Rebuild')) return 'Why: re-equip after Rebirth.';
      if (t.startsWith('Almost Rebirth')) return 'Why: one boss, then Rebirth.';
      if (t.startsWith('Grow the party') || t.startsWith('Floor ')) {
        return 'Why: grow the party first.';
      }
      return 'Why: push this cave.';
    }
    return switch (kind) {
      HubChaseKind.claimDailyVault => 'Why: vault ready — claim first.',
      HubChaseKind.claimMissions => 'Why: quests ready on MORE · QUESTS.',
      HubChaseKind.contractAlmost => 'Why: one step left on the Contract.',
      HubChaseKind.monthGoal => 'Why: month pass ready.',
      HubChaseKind.weekGoal => 'Why: week goal ready.',
      HubChaseKind.meetHero => 'Why: new specialization on ROSTER.',
      HubChaseKind.equipBag => 'Why: stronger gear in BAG.',
      HubChaseKind.marketUpgrade => 'Why: affordable STORE upgrade.',
      HubChaseKind.ascend => 'Why: Rebirth ready — Blessing stacks.',
      HubChaseKind.dailyVaultProgress =>
        chase.title.startsWith('Tomorrow')
            ? 'Why: reopen for that cave.'
            : chase.title.contains('·')
            ? 'Why: one clear, then spend the prize.'
            : 'Why: one clear fills vault.',
      HubChaseKind.dailyRun => 'Why: free Daily Run open.',
      HubChaseKind.keystone => 'Why: KEY is the next climb.',
      HubChaseKind.gauntletMilestone => 'Why: Gauntlet is next.',
      HubChaseKind.greaterRiftMilestone => 'Why: timed Ranked GR ladder.',
      HubChaseKind.riftMilestone => 'Why: Farm Rift for gear.',
      HubChaseKind.ashenCrown => 'Why: weekly Ashen ticket.',
      HubChaseKind.unlockZone => 'Why: next cave in reach.',
      HubChaseKind.clearFloors => 'Why: push this cave.',
      HubChaseKind.willRank =>
        'Why: ${chase.title} — Will titles from CODEX / pets / relics.',
      HubChaseKind.doneForToday => 'Why: dailies settled — rest OK.',
    };
  }

  /// Short CTA when [isReady] (hub / offline action buttons).
  String? get readyActionLabel => switch (kind) {
    HubChaseKind.claimDailyVault => 'CLAIM VAULT',
    HubChaseKind.claimMissions => 'CLAIM QUESTS',
    HubChaseKind.monthGoal => 'CLAIM MONTH',
    HubChaseKind.weekGoal => 'CLAIM WEEK',
    HubChaseKind.meetHero => 'OPEN ROSTER',
    HubChaseKind.equipBag =>
      progressLabel != null && progressLabel!.startsWith('EQUIP')
          ? progressLabel
          : 'EQUIP',
    HubChaseKind.marketUpgrade => 'OPEN TRAIN',
    HubChaseKind.ascend => 'REBIRTH',
    HubChaseKind.dailyRun => 'DAILY RUN',
    HubChaseKind.keystone =>
      chase.keyLevel != null ? 'ENTER KEY +${chase.keyLevel}' : 'ENTER KEY',
    HubChaseKind.gauntletMilestone => 'GAUNTLET',
    HubChaseKind.riftMilestone => 'FARM RIFT',
    HubChaseKind.greaterRiftMilestone =>
      chase.progressLabel != null && chase.progressLabel!.startsWith('RANK GR')
          ? chase.progressLabel!.replaceFirst('RANK GR', 'RANKED GR')
          : 'RANKED GR',
    HubChaseKind.ashenCrown => 'ASHEN CROWN',
    HubChaseKind.doneForToday => 'GAUNTLET',
    HubChaseKind.unlockZone => zoneId != null ? 'PATH' : null,
    _ => null,
  };

  /// One priority line for fight chrome, town, sheets, and Welcome Back.
  /// [FirstClimbCoach] and [HubChase] stay the only sources — no second list.
  static String? goalLine(
    GameState state, {
    required bool inDungeon,
    DateTime? now,
  }) {
    final climb = FirstClimbCoach.line(state, inDungeon: inDungeon);
    if (climb != null && climb.isNotEmpty) return climb;
    if (!inDungeon && ReturnWeek.active(state)) {
      final rw = ReturnWeek.coachLine(state);
      // "Tomorrow: …" belongs on the town card, not the top bar or sheets.
      if (rw.isNotEmpty && !rw.startsWith('Tomorrow:')) return rw;
    }
    if (!inDungeon &&
        GameLogic.firstBossPending(state) &&
        GameLogic.canClaimDailyVault(state)) {
      return 'Tap CLAIM VAULT.';
    }
    final chase = HubChase.forState(state, now: now);
    // D1: nothing to claim, but gold already covers the next TRAIN buy. Say
    // so: it is the smallest step that makes the party stronger.
    final trainReady = NextGoal.readyLine(state);
    if (trainReady != null &&
        chase.urgency != HubChaseUrgency.ready &&
        !ChaseContract(chase: chase).isClaimable) {
      return trainReady;
    }
    final title = chase.title.trim();
    if (title.isEmpty || title.startsWith('Tomorrow:')) return null;
    if (inDungeon) {
      if (chase.kind == HubChaseKind.dailyVaultProgress &&
          title.contains('·')) {
        return null;
      }
      if (chase.kind == HubChaseKind.claimDailyVault) return null;
    }
    return title;
  }

  static ChaseContract fromState(GameState state, {DateTime? now}) {
    final chase = HubChase.forState(state, now: now);
    String? teaser;
    final firstHour = !GameLogic.showDailyChase(state);
    if (chase.kind == HubChaseKind.ascend ||
        (chase.kind == HubChaseKind.clearFloors && !firstHour)) {
      teaser =
          AscendRoadmap.nextMissingKitTeaser(state) ??
          AscendRoadmap.chaseTeaser(state.ascensionLevel);
    } else if (chase.kind == HubChaseKind.meetHero) {
      teaser = chase.detail;
    }
    return ChaseContract(chase: chase, ascendTeaser: teaser);
  }
}
