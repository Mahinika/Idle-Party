import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'analytics_events.dart';
import 'app_analytics.dart';
import 'flutter_test_env_stub.dart'
    if (dart.library.io) 'flutter_test_env_io.dart'
    as test_env;
import 'play_games_bridge.dart';
import 'play_games_scores.dart';
import 'play_leaderboard_ids.dart';
import 'remote_tune.dart';

/// One Play board the player has a rank on.
class RankBoard {
  const RankBoard({required this.id, required this.kind});

  final String id;
  final PlayBoardKind kind;

  /// Same chip names as RANKS.
  String get label => RankChange.labelFor(kind);
}

/// The one line the home screen shows after a launch.
@immutable
class RankChangeLine {
  const RankChangeLine({
    required this.label,
    required this.delta,
    required this.rank,
  });

  /// Board chip name: KEY, GAUNTLET, GR or PARTY.
  final String label;

  /// Places moved since the last launch. Positive = climbed.
  final int delta;

  /// Rank now.
  final int rank;

  bool get up => delta > 0;

  String get title {
    final n = delta.abs();
    final places = n == 1 ? 'place' : 'places';
    final players = n == 1 ? '1 player passed' : '$n players passed';
    return up ? 'Up $n $places on $label' : '$players you on $label';
  }

  String get rankLine => 'Now #$rank';

  @override
  bool operator ==(Object other) =>
      other is RankChangeLine &&
      other.label == label &&
      other.delta == delta &&
      other.rank == rank;

  @override
  int get hashCode => Object.hash(label, delta, rank);
}

/// "You went up 3 places" on launch.
///
/// Once per app process, after Play Games is already signed in (this never
/// asks the player to sign in), the player's own rank on each live board is
/// read and compared with the ranks stored on the last launch. The biggest
/// climb wins the line. With no climb, the biggest drop shows as
/// "N players passed you". No change, no line.
///
/// Remote Config `rank_change_strip` turns it off. Ranks live in
/// SharedPreferences, not the save, so a second slot does not reset them.
abstract final class RankChange {
  static const String prefsKey = 'idle_party_last_ranks';

  static final ValueNotifier<RankChangeLine?> line =
      ValueNotifier<RankChangeLine?>(null);

  static bool _checked = false;
  static Timer? _hide;

  /// How long the line stays before it leaves by itself.
  static const Duration visibleFor = Duration(seconds: 12);

  /// Wait after the home screen opens, so Play's silent sign-in can land
  /// and the line does not fight the first frame for attention.
  static const Duration startDelay = Duration(seconds: 4);

  /// True once this process has started its check.
  static bool get checked => _checked;

  /// Lets a widget test run the check through the bridge's test seam.
  @visibleForTesting
  static bool debugRunInTests = false;

  @visibleForTesting
  static void debugReset() {
    _checked = false;
    _hide?.cancel();
    _hide = null;
    line.value = null;
  }

  static String labelFor(PlayBoardKind kind) => switch (kind) {
    PlayBoardKind.timedKey => 'KEY',
    PlayBoardKind.gauntlet => 'GAUNTLET',
    PlayBoardKind.greaterRift => 'GR',
    PlayBoardKind.partyPower => 'PARTY',
  };

  /// Live boards for [monthKey]. Months that reuse a board share its id,
  /// so a rank survives the month rolling onto the same board.
  static List<RankBoard> boardsFor(String monthKey) {
    final out = <RankBoard>[];
    final seen = <String>{};
    void add(String id, PlayBoardKind kind) {
      if (!PlayLeaderboardIds.isLiveBoardId(id) || !seen.add(id)) return;
      out.add(RankBoard(id: id, kind: kind));
    }

    if (PlayLeaderboardIds.hasBoards(monthKey)) {
      add(PlayLeaderboardIds.timedKeyId(monthKey), PlayBoardKind.timedKey);
      add(PlayLeaderboardIds.gauntletId(monthKey), PlayBoardKind.gauntlet);
    }
    if (PlayLeaderboardIds.hasGreaterRiftBoard(monthKey)) {
      add(
        PlayLeaderboardIds.greaterRiftId(monthKey),
        PlayBoardKind.greaterRift,
      );
    }
    if (PlayLeaderboardIds.hasPartyPowerBoard) {
      add(PlayLeaderboardIds.partyPowerId, PlayBoardKind.partyPower);
    }
    return out;
  }

