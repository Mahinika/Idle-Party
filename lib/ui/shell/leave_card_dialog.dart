import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../assets/custom_assets.dart';
import '../../core/game_director.dart';
import '../../core/leave_card.dart';
import '../game_button.dart';
import '../game_theme.dart';
import '../menu_chrome.dart';
import '../web_click_bridge.dart';

/// B1: back out of the app → one card that names what waits next time.
///
/// STAY closes the card. EXIT, or back again, closes the app. [onExit] is
/// for tests; the app uses [SystemNavigator.pop].
Future<void> showLeaveCard(
  BuildContext context,
  GameDirector director, {
  VoidCallback? onExit,
}) async {
  final card = LeaveCard.of(director.state);
  void exit() => (onExit ?? SystemNavigator.pop)();
  WebClickBridge.pushLayer();
  try {
    final leave = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => PopScope(
        canPop: false,
        // Back again on the card leaves, like the old double-back.
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          Navigator.pop(ctx, true);
        },
        child: MenuChrome.dialog(
          title: card.title,
          content: LeaveCardBody(card: card),
          actions: [
            GameButton(
              label: LeaveCard.stayLabel,
              style: GameButtonStyle.grey,
              expanded: false,
              onPressed: () => Navigator.pop(ctx, false),
            ),
            GameButton(
              label: LeaveCard.exitLabel,
              style: GameButtonStyle.brown,
              expanded: false,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      ),
    );
    if (leave == true) exit();
  } finally {
    WebClickBridge.popLayer();
  }
}

/// Vault picture over the two lines. Pixel art, so no filtering.
class LeaveCardBody extends StatelessWidget {
  const LeaveCardBody({super.key, required this.card});

  final LeaveCard card;

  static const double pictureSize = 72;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ExcludeSemantics(
            child: SizedBox(
              width: pictureSize,
              height: pictureSize,
              child: Image.asset(
                card.vault ? CustomAssets.townVaultShut : CustomAssets.iconChest,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.none,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          card.waits,
          textAlign: TextAlign.center,
          style: GameTheme.readable(color: GameTheme.torchHot),
        ),
        const SizedBox(height: 6),
        Text(
          card.away,
          textAlign: TextAlign.center,
          style: GameTheme.hint(color: GameTheme.parchment),
        ),
      ],
    );
  }
}
