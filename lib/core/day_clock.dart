import '../models/roi2_persist.dart';

/// Local-midnight day keys, with a one-time UTC migration and a time-zone
/// guard that honours a zone change at most once per day.
abstract final class DayClock {
  /// Test seam. Null uses the device zone. Does not change wall-clock time.
  static int? debugOffsetMinutes;

  static int offsetMinutes() =>
      debugOffsetMinutes ?? DateTime.now().timeZoneOffset.inMinutes;

  static String ymd(DateTime instant, int offsetMinutes) {
    final shifted = instant.toUtc().add(Duration(minutes: offsetMinutes));
    final y = shifted.year.toString().padLeft(4, '0');
    final m = shifted.month.toString().padLeft(2, '0');
    final d = shifted.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static int nextMidnightUtcMs(DateTime instant, int offsetMinutes) {
    final shifted = instant.toUtc().add(Duration(minutes: offsetMinutes));
    final next = DateTime.utc(
      shifted.year,
      shifted.month,
      shifted.day,
    ).add(const Duration(days: 1));
    return next.millisecondsSinceEpoch - offsetMinutes * 60000;
  }

  /// Day key daily refills compare against.
  static String effective(Roi2Persist roi, DateTime now) {
    final utc = now.toUtc();
    final offset = offsetMinutes();
    final local = ymd(utc, offset);
    final nowMs = utc.millisecondsSinceEpoch;
    if (roi.dailyRefillHoldUntilMs > 0 &&
        nowMs < roi.dailyRefillHoldUntilMs &&
        roi.tzPinnedDay.isNotEmpty) {
      return roi.tzPinnedDay;
    }
    if (roi.clockJumpSuppressDay.isNotEmpty &&
        roi.clockJumpSuppressDay == local &&
        roi.tzPinnedDay.isNotEmpty) {
      return roi.tzPinnedDay;
    }
    if (roi.tzOffsetMinutes != Roi2Persist.unsetOffset &&
        roi.tzOffsetMinutes != offset) {
      final oldDay = ymd(utc, roi.tzOffsetMinutes);
      if (roi.tzHonoredDay.isNotEmpty &&
          (roi.tzHonoredDay == oldDay || roi.tzHonoredDay == local) &&
          roi.tzPinnedDay.isNotEmpty) {
        return roi.tzPinnedDay;
      }
    }
    return local;
  }

  /// Records a time-zone change. A second change on the same day keeps the
  /// day key from the first change.
  static Roi2Persist noteZone(Roi2Persist roi, DateTime now) {
    final offset = offsetMinutes();
    final utc = now.toUtc();
    final local = ymd(utc, offset);
    if (roi.tzOffsetMinutes == Roi2Persist.unsetOffset ||
        roi.tzOffsetMinutes == offset) {
      return roi.copyWith(tzOffsetMinutes: offset);
    }
    final oldDay = ymd(utc, roi.tzOffsetMinutes);
    if (roi.tzHonoredDay == oldDay || roi.tzHonoredDay == local) {
      return roi.copyWith(
        tzOffsetMinutes: offset,
        tzPinnedDay: roi.tzPinnedDay.isEmpty ? oldDay : roi.tzPinnedDay,
      );
    }
    return roi.copyWith(
      tzOffsetMinutes: offset,
      tzHonoredDay: local,
      tzPinnedDay: local,
    );
  }

  static int laterMs(int a, int b) => a > b ? a : b;

  /// True when a daily counter stamped [storedKey] should refill on
  /// [todayKey]: the new day is strictly later. An empty or unreadable
  /// stored key is the first day. A clock set back reads as the same day,
  /// so it does not refill anything.
  static bool isLaterDay(String storedKey, String todayKey) {
    final from = _parseKey(storedKey);
    if (from == null) return true;
    final to = _parseKey(todayKey);
    if (to == null) return false;
    return to.isAfter(from);
  }

  /// The day key a daily counter keeps after a claim on [todayKey]. A
  /// stored day ahead of the clock stays, so setting the clock back and
  /// forward again does not look like a new day.
  static String laterDayKey(String storedKey, String todayKey) =>
      isLaterDay(storedKey, todayKey) ? todayKey : storedKey;

  static DateTime? _parseKey(String key) {
    if (key.isEmpty) return null;
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    return DateTime.utc(y, m, d);
  }
}
