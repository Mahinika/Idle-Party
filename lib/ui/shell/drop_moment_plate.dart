import 'package:flutter/material.dart';

import '../../core/drop_moment.dart';
import '../../models/loot.dart';
import '../game_theme.dart';

/// Keys for tests.
abstract final class DropMomentKeys {
  static const plate = ValueKey('drop-moment-plate');
  static const edge = ValueKey('drop-moment-edge');
}

/// Big pixel plate for an epic or legendary find: rarity word on top, item
/// name under it, and a soft coloured light along the screen edge that fades
/// out. Never takes taps. With [reducedVfx] the edge light is left out and the
/// plate just fades.
class DropMomentPlate extends StatelessWidget {
  const DropMomentPlate({
    super.key,
    required this.moment,
    required this.progress,
    this.reducedVfx = false,
    this.alignment = const Alignment(0, -0.5),
  });

  final DropMoment moment;

  /// 1 when the plate appears, 0 when it is gone.
  final double progress;
  final bool reducedVfx;
  final Alignment alignment;

  static Color colorFor(LootRarity rarity) =>
      rarity == LootRarity.legendary
          ? GameTheme.rarityLegendary
          : GameTheme.lootGlowEpic;

  /// Scale 0.85 → 1 over the first 0.4 s (of [DropMoment.life]).
  static double popScale(DropMoment moment, double progress) {
    final age = (1 - progress) * moment.life;
    final t = (age / 0.4).clamp(0.0, 1.0);
    return 0.85 + 0.15 * Curves.easeOutBack.transform(t);
  }

  /// Fades out over the last 0.5 s.
  static double opacity(DropMoment moment, double progress) {
    final left = progress * moment.life;
    return (left / 0.5).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final color = colorFor(moment.rarity);
    final fade = opacity(moment, progress);
    final scale = reducedVfx ? 1.0 : popScale(moment, progress);
    final legendary = moment.rarity == LootRarity.legendary;
    return IgnorePointer(
      child: Semantics(
        liveRegion: true,
        label: '${moment.headline} ${moment.name}',
        child: ExcludeSemantics(
          child: Opacity(
            opacity: fade,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (!reducedVfx)
                  DecoratedBox(
                    key: DropMomentKeys.edge,
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        radius: 1.1,
                        colors: [
                          color.withValues(alpha: 0),
                          color.withValues(alpha: legendary ? 0.34 : 0.22),
                        ],
                        stops: const [0.62, 1],
                      ),
                    ),
                  ),
                Align(
                  alignment: alignment,
                  child: Transform.scale(
                    scale: scale,
                    child: Container(
                      key: DropMomentKeys.plate,
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width - 32,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: GameTheme.stoneDeep.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: color, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: color.withValues(alpha: 0.45),
                            blurRadius: 18,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            moment.headline,
                            textAlign: TextAlign.center,
                            style: GameTheme.pixel(
                              size: GameTheme.hudPixelComfort,
                              color: color,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            moment.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: GameTheme.readable(
                              color: GameTheme.parchment,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
