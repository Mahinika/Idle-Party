import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/app_analytics.dart';
import 'package:idle_party/core/local_reminders.dart';

void main() {
  test('every ping id has its own analytics kind', () {
    final ids = <int>[
      LocalPing.goldId,
      LocalPing.morningId,
      LocalPing.petId,
      LocalPing.eveningId,
      ChestTray.id,
      LocalPing.capId,
      LocalPing.debugId,
      LocalPing.lapse3Id,
      LocalPing.lapse7Id,
      LocalPing.liveEventId,
      LocalPing.day1Id,
    ];
    final kinds = ids.map(LocalPing.kindFor).toList();
    expect(kinds.toSet(), hasLength(ids.length));
    expect(kinds, isNot(contains('unknown')));
    expect(LocalPing.kindFor(null), 'unknown');
    expect(LocalPing.kindFor(99), 'unknown');
    expect(LocalPing.kindFor(LocalPing.morningId), 'morning');
    expect(LocalPing.kindFor(LocalPing.eveningId), 'evening');
  });

  test('notify_open keeps channel and adds kind and cold start', () async {
    final hits = <(String, Map<String, Object>?)>[];
    AppAnalytics.debugSink = (name, params) => hits.add((name, params));
    try {
      await AppAnalytics.notifyOpen(channel: 'away_ping');
      await AppAnalytics.notifyOpen(
        channel: 'away_ping',
        kind: 'morning',
        coldStart: true,
      );
      expect(hits.map((h) => h.$1), ['notify_open', 'notify_open']);
      expect(hits[0].$2, containsPair('channel', 'away_ping'));
      expect(hits[0].$2, containsPair('cold_start', 0));
      expect(hits[0].$2!.containsKey('kind'), isFalse);
      expect(hits[1].$2, containsPair('kind', 'morning'));
      expect(hits[1].$2, containsPair('cold_start', 1));
    } finally {
      AppAnalytics.debugSink = null;
    }
  });
}
