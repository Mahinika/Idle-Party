import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/ad_load_backoff.dart';
import 'package:idle_party/core/app_analytics.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 8, 12);

  test('allows a load before any failure', () {
    final b = AdLoadBackoff();
    expect(b.allows(t0), isTrue);
    expect(b.currentDelay, Duration.zero);
  });

  test('waits 30 s after the first failure, then doubles', () {
    final b = AdLoadBackoff()..recordFailure(t0);
    expect(b.allows(t0.add(const Duration(seconds: 29))), isFalse);
    expect(b.allows(t0.add(const Duration(seconds: 30))), isTrue);
    b.recordFailure(t0);
    expect(b.currentDelay, const Duration(seconds: 60));
    b.recordFailure(t0);
    expect(b.currentDelay, const Duration(seconds: 120));
  });

  test('caps at ten minutes', () {
    final b = AdLoadBackoff();
    for (var i = 0; i < 20; i++) {
      b.recordFailure(t0);
    }
    expect(b.currentDelay, const Duration(minutes: 10));
  });

  test('a success clears the wait', () {
    final b = AdLoadBackoff()
      ..recordFailure(t0)
      ..recordFailure(t0)
      ..recordSuccess();
    expect(b.consecutiveFails, 0);
    expect(b.allows(t0), isTrue);
  });

  test('load-fail event carries the AdMob code only when given', () async {
    final seen = <Map<String, Object?>>[];
    AppAnalytics.debugSink = (name, params) => seen.add({...?params});
    addTearDown(() => AppAnalytics.debugSink = null);
    await AppAnalytics.rewardedLoadFail('powerups', reason: 'load', code: 3);
    await AppAnalytics.rewardedLoadFail('powerups', reason: 'show');
    expect(seen[0]['code'], 3);
    expect(seen[1].containsKey('code'), isFalse);
  });
}
