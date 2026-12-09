import 'remote_tune.dart';

/// Remote Config live event. Shipped off: empty id, multiplier 1, no window.
abstract final class LiveEvent {
  /// Gold multiplier for the active window. 1 when no event is on.
  static double goldMul(DateTime now) {
    if (!RemoteTune.liveEventActive(now.toUtc())) return 1;
    return RemoteTune.liveEventMultiplier;
  }

  static int scaleGold(int gold, DateTime now) {
    if (gold <= 0) return gold;
    final mul = goldMul(now);
    if (mul == 1) return gold;
    final scaled = (gold * mul).round();
    return scaled < 0 ? 0 : scaled;
  }

  /// Hub banner while the window is open. Null when no event is on.
  static LiveEventBanner? banner(DateTime now) {
    if (!RemoteTune.liveEventActive(now.toUtc())) return null;
    final window = RemoteTune.liveEventWindow!;
    return LiveEventBanner(
      name: displayName,
      mulLabel: mulLabel(RemoteTune.liveEventMultiplier),
      endsAt: window.end,
      endsLine: endsLine(window.end, now),
    );
  }

  /// Published `live_event_name`, else the id as words: `winter_gold` →
  /// `WINTER GOLD`.
  static String get displayName {
    final name = RemoteTune.liveEventName;
    if (name.isNotEmpty) return name;
    return RemoteTune.liveEventId
        .split(RegExp(r'[_\-\s]+'))
        .where((w) => w.isNotEmpty)
        .join(' ')
        .toUpperCase();
  }

  /// `x2`, `x1.5`. At most one decimal.
  static String mulLabel(double mul) {
    final tenths = (mul * 10).round();
    if (tenths % 10 == 0) return 'x${tenths ~/ 10}';
    return 'x${(tenths / 10).toStringAsFixed(1)}';
  }

  /// Countdown that needs no locale: `Ends in 2d 5h`, `Ends in 3h 20m`,
  /// `Ends in 12m`, `Ends in under a minute`.
  static String endsLine(DateTime end, DateTime now) {
    final left = end.toUtc().difference(now.toUtc());
    if (left.inMinutes < 1) return 'Ends in under a minute';
    final days = left.inDays;
    final hours = left.inHours % 24;
    final minutes = left.inMinutes % 60;
    if (days > 0) {
      return hours > 0 ? 'Ends in ${days}d ${hours}h' : 'Ends in ${days}d';
    }
    if (left.inHours > 0) {
      return minutes > 0
          ? 'Ends in ${left.inHours}h ${minutes}m'
          : 'Ends in ${left.inHours}h';
    }
    return 'Ends in ${minutes}m';
  }

  /// Start of a published window that has not opened yet. Null otherwise.
  static DateTime? upcomingStart(DateTime now) {
    final window = RemoteTune.liveEventWindow;
    if (window == null) return null;
    if (!window.start.isAfter(now.toUtc())) return null;
    return window.start;
  }

  /// End of the published window, or null when no event is published.
  static DateTime? windowEnd() => RemoteTune.liveEventWindow?.end;

  /// Away ping copy when the window opens.
  static String startPingBody() =>
      '$displayName is on: ${mulLabel(RemoteTune.liveEventMultiplier)} gold '
      'for a limited time.';
}

/// What the hub shows while an event is live.
class LiveEventBanner {
  const LiveEventBanner({
    required this.name,
    required this.mulLabel,
    required this.endsAt,
    required this.endsLine,
  });

  final String name;
  final String mulLabel;
  final DateTime endsAt;
  final String endsLine;
}
