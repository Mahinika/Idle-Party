import 'game_logic.dart';
import 'game_state.dart';

/// Paragon (R2-125): one point per AL20 Reborn, spent on +1% gold find or
/// +1% essence. Kept on later Reborns. Capped at [cap] points in total.
///
/// Not a combat stat. Separate from Star Nodes ([BlessingConstellation]).
abstract final class Paragon {
  static const int cap = 20;
  static const String gold = 'gold';
  static const String essence = 'essence';

  static bool unlocked(GameState state) => GameLogic.isMaxAscension(state);

  /// Reborns already on the save: every Ascend and Reborn bumps
  /// `lifetimeAscends`, and AL20 takes [GameLogic.maxAscensionLevel] of them.
  static int rebornsOnSave(GameState state) =>
      (state.metaDepth.lifetimeAscends - GameLogic.maxAscensionLevel).clamp(
        0,
        cap,
      );

  /// Backfill saves from before Paragon: one point per Reborn they already
  /// did. Idempotent; never lowers what the save holds.
  static GameState ensure(GameState state) {
    if (!unlocked(state)) return state;
    final md = state.metaDepth;
    final owed = rebornsOnSave(state);
    if (owed <= md.paragonPointsEarned) return state;
    return state.copyWith(metaDepth: md.copyWith(paragonPointsEarned: owed));
  }

  /// One point for the Reborn that just happened. Call on the state after
  /// the Reborn bumped `lifetimeAscends`.
  static GameState grantReborn(GameState state) {
    final md = state.metaDepth;
    final owed = rebornsOnSave(state);
    final plusOne = md.paragonPointsEarned + 1;
    final target = (plusOne > owed ? plusOne : owed).clamp(0, cap);
    if (target == md.paragonPointsEarned) return state;
    return state.copyWith(metaDepth: md.copyWith(paragonPointsEarned: target));
  }

  static int pointsSpent(GameState state) =>
      state.metaDepth.paragonGold + state.metaDepth.paragonEssence;

  static int pointsAvailable(GameState state) =>
      (state.metaDepth.paragonPointsEarned.clamp(0, cap) - pointsSpent(state))
          .clamp(0, cap);

  static GameState spend(GameState state, String track) {
    var next = ensure(state);
    if (!unlocked(next) || pointsAvailable(next) <= 0) return next;
    final md = next.metaDepth;
    return switch (track) {
      gold => next.copyWith(
        metaDepth: md.copyWith(paragonGold: md.paragonGold + 1),
      ),
      essence => next.copyWith(
        metaDepth: md.copyWith(paragonEssence: md.paragonEssence + 1),
      ),
      _ => next,
    };
  }

  /// Gold-find percent from Paragon (stacks with the other gold find).
  static int goldFindPercent(GameState state) =>
      state.metaDepth.paragonGold.clamp(0, cap);

  static int essencePercent(GameState state) =>
      state.metaDepth.paragonEssence.clamp(0, cap);

  /// [base] essence plus the Paragon percent, rounded to the nearest whole.
  static int scaleEssence(GameState state, int base) {
    final pct = essencePercent(state);
    if (base <= 0 || pct <= 0) return base;
    return base + (base * pct + 50) ~/ 100;
  }
}
