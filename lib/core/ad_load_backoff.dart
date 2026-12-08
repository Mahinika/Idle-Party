/// Pause between background rewarded-ad load attempts after failures.
///
/// A device with no ad fill used to retry on every offer, tap and dismiss,
/// so one player could log hundreds of `rewarded_load_fail` events. A tap
/// still loads once; only background preloads wait. Free of the Mobile Ads
/// SDK so tests can cover it.
class AdLoadBackoff {
  AdLoadBackoff({
    this.base = const Duration(seconds: 30),
    this.max = const Duration(minutes: 10),
  });

  final Duration base;
  final Duration max;

  int _fails = 0;
  DateTime? _lastFailAt;

  int get consecutiveFails => _fails;

  /// How long to wait after the latest failure. Zero with no failures.
  Duration get currentDelay {
    if (_fails == 0) return Duration.zero;
    var ms = base.inMilliseconds;
    for (var i = 1; i < _fails && ms < max.inMilliseconds; i++) {
      ms *= 2;
    }
    final capped = ms > max.inMilliseconds ? max.inMilliseconds : ms;
    return Duration(milliseconds: capped);
  }

  /// True when a background preload may start at [now].
  bool allows(DateTime now) {
    final at = _lastFailAt;
    if (at == null) return true;
    return now.difference(at) >= currentDelay;
  }

  void recordFailure(DateTime now) {
    _fails++;
    _lastFailAt = now;
  }

  void recordSuccess() {
    _fails = 0;
    _lastFailAt = null;
  }
}
