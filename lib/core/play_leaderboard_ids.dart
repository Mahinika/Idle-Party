/// Google Play Games leaderboard IDs per calendar month (`yyyy-MM`).
///
/// Create matching boards in Play Console (Play Games Services → Leaderboards),
/// then paste the Android IDs here. Empty string = soft-fail (no submit / show).
abstract final class PlayLeaderboardIds {
  /// Snapshot name for Play Games Saved Games (must match [PlayGamesBridge]).
  static const String cloudSaveName = 'idle_party_save_v2';

  /// Month → (timed KEY, gauntlet, greater Rift board ids).
  ///
  /// Play Console boards for season 2026-08 (Idle Party Games project 986358854278).
  /// Greater Rift Android ID is the Sep board (`Greater Rift 2026-09`).
  static const Map<String, ({String timedKey, String gauntlet, String greaterRift})>
      byMonth =
      <String, ({String timedKey, String gauntlet, String greaterRift})>{
        '2026-08': (
          timedKey: 'CgkIhuXGvNocEAIQAA',
          gauntlet: 'CgkIhuXGvNocEAIQAQ',
          greaterRift: 'CgkIhuXGvNocEAIQAw',
        ),
        // Reuse Aug KEY/Gauntlet until Console creates distinct Sep KEY/Gauntlet
        // boards. GR uses the Sep Console board (publish via Games Publishing).
        '2026-09': (
          timedKey: 'CgkIhuXGvNocEAIQAA',
          gauntlet: 'CgkIhuXGvNocEAIQAQ',
          greaterRift: 'CgkIhuXGvNocEAIQAw',
        ),
        // Reuse Aug KEY/Gauntlet + Sep GR until Console creates distinct Oct boards.
        '2026-10': (
          timedKey: 'CgkIhuXGvNocEAIQAA',
          gauntlet: 'CgkIhuXGvNocEAIQAQ',
          greaterRift: 'CgkIhuXGvNocEAIQAw',
        ),
        // Nov+ reuse the newest wired boards until Console publishes new ids.
        '2026-11': (
          timedKey: 'CgkIhuXGvNocEAIQAA',
          gauntlet: 'CgkIhuXGvNocEAIQAQ',
          greaterRift: 'CgkIhuXGvNocEAIQAw',
        ),
        '2026-12': (
          timedKey: 'CgkIhuXGvNocEAIQAA',
          gauntlet: 'CgkIhuXGvNocEAIQAQ',
          greaterRift: 'CgkIhuXGvNocEAIQAw',
        ),
        // 2027: placeholders until Play Console boards exist. A field that is
        // still `XXXX_…` falls back to the newest live id for that board type,
        // so scores keep landing on the 2026 boards. Replace each placeholder
        // with the Android ID from Console (see docs/PLAY_STORE.md).
        '2027-01': (
          timedKey: 'CgkIhuXGvNocEAIQBQ',
          gauntlet: 'CgkIhuXGvNocEAIQBg',
          greaterRift: 'CgkIhuXGvNocEAIQBw',
        ),
        '2027-02': (
          timedKey: 'XXXX_2027_02_KEY',
          gauntlet: 'XXXX_2027_02_GAUNTLET',
          greaterRift: 'XXXX_2027_02_GR',
        ),
        '2027-03': (
          timedKey: 'XXXX_2027_03_KEY',
          gauntlet: 'XXXX_2027_03_GAUNTLET',
          greaterRift: 'XXXX_2027_03_GR',
        ),
        '2027-04': (
          timedKey: 'XXXX_2027_04_KEY',
          gauntlet: 'XXXX_2027_04_GAUNTLET',
          greaterRift: 'XXXX_2027_04_GR',
        ),
        '2027-05': (
          timedKey: 'XXXX_2027_05_KEY',
          gauntlet: 'XXXX_2027_05_GAUNTLET',
          greaterRift: 'XXXX_2027_05_GR',
        ),
        '2027-06': (
          timedKey: 'XXXX_2027_06_KEY',
          gauntlet: 'XXXX_2027_06_GAUNTLET',
          greaterRift: 'XXXX_2027_06_GR',
        ),
        '2027-07': (
          timedKey: 'XXXX_2027_07_KEY',
          gauntlet: 'XXXX_2027_07_GAUNTLET',
          greaterRift: 'XXXX_2027_07_GR',
        ),
        '2027-08': (
          timedKey: 'XXXX_2027_08_KEY',
          gauntlet: 'XXXX_2027_08_GAUNTLET',
          greaterRift: 'XXXX_2027_08_GR',
        ),
        '2027-09': (
          timedKey: 'XXXX_2027_09_KEY',
          gauntlet: 'XXXX_2027_09_GAUNTLET',
          greaterRift: 'XXXX_2027_09_GR',
        ),
        '2027-10': (
          timedKey: 'XXXX_2027_10_KEY',
          gauntlet: 'XXXX_2027_10_GAUNTLET',
          greaterRift: 'XXXX_2027_10_GR',
        ),
        '2027-11': (
          timedKey: 'XXXX_2027_11_KEY',
          gauntlet: 'XXXX_2027_11_GAUNTLET',
          greaterRift: 'XXXX_2027_11_GR',
        ),
        '2027-12': (
          timedKey: 'XXXX_2027_12_KEY',
          gauntlet: 'XXXX_2027_12_GAUNTLET',
          greaterRift: 'XXXX_2027_12_GR',
        ),
      };

