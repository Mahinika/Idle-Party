import 'game_logic.dart';
import 'game_state.dart';
import 'menu_alerts.dart';
import 'mission_board.dart';
import 'meta_systems.dart';

enum TodayItem { vault, dailyRun, quests }

/// One row on the TODAY board: what it is, where it stands, the one action.
class TodayRow {
  const TodayRow({
    required this.item,
    required this.title,
    required this.status,
    required this.done,
    required this.ready,
    this.action,
  });

  final TodayItem item;
  final String title;
  final String status;

  /// Nothing left to do today.
  final bool done;

  /// A prize waits on one tap.
  final bool ready;

  /// Button label, or null when there is nothing to press.
  final String? action;
}

/// B4: the day's three systems on one board, still three systems.
///
/// Daily Vault, Daily Run and the quests keep their own rules and screens;
/// this only reads them and points at each one. No new save field.
abstract final class TodayBoard {
  static const String title = 'TODAY';

  static List<TodayRow> rows(GameState state, {DateTime? now}) => [
    ?_vault(state),
    ?_dailyRun(state, now: now),
    ?_quests(state),
  ];

  /// The MENU tile shows once the board has something on it.
  static bool visible(GameState state) =>
      GameLogic.showDailyChase(state) && rows(state).isNotEmpty;

  /// Something on the board can be claimed now.
  static bool badge(GameState state) => rows(state).any((r) => r.ready);

  /// One line for today's Daily quest with its pay, for Welcome Back and
  /// the TODAY card. Empty before quests unlock, or when the Daily is
  /// already claimed or finished (the claim button says that).
  static String dailyQuestLine(GameState state) {
    if (!MenuTabs.showQuests(state) || state.missions.isEmpty) return '';
    final m = state.missions.length > MissionBoard.dailySlot
        ? state.missions[MissionBoard.dailySlot]
        : state.missions.first;
    if (m.claimed || m.isComplete) return '';
    final pay = <String>[
      if (m.goldReward > 0) '+${m.goldReward} gold',
      if (m.essenceReward > 0) '+${m.essenceReward} essence',
    ].join(' ');
    if (pay.isEmpty) return '';
    return '${m.title} (${m.progress}/${m.target}) · $pay';
  }

  /// "2/3 done" under the title.
  static String summary(List<TodayRow> rows) {
    final done = rows.where((r) => r.done).length;
    return '$done/${rows.length} done';
  }

  static TodayRow? _vault(GameState state) {
    final md = state.metaDepth;
    if (!GameLogic.showDailyVault(state) && !md.dailyVaultClaimed) return null;
    final pay = GameLogic.checkInPayout(state);
    if (md.dailyVaultClaimed) {
      return TodayRow(
        item: TodayItem.vault,
        title: 'Daily Vault',
        status: 'Claimed. Tomorrow: ${pay.name}.',
        done: true,
        ready: false,
      );
    }
    if (GameLogic.canClaimDailyVault(state)) {
      return TodayRow(
        item: TodayItem.vault,
        title: 'Daily Vault',
        status: 'Ready: ${pay.name} · ${pay.prize}.',
        done: false,
        ready: true,
        action: 'CLAIM',
      );
    }
    final target = GameLogic.dailyVaultClearTarget;
    final clears = md.dailyVaultClears.clamp(0, target);
    return TodayRow(
      item: TodayItem.vault,
      title: 'Daily Vault',
      status: 'Clear a floor to fill it ($clears/$target).',
      done: false,
      ready: false,
      action: 'VAULT',
    );
  }

  static TodayRow? _dailyRun(GameState state, {DateTime? now}) {
    if (!GameLogic.showDailyRunOnHub(state)) return null;
    if (MetaSystems.isDailyClaimedToday(state, now: now)) {
      return const TodayRow(
        item: TodayItem.dailyRun,
        title: 'Daily Run',
        status: 'Done today.',
        done: true,
        ready: false,
      );
    }
    return const TodayRow(
      item: TodayItem.dailyRun,
      title: 'Daily Run',
      status: 'Not run yet today.',
      done: false,
      ready: false,
      action: 'RUN',
    );
  }

  static TodayRow? _quests(GameState state) {
    if (!MenuTabs.showQuests(state) || state.missions.isEmpty) return null;
    final total = state.missions.length;
    final claimed = state.missions.where((m) => m.claimed).length;
    final ready = state.missions.where((m) => m.canClaim).length;
    if (ready > 0) {
      return TodayRow(
        item: TodayItem.quests,
        title: 'Quests',
        status: ready == 1 ? '1 ready to claim.' : '$ready ready to claim.',
        done: false,
        ready: true,
        action: 'QUESTS',
      );
    }
    final allDone = claimed >= total;
    return TodayRow(
      item: TodayItem.quests,
      title: 'Quests',
      status: allDone ? 'All claimed.' : '$claimed/$total claimed.',
      done: allDone,
      ready: false,
      action: allDone ? null : 'QUESTS',
    );
  }
}
