import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/ad_load_timeout.dart';

void main() {
  test('a late load after the timeout is discarded, not delivered', () {
    final delivered = <String>[];
    final discarded = <String>[];
    settleTimedLoad<String>(
      timedOut: true,
      value: 'late-ad',
      deliver: delivered.add,
      discard: discarded.add,
    );
    expect(delivered, isEmpty);
    expect(discarded, ['late-ad']);
  });

  test('a load that arrives in time is delivered', () {
    final delivered = <String>[];
    final discarded = <String>[];
    settleTimedLoad<String>(
      timedOut: false,
      value: 'ready-ad',
      deliver: delivered.add,
      discard: discarded.add,
    );
    expect(delivered, ['ready-ad']);
    expect(discarded, isEmpty);
  });
}
