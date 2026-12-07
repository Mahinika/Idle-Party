import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';

/// Regression tests for the 2026-12-07 code review.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a reward that lands during the away credit is kept (review #3)',
    () async {
      final seed = GameLogic.enterDungeon(
        GameLogic.createInitialState(now: DateTime.utc(2026, 12, 7)),
        dungeonId: 'sandy',
      );
      final storage = InMemoryGameStorage(seed);
      final director = GameDirector(
        storage,
        initialState: seed,
        enableSpatialLoop: false,
      );
      director.debugHoldSave(seed);
      await director.setAppPaused(true);
      director.debugStampAway(lastUpdatedAgo: const Duration(minutes: 10));
      final frozen = director.state;

      final gate = Completer<void>();
      director.debugAwayCreditPause = gate.future;
      await director.setAppPaused(false);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // The rewarded ad pays while the credit is still waiting.
      final ticketsBefore = director.state.metaDepth.adTickets;
      director.grantPowerupHour();
      final ticketsAfter = director.state.metaDepth.adTickets;
      expect(ticketsAfter, greaterThan(ticketsBefore));

      gate.complete();
      final deadline = DateTime.now().add(const Duration(seconds: 45));
      while (DateTime.now().isBefore(deadline) &&
          director.state.offlineSecondsRecovered ==
              frozen.offlineSecondsRecovered) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }

      // The time away was still credited…
      expect(
        director.state.offlineSecondsRecovered,
        greaterThan(frozen.offlineSecondsRecovered),
      );
      // …and the reward was not overwritten by the credited copy.
      expect(director.state.metaDepth.adTickets, ticketsAfter);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
