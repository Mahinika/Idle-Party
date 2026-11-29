import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/ad_boost.dart';
import 'package:idle_party/core/day_clock.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/scroll_well.dart';
import 'package:idle_party/core/wisp_gift.dart';
import 'package:idle_party/models/roi2_persist.dart';

void main() {
  tearDown(() {
    DayClock.debugOffsetMinutes = null;
  });

  test('extra ticket, well, WISP, and CAMP share the pinned local day key', () {
    DayClock.debugOffsetMinutes = 0;
    final now = DateTime.utc(2026, 11, 29, 15);
    const pinned = '2026-11-28';
    final holdUntil = now.millisecondsSinceEpoch + 60 * 60 * 1000;
    var state = GameLogic.createInitialState(now: now);
    state = state.copyWith(
      metaDepth: state.metaDepth.copyWith(
        roi2: state.metaDepth.roi2.copyWith(
          tzPinnedDay: pinned,
          dailyRefillHoldUntilMs: holdUntil,
        ),
      ),
    );

    final key = AdBoost.utcDayKey(now, state.metaDepth.roi2);
    expect(key, pinned);
    expect(WispGift.utcDayKey(now, state.metaDepth.roi2), key);
    expect(
      DayClock.effective(state.metaDepth.roi2, now),
      key,
    );

    final rolledWell = ScrollWell.rollDay(state.metaDepth, now: now);
    expect(rolledWell.scrollWellUtcDay, key);
    expect(ScrollWell.extraAdsToday(rolledWell, now: now), 0);

    // Stale extra-ad counter from a different day is ignored.
    final stale = rolledWell.copyWith(
      extraTicketAdsUtc: '2026-11-29',
      extraTicketAdsToday: 3,
    );
    expect(ScrollWell.extraAdsToday(stale, now: now), 0);

    // Same counter on the pinned key still counts.
    final sameDay = rolledWell.copyWith(
      extraTicketAdsUtc: pinned,
      extraTicketAdsToday: 3,
    );
    expect(ScrollWell.extraAdsToday(sameDay, now: now), 3);

    final rolledWisp = WispGift.rollDaily(state.metaDepth, now: now);
    expect(rolledWisp.wispGiftUtcDay, key);

    expect(GameLogic.campAdClaimsToday(state, now: now), 0);
  });
}
