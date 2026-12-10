import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/rank_change.dart';
import '../game_icon.dart';
import '../game_theme.dart';

/// Keys for tests.
abstract final class RankChangeStripKeys {
  static const strip = ValueKey('rank-change-strip');
}

/// One line after launch when a Play board rank moved since last time:
/// `Up 3 places on PARTY` · `Now #12`, or `2 players passed you on KEY`.
///
/// Starts [RankChange.checkOnce] (once per app process). Paints nothing until
/// a rank moved. Tap opens RANKS; tap or 12 seconds hides it for the rest of
/// the session.
class RankChangeStrip extends StatefulWidget {
  const RankChangeStrip({
    super.key,
    required this.monthKey,
    this.compact = false,
    this.onOpen,
  });

  final String monthKey;
  final bool compact;

  /// Tap opens the RANKS sheet. Without it a tap only hides the line.
  final VoidCallback? onOpen;

  @override
  State<RankChangeStrip> createState() => _RankChangeStripState();
}

class _RankChangeStripState extends State<RankChangeStrip> {
  @override
  void initState() {
    super.initState();
    if (!RankChange.checked) {
      unawaited(RankChange.checkOnce(monthKey: widget.monthKey));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<RankChangeLine?>(
      valueListenable: RankChange.line,
      builder: (context, line, _) {
        if (line == null) return const SizedBox.shrink();
        final color = line.up ? GameTheme.tooltipGold : GameTheme.parchment;
        return Semantics(
          key: RankChangeStripKeys.strip,
          container: true,
          button: true,
          label: '${line.title}. ${line.rankLine}. ${widget.onOpen == null ? 'Tap to hide.' : 'Tap to see ranks.'}',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              RankChange.tapped();
              widget.onOpen?.call();
            },
            child: Container(
              margin: EdgeInsets.fromLTRB(8, widget.compact ? 2 : 4, 8, 0),
              padding: EdgeInsets.fromLTRB(6, widget.compact ? 2 : 3, 10, 3),
              decoration: BoxDecoration(
                color: GameTheme.hudWell,
                borderRadius: BorderRadius.circular(GameTheme.radiusPill),
                border: Border.all(color: color, width: 1.5),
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
                      style: GameTheme.hint(color: color),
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
            ),
          ),
        );
      },
    );
  }
}
