import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/live_event.dart';
import '../game_icon.dart';
import '../game_theme.dart';

/// Keys for tests.
abstract final class LiveEventStripKeys {
  static const strip = ValueKey('live-event-strip');
}

/// One gold line while a Remote Config live event is on:
/// `WINTER GOLD · x2 GOLD` and `Ends in 3h 20m`.
///
/// Nothing is painted when no event is live. The clock is read from a timer,
/// not from [build], so the strip appears when a window opens and leaves when
/// it closes without the rest of the screen rebuilding.
class LiveEventStrip extends StatefulWidget {
  const LiveEventStrip({
    super.key,
    this.clock,
    this.period = const Duration(seconds: 20),
    this.compact = false,
  });

  final DateTime Function()? clock;
  final Duration period;
  final bool compact;

  @override
  State<LiveEventStrip> createState() => _LiveEventStripState();
}

class _LiveEventStripState extends State<LiveEventStrip> {
  LiveEventBanner? _banner;
  Timer? _timer;

  DateTime _read() => widget.clock?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _banner = LiveEvent.bannerOrTeaser(_read());
    _arm();
  }

  void _arm() {
    _timer?.cancel();
    _timer = Timer.periodic(widget.period, (_) {
      if (!mounted) return;
      final next = LiveEvent.bannerOrTeaser(_read());
      if (_same(next, _banner)) return;
      setState(() => _banner = next);
    });
  }

  static bool _same(LiveEventBanner? a, LiveEventBanner? b) {
    if (a == null || b == null) return a == b;
    return a.name == b.name &&
        a.upcoming == b.upcoming &&
        a.mulLabel == b.mulLabel &&
        a.endsLine == b.endsLine;
  }

  @override
  void didUpdateWidget(covariant LiveEventStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.period != widget.period) _arm();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final banner = _banner;
    if (banner == null) return const SizedBox.shrink();
    final title = '${banner.name} · ${banner.mulLabel} GOLD';
    final accent = banner.upcoming
        ? GameTheme.parchment
        : GameTheme.tooltipGold;
    return Semantics(
      key: LiveEventStripKeys.strip,
      container: true,
      label: '$title. ${banner.endsLine}.',
      excludeSemantics: true,
      child: Container(
        margin: EdgeInsets.fromLTRB(8, widget.compact ? 2 : 4, 8, 0),
        padding: EdgeInsets.fromLTRB(6, widget.compact ? 2 : 3, 10, 3),
        decoration: BoxDecoration(
          color: GameTheme.hudWell,
          borderRadius: BorderRadius.circular(GameTheme.radiusPill),
          border: Border.all(color: accent, width: 1.5),
        ),
        child: Row(
          children: [
            GameIcon.asset(UiIcon.gold, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: GameTheme.hint(color: accent),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              banner.endsLine,
              maxLines: 1,
              softWrap: false,
              style: GameTheme.hint(color: GameTheme.parchmentDim),
            ),
          ],
        ),
      ),
    );
  }
}
