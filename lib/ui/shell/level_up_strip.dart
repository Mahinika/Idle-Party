import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/game_director.dart';
import '../game_theme.dart';
import '../idle_palette.dart';

/// Keys for tests.
abstract final class LevelUpKeys {
  static const strip = ValueKey('level-up-strip');
}

/// Short fanfare when a hero goes up a level: a "LEVEL UP!" banner with a
/// gold flash that fades out. Battery saver keeps the banner but drops the
/// flash. Paints nothing otherwise, and never when levels only drop (new run).
class LevelUpStrip extends StatefulWidget {
  const LevelUpStrip({
    super.key,
    required this.director,
    this.compact = false,
    this.visibleFor = const Duration(milliseconds: 2500),
  });

  final GameDirector director;
  final bool compact;
  final Duration visibleFor;

  @override
  State<LevelUpStrip> createState() => _LevelUpStripState();
}

class _LevelUpStripState extends State<LevelUpStrip> {
  late int _last;
  int _hit = 0;
  int _top = 0;
  bool _show = false;
  Timer? _hide;

  static int _sum(GameDirector d) =>
      d.state.heroes.fold<int>(0, (a, h) => a + h.level);

  static int _max(GameDirector d) =>
      d.state.heroes.fold<int>(0, (a, h) => h.level > a ? h.level : a);

  @override
  void initState() {
    super.initState();
    _last = _sum(widget.director);
    widget.director.addListener(_onDirector);
  }

  @override
  void dispose() {
    widget.director.removeListener(_onDirector);
    _hide?.cancel();
    super.dispose();
  }

  void _onDirector() {
    final now = _sum(widget.director);
    final before = _last;
    _last = now;
    if (now <= before) return;
    _top = _max(widget.director);
    _hit++;
    _hide?.cancel();
    _hide = Timer(widget.visibleFor, () {
      if (mounted) setState(() => _show = false);
    });
    if (mounted) setState(() => _show = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_show) return const SizedBox.shrink();
    final calm = widget.director.state.metaDepth.roi2.batterySaver;
    final banner = Semantics(
      key: LevelUpKeys.strip,
      container: true,
      liveRegion: true,
      label: 'Level up. Highest hero level $_top.',
      excludeSemantics: true,
      child: IgnorePointer(
        child: _body(calm ? 0 : 1),
      ),
    );
    if (calm) return banner;
    return TweenAnimationBuilder<double>(
      key: ValueKey(_hit),
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 600),
      builder: (_, flash, _) => IgnorePointer(child: _body(flash)),
    );
  }

  Widget _body(double flash) {
    final fightCalm =
        widget.compact && widget.director.state.inDungeon;
    final flashMix = fightCalm ? flash * 0.35 : flash * 0.8;
    final fill = Color.lerp(GameTheme.hudWell, IdlePalette.gold, flashMix)!;
    return Container(
      margin: EdgeInsets.fromLTRB(8, widget.compact ? 2 : 4, 8, 0),
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: widget.compact ? 2 : 3),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(GameTheme.radiusPill),
        border: Border.all(
          color: fightCalm
              ? GameTheme.borderLit.withValues(alpha: 0.45)
              : IdlePalette.glow,
          width: fightCalm ? 1 : 1.5,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'LEVEL UP!',
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: GameTheme.hint(
                color: fightCalm ? GameTheme.parchment : IdlePalette.glow,
              ),
            ),
          ),
          Text(
            'LV $_top',
            maxLines: 1,
            softWrap: false,
            style: GameTheme.hint(color: GameTheme.parchmentDim),
          ),
        ],
      ),
    );
  }
}