  /// Month keys in [byMonth], newest first (lexicographic `yyyy-MM`).
  static List<String> get _monthsNewestFirst =>
      byMonth.keys.toList()..sort((a, b) => b.compareTo(a));

  /// [pick] from [monthKey]'s row when live, else the newest live value of the
  /// same board type (soft-fail guard for missing or placeholder rows).
  static String _idFor(
    String monthKey,
    String Function(({String timedKey, String gauntlet, String greaterRift}))
        pick,
  ) {
    final direct = byMonth[monthKey];
    if (direct != null && isLiveBoardId(pick(direct))) return pick(direct);
    for (final key in _monthsNewestFirst) {
      final id = pick(byMonth[key]!);
      if (isLiveBoardId(id)) return id;
    }
    return '';
  }

  /// True when [monthKey]'s row has its own live KEY and Gauntlet ids.
  static bool _hasOwnLiveRow(String monthKey) {
    final row = byMonth[monthKey];
    return row != null &&
        isLiveBoardId(row.timedKey) &&
        isLiveBoardId(row.gauntlet);
  }

  /// True when [monthKey] has no live row of its own and scores reuse the
  /// newest live boards.
  static bool usesFallbackMonth(String monthKey) {
    if (_hasOwnLiveRow(monthKey)) return false;
    return hasBoards(monthKey);
  }

  /// Soft honesty when this month reuses another month's Play board.
  static String? reusedBoardNotice(String monthKey) {
    if (_hasOwnLiveRow(monthKey)) {
      if (monthKey == '2026-09' || monthKey == '2026-10') {
        return 'This month shares KEY and Gauntlet boards with an earlier month.';
      }
      return null;
    }
    if (usesFallbackMonth(monthKey)) {
      return 'This month uses the latest Play boards until new ones are linked.';
    }
    return null;
  }

  /// Player-facing honesty when boards cannot open a real Play leaderboard.
  static const String boardsNeedPlayMessage =
      'Boards need a Play install + sign-in';

  /// Play can run, but this calendar month has no Console board ids yet.
  static const String monthBoardsPendingMessage =
      "This month's KEY, Gauntlet, and Ranked GR boards are not on Play yet.";

  /// Why RANKS cannot show the season lists. Party power is separate.
  static String unavailableMessage({
    required bool playGamesSupported,
    required String monthKey,
  }) {
    if (!playGamesSupported || hasBoards(monthKey)) {
      return boardsNeedPlayMessage;
    }
    return monthBoardsPendingMessage;
  }

  static String timedKeyId(String monthKey) =>
      _idFor(monthKey, (r) => r.timedKey);

  static String gauntletId(String monthKey) =>
      _idFor(monthKey, (r) => r.gauntlet);

  static String greaterRiftId(String monthKey) =>
      _idFor(monthKey, (r) => r.greaterRift);

  /// True when [id] is a real Console board id (not empty / placeholder).
  static bool isLiveBoardId(String id) {
    if (id.isEmpty) return false;
    if (id.contains('XXXX') || id.contains('YYYY')) return false;
    return true;
  }

  static bool hasBoards(String monthKey) =>
      isLiveBoardId(timedKeyId(monthKey)) && isLiveBoardId(gauntletId(monthKey));

  static bool hasGreaterRiftBoard(String monthKey) =>
      isLiveBoardId(greaterRiftId(monthKey));

  /// All-time party power. Not a monthly board.
  static const String partyPowerId = 'CgkIhuXGvNocEAIQBA';

  static bool get hasPartyPowerBoard => isLiveBoardId(partyPowerId);

  /// Live KEY / Gauntlet board chrome is meaningful only when Play Games can
  /// run and Console IDs are wired for [monthKey].
  ///
  /// Sideload / web / missing IDs → false (UI should show honesty, not dead
  /// board buttons). Sign-in is a separate gate for opening boards.
  static bool boardsAvailable(
    String monthKey, {
    required bool playGamesSupported,
  }) =>
      playGamesSupported && hasBoards(monthKey);
}
