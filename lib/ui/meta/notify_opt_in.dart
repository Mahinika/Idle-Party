import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/app_analytics.dart';
import '../../core/game_director.dart';
import '../../core/local_reminders.dart';
import '../../core/tutorial_machine.dart';
import '../../core/tutorial_prompt_queue.dart';
import '../game_theme.dart';
import '../kenney_button.dart';
import '../menu_chrome.dart';
import '../web_click_bridge.dart';

/// One-time hub card once the first boss is down. Never install, never combat.
class NotifyOptInOverlay extends StatelessWidget {
  const NotifyOptInOverlay({super.key, required this.director});

  final GameDirector director;

  static bool shouldOffer(GameDirector director) {
    if (!LocalReminders.shouldOfferOptIn(director.state)) return false;
    if (director.pendingAdConsent) return false;
    if (TutorialPresenter.card(director.state) != null) return false;
    if (TutorialPresenter.dismissedHint(director.state) != null) return false;
    final state = director.state;
    return TutorialPromptQueue.hubStartupModalAllowed(
      state.tutorialProgress,
      state,
    );
  }

  static Future<void> show(BuildContext context, GameDirector director) {
    WebClickBridge.pushLayer();
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) {
        unawaited(AppAnalytics.notifyPromptShown());
        final size = MediaQuery.sizeOf(ctx);
        final maxW = math.min(380.0, size.width - 32);
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          child: DecoratedBox(
            decoration: MenuChrome.panel(),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: maxW,
                child: NotifyOptInOverlay(director: director),
              ),
            ),
          ),
        );
      },
    ).whenComplete(WebClickBridge.popLayer);
  }

  void _yes(BuildContext context) {
    unawaited(director.acceptNotifyOptIn());
    Navigator.of(context).pop();
  }

  void _no(BuildContext context) {
    unawaited(AppAnalytics.notifyLater());
    director.declineNotifyOptIn();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          LocalReminders.optInTitle,
          textAlign: TextAlign.center,
          style: GameTheme.title(),
        ),
        const SizedBox(height: 10),
        Text(
          LocalReminders.optInBody,
          textAlign: TextAlign.center,
          style: GameTheme.readable(color: GameTheme.parchmentDim),
        ),
        const SizedBox(height: 14),
        GameButton(
          label: 'YES',
          tip: 'Allow quiet away reminders — at most a couple a day',
          style: GameButtonStyle.brown,
          onPressed: () => _yes(context),
        ),
        const SizedBox(height: 8),
        GameButton(
          label: 'LATER',
          style: GameButtonStyle.grey,
          onPressed: () => _no(context),
        ),
      ],
    );
  }
}
