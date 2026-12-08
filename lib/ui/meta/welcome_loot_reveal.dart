import 'package:flutter/material.dart';

import '../../core/game_audio.dart';
import '../../models/loot.dart';
import '../game_theme.dart';
import '../item_tooltip.dart' show itemRarityColor;

/// B2: Welcome Back rolls the finds out one at a time instead of a sum.
///
/// Rarest first, each in its rarity colour, with the loot sting for that
/// rarity as it lands. [totalFinds] is the full count; the rest is one
/// "+N more" line. Display only: claiming is still the dialog's buttons.
class WelcomeLootReveal extends StatefulWidget {
  const WelcomeLootReveal({
    super.key,
    required this.finds,
    required this.totalFinds,
    this.sound = true,
  });

  final List<EquipmentItem> finds;
  final int totalFinds;

  /// Tests turn the stings off.
  final bool sound;

  static const String header = 'Found while away';

  /// Time between two finds.
  static const Duration step = Duration(milliseconds: 420);

  /// "+3 more" under the rolled finds, or null when all of them rolled.
  static String? moreLine(int shown, int total) {
    final rest = total - shown;
    if (rest <= 0) return null;
    return '+$rest more in the bag';
  }

  @override
  State<WelcomeLootReveal> createState() => _WelcomeLootRevealState();
}

class _WelcomeLootRevealState extends State<WelcomeLootReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _roll;
  int _stung = 0;

  int get _count => widget.finds.length;

  @override
  void initState() {
    super.initState();
    _roll = AnimationController(
      vsync: this,
      // One step per find, plus one so the last row finishes its slide.
      duration: WelcomeLootReveal.step * (_count + 1),
    )..addListener(_sting);
    if (_count > 0) _roll.forward();
  }

  void _sting() {
    if (!widget.sound) return;
    final landed = (_roll.value * (_count + 1)).floor().clamp(0, _count);
    while (_stung < landed) {
      GameAudio.lootRarity(widget.finds[_stung].rarity);
      _stung++;
    }
  }

  @override
  void dispose() {
    _roll.dispose();
    super.dispose();
  }

  Animation<double> _rowCurve(int i) {
    final slots = _count + 1;
    final start = i / slots;
    final end = ((i + 1) / slots).clamp(0.0, 1.0);
    return CurvedAnimation(
      parent: _roll,
      curve: Interval(start, end, curve: Curves.easeOutBack),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_count == 0) return const SizedBox.shrink();
    final more = WelcomeLootReveal.moreLine(_count, widget.totalFinds);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          WelcomeLootReveal.header,
          style: GameTheme.section(color: GameTheme.parchment),
        ),
        const SizedBox(height: 4),
        for (var i = 0; i < _count; i++)
          _FindRow(item: widget.finds[i], progress: _rowCurve(i)),
        if (more != null)
          FadeTransition(
            opacity: CurvedAnimation(
              parent: _roll,
              curve: const Interval(0.85, 1.0),
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                more,
                style: GameTheme.hint(color: GameTheme.parchment),
              ),
            ),
          ),
      ],
    );
  }
}

class _FindRow extends StatelessWidget {
  const _FindRow({required this.item, required this.progress});

  final EquipmentItem item;
  final Animation<double> progress;

  @override
  Widget build(BuildContext context) {
    final color = itemRarityColor(item.rarity);
    return AnimatedBuilder(
      animation: progress,
      builder: (context, child) {
        final t = progress.value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset((1 - t) * 24, 0),
            child: child,
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            Expanded(
              child: Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GameTheme.readable(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
