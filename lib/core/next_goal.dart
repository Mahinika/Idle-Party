import 'game_logic.dart';
import 'game_state.dart';
import 'menu_alerts.dart';

/// D1: the next small goal, always on screen, with a meter.
///
/// In the cave the TRAIN segment of the gold dock carries a thin bar that
/// fills as gold comes in toward the next TRAIN buy (the BEST track the
/// TRAIN sheet already marks). The next floor ("N to the door") and the
/// next boss ("Boss on floor N") already have their own lines. Read only.
abstract final class NextGoal {
  /// Track TRAIN marks BEST, the one the meter fills toward.
  static PartyUpgradeType trainTrack(GameState s) =>
      PartyUpgradeType.values[GameLogic.recommendedForgeUpgrade(s)];

  static int trainCost(GameState s) =>
      GameLogic.upgradeCostFor(s, trainTrack(s));

  /// 0..1 toward the next TRAIN buy. Full when it can be bought.
  static double trainFill(GameState s) {
    final cost = trainCost(s);
    if (cost <= 0) return 1;
    return (s.gold / cost).clamp(0.0, 1.0);
  }

  /// The bar shows once TRAIN is open. A full bar says "buy now", the
  /// same as the dot on the segment.
  static bool showTrainMeter(GameState s) => MenuTabs.showGold(s);

  static String trackName(PartyUpgradeType t) => switch (t) {
    PartyUpgradeType.attack => 'AP',
    PartyUpgradeType.defense => 'Armor',
    PartyUpgradeType.vitality => 'STA',
    PartyUpgradeType.moveSpeed => 'MOVE',
    PartyUpgradeType.attackSpeed => 'HASTE',
    PartyUpgradeType.crit => 'CRIT',
    PartyUpgradeType.mastery => 'MASTERY',
  };

  /// Screen-reader line for the meter.
  static String trainLine(GameState s) {
    final cost = trainCost(s);
    final name = trackName(trainTrack(s));
    if (s.gold >= cost) return 'Next TRAIN: $name ready to buy';
    return 'Next TRAIN: $name · ${s.gold}/${cost}g';
  }

  /// Goal line when gold already covers the next TRAIN buy, else null.
  static String? readyLine(GameState s) {
    if (!showTrainMeter(s)) return null;
    final cost = trainCost(s);
    if (cost <= 0 || s.gold < cost) return null;
    return 'Buy TRAIN ${trackName(trainTrack(s))}';
  }
}
