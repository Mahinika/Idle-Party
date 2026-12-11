import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/game_director.dart';
import '../../core/power_pulse.dart';
import '../game_icon.dart';
import '../game_theme.dart';

/// Keys for tests.
abstract final class PowerPulseKeys {
  static const strip = ValueKey('power-pulse-strip');
}

/// "STRONGER +86" for a few seconds after the party's power goes up: a new
/// item, a level, a TRAIN buy. Gains within the window add together. Paints
/// nothing otherwise, and never when power only drops.
class PowerPulseStrip extends StatefulWidget {
  const PowerPulseStrip({
    super.key,
    required this.director,
    this.compact = false,
    this.visibleFor = const Duration(seconds: 4),
  });

  final GameDirector director;
  final bool compact;
  final Duration visibleFor;

  @override
  State<PowerPulseStrip> createState() => _PowerPulseStripState();
}

class _PowerPulseStripState extends State<PowerPulseStrip> {
  late int _last;
  int _gain = 0;
  int _total = 0;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    _last = _total = PowerPulse.strength(widget.director.state);
    widget.director.addListener(_onDirector);
  }

  @override
  void dispose() {
    widget.director.removeListener(_onDirector);
    _hide?.cancel();
    super.dispose();
  }

  void _onDirector() {
    final now = PowerPulse.strength(widget.director.state);
    final before = _last;
    _last = now;
    if (!PowerPulse.worthShowing(before, now)) return;
    _gain = (_hide?.isActive ?? false) ? _gain + (now - before) : now - before;
    _total = now;
    _hide?.cancel();
    _hide = Timer(widget.visibleFor, () {
      if (mounted) setState(() => _gain = 0);
    });
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (_gain <= 0) return const SizedBox.shrink();
    final fightCalm =
        widget.compact && widget.director.state.inDungeon;
    return Semantics(
      key: PowerPulseKeys.strip,
      container: true,
      liveRegion: true,
      label: 'Stronger. Power plus $_gain, now $_total.',
      excludeSemantics: true,
      child: IgnorePointer(
        child: Container(
          margin: EdgeInsets.fromLTRB(8, widget.compact ? 2 : 4, 8, 0),
          padding: EdgeInsets.fromLTRB(6, widget.compact ? 2 : 3, 10, 3),
          decoration: BoxDecoration(
            color: GameTheme.hudWell.withValues(alpha: fightCalm ? 0.92 : 1),
            borderRadius: BorderRadius.circular(GameTheme.radiusPill),
            border: Border.all(
              color: fightCalm
                  ? GameTheme.borderLit.withValues(alpha: 0.45)
                  : GameTheme.tooltipGold,
              width: fightCalm ? 1 : 1.5,
            ),
          ),
          child: Row(
            children: [
              GameIcon.asset(UiIcon.ascend, size: fightCalm ? 14 : 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'STRONGER +$_gain',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: GameTheme.hint(
                    color: fightCalm ? GameTheme.parchment : GameTheme.tooltipGold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'POWER $_total',
                maxLines: 1,
                softWrap: false,
                style: GameTheme.hint(color: GameTheme.parchmentDim),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
