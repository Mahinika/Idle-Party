import 'dart:math';

/// How Cinders are added to the wallet.
///
/// Earned Cinders stop at [earnCap]. Paid Cinders are always credited in
/// full, so a wallet may sit above the cap after a SHOP buy. An earned grant
/// must never pull such a wallet back down to the cap.
abstract final class CinderWallet {
  static const int earnCap = 9999;

  /// [current] plus an earned [gain], stopping at [earnCap].
  static int earn(int current, int gain) {
    if (current >= earnCap) return current;
    return min(earnCap, current + gain);
  }

  /// [current] plus a paid [gain]. Never clipped.
  static int paid(int current, int gain) => current + gain;
}
