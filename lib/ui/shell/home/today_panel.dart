import 'dart:async' show unawaited;

import 'package:flutter/material.dart';

import '../../../core/game_director.dart';
import '../../../core/menu_router.dart';
import '../../../core/today_board.dart';
import '../../confirm_dialogs.dart';
import '../../game_button.dart';
import '../../game_theme.dart';
import '../../menu_chrome.dart';
import '../../web_click_bridge.dart';

/// B4: TODAY in MENU. Vault, Daily Run and quests on one card, each with
/// its own button. The rail chips stay; this is the one place to look.
Future<void> showTodayPanel(
  BuildContext context,
  GameDirector director,
  MenuRouter router, {
  required void Function(BuildContext context) openVault,
}) async {
  WebClickBridge.pushLayer();
  try {
    await showDialog<void>(
      context: context,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => ListenableBuilder(
        listenable: director,
        builder: (ctx, _) {
          final rows = TodayBoard.rows(director.state);
          return MenuChrome.dialog(
            title: TodayBoard.title,
            scrollable: true,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  TodayBoard.summary(rows),
                  style: GameTheme.hint(color: GameTheme.parchmentDim),
                ),
                for (final row in rows) ...[
                  const SizedBox(height: 8),
                  TodayRowTile(
                    row: row,
                    onAction: () =>
                        _act(context, ctx, row, director, router, openVault),
                  ),
                ],
              ],
            ),
            actions: [
              GameButton(
                label: 'OK',
                style: GameButtonStyle.go,
                expanded: false,
                onPressed: () => Navigator.pop(ctx),
              ),
            ],
          );
        },
      ),
    );
  } finally {
    WebClickBridge.popLayer();
  }
}

void _act(
  BuildContext outer,
  BuildContext ctx,
  TodayRow row,
  GameDirector director,
  MenuRouter router,
  void Function(BuildContext context) openVault,
) {
  switch (row.item) {
    case TodayItem.vault:
      if (row.ready) {
        // Claim in place; the row turns to "Claimed".
        director.claimDailyVault();
        return;
      }
      openVault(ctx);
    case TodayItem.dailyRun:
      Navigator.pop(ctx);
      if (outer.mounted) unawaited(confirmDailyRun(outer, director));
    case TodayItem.quests:
      Navigator.pop(ctx);
      router.open(MenuRoute.more, more: MoreSection.quests);
      router.pushSub();
  }
}

/// One system: name, where it stands, its button.
class TodayRowTile extends StatelessWidget {
  const TodayRowTile({super.key, required this.row, required this.onAction});

  final TodayRow row;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final statusColor = row.ready
        ? GameTheme.torchHot
        : (row.done ? GameTheme.parchmentDim : GameTheme.parchment);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                row.done ? '${row.title} · DONE' : row.title,
                style: GameTheme.section(),
              ),
              Text(row.status, style: GameTheme.readable(color: statusColor)),
            ],
          ),
        ),
        if (row.action != null) ...[
          const SizedBox(width: 8),
          GameButton(
            label: row.action!,
            style: row.ready ? GameButtonStyle.go : GameButtonStyle.grey,
            expanded: false,
            dense: true,
            onPressed: onAction,
          ),
        ],
      ],
    );
  }
}
