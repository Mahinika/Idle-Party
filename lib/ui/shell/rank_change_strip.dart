import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/game_director.dart';
import '../../core/rank_change.dart';
import '../game_icon.dart';
import '../game_theme.dart';
import '../idle_palette.dart';

/// Keys for tests.
abstract final class RankChangeStripKeys {
  static const strip = ValueKey('rank-change-strip');
}

/// One line after launch when a Play board rank moved since last time:
/// `Up 3 places on PARTY` · `Now #12`, or `2 players passed you on KEY`.
///
/// Climbs get a short gold flash like [LevelUpStrip]. Battery saver keeps the
/// line but skips the flash. Drops keep the calm hud strip only.
///
/// Starts [RankChange.checkOnce] (once per app process). Paints nothing until
/// a rank moved. Tap opens RANKS; tap or 12 seconds hides it for the rest of
/// the session.
class RankChangeStrip extends StatefulWidget {
  const RankChangeStrip({
    super.key,
    required this.director,
    required this.monthKey,
    this.compact = false,
    this.onOpen,
  });

  final GameDirector director;
  final String monthKey;
  final bool compact;

  /// Tap opens the RANKS sheet. Without it a tap only hides the line.
  final VoidCallback? onOpen;

  @override
  State<RankChangeStrip> createState() => _RankChangeStripState();
}

class _RankChangeStripState extends State<RankChangeStrip> {
  int _fanfareHit = 0;

  @override
  void initState() {
    super.initState();
    if (!RankChange.checked) {
      unawaited(RankChange.checkOnce(monthKey: widget.monthKey));
    }
    RankChange.line.addListener(_onLine);
    widget.director.addListener(_onDirector);
    final line = RankChange.line.value;
    if (line != null && line.up) _fanfareHit = 1;
  }

  @override
  void dispose() {
    RankChange.line.removeListener(_onLine);
    widget.director.removeListener(_onDirector);
    super.dispose();
  }

  void _onDirector() {
    if (mounted) setState(() {});
  }

  void _onLine() {
    final line = RankChange.line.value;
    if (line == null || !line.up) return;
    if (mounted) setState(() => _fanfareHit++);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<RankChangeLine?>(
      valueListenable: RankChange.line,
      builder: (context, line, _) {
        if (line == null) return const SizedBox.shrink();
        final calm = widget.director.state.metaDepth.roi2.batterySaver;
        Widget strip(double flash) => Semantics(
          key: RankChangeStripKeys.strip,
          container: true,
          button: true,
          label:
              '${line.title}. ${line.rankLine}. ${widget.onOpen == null ? 'Tap to hide.' : 'Tap to see ranks.'}',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              RankChange.tapped();
              widget.onOpen?.call();
            },
            child: _body(line, flash),
          ),
        );
        if (calm || !line.up) return strip(0);
        return TweenAnimationBuilder<double>(
          key: ValueKey(_fanfareHit),
          tween: Tween(begin: 1, end: 0),
          duration: const Duration(milliseconds: 600),
          builder: (_, flash, _) => strip(flash),
        );
      },
    );
  }

  Widget _body(RankChangeLine line, double flash) {
    final accent = line.up ? GameTheme.tooltipGold : GameTheme.parchment;
    final fill = line.up && flash > 0
        ? Color.lerp(GameTheme.hudWell, IdlePalette.gold, flash * 0.8)!
        : GameTheme.hudWell;
    return Container(
      margin: EdgeInsets.fromLTRB(8, widget.compact ? 2 : 4, 8, 0),
      padding: EdgeInsets.fromLTRB(6, widget.compact ? 2 : 3, 10, 3),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(GameTheme.radiusPill),
        border: Border.all(color: accent, width: 1.5),
      ),
      child: Row(
        children: [
          GameIcon.asset(UiIcon.trophy, size: 16),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              line.title,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: GameTheme.hint(color: accent),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            line.rankLine,
            maxLines: 1,
            softWrap: false,
            style: GameTheme.hint(color: GameTheme.parchmentDim),
          ),
        ],
      ),
    );
  }
}