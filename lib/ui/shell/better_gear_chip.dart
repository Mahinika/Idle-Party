import 'package:flutter/material.dart';

import '../../core/game_director.dart';
import '../../core/menu_alerts.dart';
import '../game_theme.dart';

/// One tap on the fight screen: wear every better bag piece. The bag was the
/// only place for this, so gear felt like a chore.
class BetterGearChip extends StatelessWidget {
  const BetterGearChip({super.key, required this.director});

  final GameDirector director;

  static const Key chipKey = ValueKey('better-gear-chip');

  /// "▲ EQUIP BEST 3".
  static String label(int upgrades) => '▲ EQUIP BEST $upgrades';

  @override
  Widget build(BuildContext context) {
    final upgrades = MenuAlerts.bagUpgradeCount(director.state);
    if (upgrades <= 0) return const SizedBox.shrink();
    return Semantics(
      button: true,
      label: upgrades == 1
          ? 'Equip the better item from your bag'
          : 'Equip the $upgrades better items from your bag',
      child: GestureDetector(
        key: chipKey,
        behavior: HitTestBehavior.opaque,
        onTap: director.autoEquipBetterGear,
        child: Padding(
          // Larger tap area than the drawn chip (48 dp tall).
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: GameTheme.mossChip,
              border: Border.all(color: GameTheme.clear, width: 2),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              label(upgrades),
              style: GameTheme.readable(color: GameTheme.clear),
            ),
          ),
        ),
      ),
    );
  }
}