  /// The line to show, or null. Only boards ranked both times count.
  static RankChangeLine? compare({
    required List<RankBoard> boards,
    required Map<String, int> before,
    required Map<String, int> now,
  }) {
    final ups = <RankChangeLine>[];
    final downs = <RankChangeLine>[];
    for (final b in boards) {
      final was = before[b.id];
      final is_ = now[b.id];
      if (was == null || is_ == null || was <= 0 || is_ <= 0) continue;
      final delta = was - is_;
      if (delta == 0) continue;
      final l = RankChangeLine(label: b.label, delta: delta, rank: is_);
      (delta > 0 ? ups : downs).add(l);
    }
    final pool = ups.isNotEmpty ? ups : downs;
    if (pool.isEmpty) return null;
    pool.sort((a, b) {
      final byMove = b.delta.abs().compareTo(a.delta.abs());
      if (byMove != 0) return byMove;
      return a.rank.compareTo(b.rank);
    });
    return pool.first;
  }

  /// Stored ranks merged with [now]. A board missing this time keeps its
  /// old rank so one failed read does not wipe the comparison.
  static Map<String, int> merge(
    Map<String, int> before,
    Map<String, int> now,
  ) => <String, int>{...before, ...now};

  static Map<String, int> decode(String? raw) {
    if (raw == null || raw.isEmpty) return const {};
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return const {};
      final out = <String, int>{};
      map.forEach((k, v) {
        if (k is String && v is num && v > 0) out[k] = v.toInt();
      });
      return out;
    } catch (_) {
      return const {};
    }
  }

  /// Once per process. Safe to call on every home build. Never throws.
  static Future<void> checkOnce({
    required String monthKey,
    Future<Map<String, int>> Function(List<String> ids)? loadRanks,
    Duration delay = startDelay,
  }) async {
    if (_checked) return;
    // Widget tests of the home screen must not arm the start delay. A test
    // that wants the check passes [loadRanks] or sets [debugRunInTests].
    if (loadRanks == null &&
        !debugRunInTests &&
        test_env.inFlutterTestProcess()) {
      return;
    }
    _checked = true;
    if (!RemoteTune.rankChangeStrip) return;
    try {
      if (delay > Duration.zero) await Future<void>.delayed(delay);
      final boards = boardsFor(monthKey);
      if (boards.isEmpty) return;
      final load = loadRanks ?? PlayGamesBridge.loadMyRanks;
      final now = await load(boards.map((b) => b.id).toList());
      if (now.isEmpty) return;
      final prefs = await SharedPreferences.getInstance();
      final before = decode(prefs.getString(prefsKey));
      await prefs.setString(prefsKey, jsonEncode(merge(before, now)));
      if (!RemoteTune.rankChangeStrip) return;
      final next = compare(boards: boards, before: before, now: now);
      if (next == null) return;
      line.value = next;
      unawaited(
        AppAnalytics.logEvent(AnalyticsEvents.rankChangeShown, {
          'dir': next.up ? 'up' : 'down',
          'board': next.label,
        }),
      );
      _hide?.cancel();
      _hide = Timer(visibleFor, dismiss);
    } catch (e, st) {
      if (kDebugMode) debugPrint('Rank change skipped: $e\n$st');
    }
  }

  /// The player tapped the line: count it, then hide it.
  static void tapped() {
    final l = line.value;
    if (l != null) {
      unawaited(
        AppAnalytics.logEvent(AnalyticsEvents.rankChangeTap, {
          'dir': l.up ? 'up' : 'down',
          'board': l.label,
        }),
      );
    }
    dismiss();
  }

  static void dismiss() {
    _hide?.cancel();
    _hide = null;
    line.value = null;
  }
}
