import 'away_fight_tip.dart';
import 'game_logic.dart';
import 'game_state.dart';

/// B1: what the player hears when they back out of the app.
///
/// One card names what waits next time, by name and prize, over the vault
/// picture. Copy only: it reads the same check-in payout the hub and the
/// away reminder use, and changes nothing.
class LeaveCard {
  const LeaveCard({
    required this.title,
    required this.waits,
    required this.away,
    required this.vault,
  });

  final String title;

  /// What waits: today's unclaimed vault, tomorrow's check-in, or the
  /// first boss.
  final String waits;

  /// What keeps happening while the app is closed.
  final String away;

  /// Draw the vault (check-in exists). Otherwise the plain chest icon.
  final bool vault;

  static const String exitLabel = 'EXIT';
  static const String stayLabel = 'STAY';

  /// Out of the cave nothing fights. Say where it does.
  static const String hubAway =
      'Leave the party in a cave and they keep fighting while closed.';

  static LeaveCard of(GameState state) {
    final away = state.inDungeon ? AwayFightTip.line : hubAway;
    if (GameLogic.canClaimDailyVault(state)) {
      final waits = GameLogic.checkInActive(state)
          ? 'Today\'s vault is still shut: '
                '${GameLogic.checkInPayout(state).name}. '
                'Claim it before the day ends.'
          : 'Today\'s vault is still shut. Claim it before the day ends.';
      return LeaveCard(
        title: 'Before you go',
        waits: waits,
        away: away,
        vault: true,
      );
    }
    if (GameLogic.checkInActive(state)) {
      final pay = GameLogic.checkInPayout(state);
      if (state.metaDepth.dailyVaultClaimed) {
        return LeaveCard(
          title: 'See you tomorrow',
          waits: 'Tomorrow: ${pay.name} · ${pay.prize}.',
          away: away,
          vault: true,
        );
      }
      return LeaveCard(
        title: 'See you soon',
        waits: 'One clear today fills the vault: ${pay.name} · ${pay.prize}.',
        away: away,
        vault: true,
      );
    }
    return LeaveCard(
      title: 'See you soon',
      waits: GameLogic.firstBossPending(state)
          ? 'Next time: the first boss on floor 2.'
          : 'Next time: the next floor.',
      away: away,
      vault: false,
    );
  }
}
