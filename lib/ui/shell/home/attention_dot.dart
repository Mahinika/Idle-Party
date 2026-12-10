import 'package:flutter/material.dart';

import '../../game_theme.dart';

/// The red "something is waiting" dot on a nav tab or rail button.
/// 10 dp with a dark rim, so it stands out on any icon (it was 7 dp).
class AttentionDot extends StatelessWidget {
  const AttentionDot({super.key});

  static const double size = 10;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: GameTheme.hudHpDamage,
        shape: BoxShape.circle,
        border: Border.all(color: GameTheme.ink),
      ),
    );
  }
}

/// Gold "NEW!" flag for a tab the player has not opened since it unlocked.
class NewTabFlag extends StatelessWidget {
  const NewTabFlag({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
        decoration: BoxDecoration(
          color: GameTheme.torchHot,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: GameTheme.ink),
        ),
        child: Text(
          'NEW!',
          maxLines: 1,
          softWrap: false,
          style: GameTheme.pixel(
            size: GameTheme.hudPixel,
            color: GameTheme.ink,
          ).copyWith(height: 1.0),
        ),
      ),
    );
  }
}
