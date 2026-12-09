import 'package:flutter/material.dart';

import '../core/game_director.dart';
import '../core/game_logic.dart';
import '../core/game_state.dart';
import '../core/gauntlet_pact.dart';
import '../core/ashen_crown.dart';
import '../core/blessing_constellation.dart';
import '../core/paragon.dart';
import '../core/meta_systems.dart';
import '../core/rift.dart';
import '../core/greater_rift.dart';
import '../core/home_layout.dart';
import '../core/nav_copy.dart';
import '../core/story_lore.dart';
import '../models/dungeon_mode.dart';
import 'game_theme.dart';
import 'kenney_button.dart';
import 'menu_chrome.dart';
import 'meta/rift_tier_picker.dart';
import 'shell/shell_layout.dart';
import 'shell/shell_common.dart';
import 'web_click_bridge.dart';

/// One Blessing stack. The ESSENCE keep panel uses the same phrase.
String ascendBlessingStackPhrase() =>
    '+${GameLogic.ascendBlessingAtk} AP, '
    '+${GameLogic.ascendBlessingDef} Armor, '
    '+${GameLogic.ascendBlessingVit} STA, '
    '+${GameLogic.ascendBlessingGoldPct}% gold';

/// Gain, lose, and essence for the Ascend confirm card.
List<String> ascendWorthLines(GameState state) {
  final nextAl = state.ascensionLevel + 1;
  final reward =
      GameLogic.ascendEssenceReward(nextAl) +
      MetaSystems.ascendMilestoneReward(state.ascensionLevel, nextAl) +
      MetaSystems.ascendStreakEssence(state);
  return [
    'Gain: AL$nextAl and Blessing ${ascendBlessingStackPhrase()}.',
    'Lost: gold, forge tracks, market listings, loadouts, and this run\'s floors. Worn and stashed gear resets to starter pieces. Heroes and Apex gear stay.',
    'Essence: +${formatCount(reward)}e now. Essence is never lost on Rebirth.',
  ];
}

Future<void> confirmAscend(BuildContext context, GameDirector director) async {
  final state = director.state;
  if (!GameLogic.canAscend(state)) return;
  if (_ascendDialogOpen) return;
  _ascendDialogOpen = true;

  // Drop any MORE/HUB bottom sheet so Ascend is the only modal (avoids
  // stacked routes where pop hits the sheet and Ascend stays underneath).
  final nav = Navigator.of(context);
  nav.popUntil((route) => route is! ModalBottomSheetRoute);

  WebClickBridge.pushLayer();
  try {
    final ok = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => ListenableBuilder(
        listenable: director,
        builder: (ctx, _) {
          // Autopilot / double-open can ascend underneath — dismiss stale dialog.
          if (!GameLogic.canAscend(director.state)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (ctx.mounted &&
                  Navigator.of(ctx, rootNavigator: true).canPop()) {
                Navigator.of(ctx, rootNavigator: true).pop(false);
              }
            });
          }
          final lines = ascendWorthLines(director.state);
          return MenuChrome.dialog(
            title: 'Rebirth?',
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < lines.length; i++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: i == lines.length - 1 ? 0 : 8,
                    ),
                    child: Text(
                      lines[i],
                      style: GameTheme.readable(color: GameTheme.parchment),
                    ),
                  ),
              ],
            ),
            actions: [
              GameButton(
                label: 'CANCEL',
                style: GameButtonStyle.grey,
                expanded: false,
                onPressed: () =>
                    Navigator.of(ctx, rootNavigator: true).pop(false),
              ),
              GameButton(
                label: 'CONFIRM REBIRTH',
                style: GameButtonStyle.red,
                primary: true,
                expanded: false,
                onPressed: () =>
                    Navigator.of(ctx, rootNavigator: true).pop(true),
              ),
            ],
          );
        },
      ),
    );
    if (ok == true && context.mounted && GameLogic.canAscend(director.state)) {
      director.ascend();
    }
  } finally {
    WebClickBridge.popLayer();
    _ascendDialogOpen = false;
  }
}

bool _ascendDialogOpen = false;
bool _rebornDialogOpen = false;

Future<void> confirmRebornAtCap(
  BuildContext context,
  GameDirector director,
) async {
  final state = director.state;
  if (!GameLogic.canRebornAtCap(state)) return;
  if (_rebornDialogOpen) return;
  _rebornDialogOpen = true;

  final nav = Navigator.of(context);
  nav.popUntil((route) => route is! ModalBottomSheetRoute);

  final reward = Paragon.scaleEssence(
    state,
    GameLogic.rebornEssenceReward(),
  );
  WebClickBridge.pushLayer();
  try {
    final ok = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => ListenableBuilder(
        listenable: director,
        builder: (ctx, _) {
          if (!GameLogic.canRebornAtCap(director.state)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (ctx.mounted &&
                  Navigator.of(ctx, rootNavigator: true).canPop()) {
                Navigator.of(ctx, rootNavigator: true).pop(false);
              }
            });
          }
          return MenuChrome.dialog(
            title: 'Grand Rebirth?',
            content: Text(
              StoryLore.rebornConfirmBody(
                rewardEssence: reward,
                godHandLevel: state.godHandLevel,
                blessings: state.metaDepth.ascendBlessings,
                paragonPoint:
                    state.metaDepth.paragonPointsEarned < Paragon.cap,
              ),
              style: GameTheme.readable(color: GameTheme.parchment),
            ),
            actions: [
              GameButton(
                label: 'CANCEL',
                style: GameButtonStyle.grey,
                expanded: false,
                onPressed: () =>
                    Navigator.of(ctx, rootNavigator: true).pop(false),
              ),
              GameButton(
                label: 'CONFIRM GRAND REBIRTH',
                style: GameButtonStyle.red,
                expanded: false,
                onPressed: () =>
                    Navigator.of(ctx, rootNavigator: true).pop(true),
              ),
            ],
          );
        },
      ),
    );
    if (ok == true &&
        context.mounted &&
        GameLogic.canRebornAtCap(director.state)) {
      director.rebornAtCap();
    }
  } finally {
    WebClickBridge.popLayer();
    _rebornDialogOpen = false;
  }
}

Future<void> confirmLeaveDungeon(
  BuildContext context,
  VoidCallback onLeave, {
  GameState? state,
  bool floorCleared = false,
  bool keystoneActive = false,
  String? keyTimer,
}) async {
  final plain = state != null && GameLogic.plainPlayerChrome(state);
  const banked =
      'Banked gear, gold, and essence stay.';
  final String body;
  if (plain) {
    body = floorCleared
        ? 'Leave to hub now? Floor is clear — $banked '
            'Next enter starts fresh from hub.'
        : 'Leave to hub now? This floor’s fight restarts when you come back. '
            'Gear, gold, and essence you already got stay.';
  } else if (floorCleared) {
    body =
        'Leave to hub now? Floor is clear (stairs ready) — $banked '
        'Next enter starts a fresh floor from hub.';
  } else if (keystoneActive) {
    final timerBit = (keyTimer != null && keyTimer.isNotEmpty)
        ? ' Timer $keyTimer stops.'
        : ' KEY timer stops.';
    body =
        'Leave to hub now? KEY run ends —$timerBit '
        'Chamber progress is lost. $banked';
  } else if (state != null && state.dungeonMode == DungeonMode.farm) {
    body =
        'Leave to hub now? FARM loop on this floor stops — you restart '
        'from hub (not mid-loop). $banked';
  } else if (state != null && state.inGauntlet) {
    body =
        'Leave to hub now? This Gauntlet run ends. Chamber progress is lost. '
        '$banked';
  } else if (state != null && state.inGreaterRift) {
    body =
        'Leave to hub now? This Ranked GR run ends. Chamber progress is lost. '
        '$banked';
  } else if (state != null && state.inRift) {
    body =
        'Leave to hub now? This Farm Rift run ends. Chamber progress is lost. '
        '$banked';
  } else if (state != null && state.inWorldBoss) {
    body =
        'Leave to hub now? This Ashen Crown fight ends. Chamber progress is lost. '
        '$banked';
  } else {
    body =
        'Leave to hub now? This floor’s chamber progress is lost '
        '(PUSH climb resets from hub). $banked';
  }
  final layout = state?.homeLayout ?? HomeLayout.classic;
  final dialogTitle = NavCopy.playerText('Return to hub?', layout);
  final dialogBody = NavCopy.playerText(body, layout);
  WebClickBridge.pushLayer();
  try {
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => PopScope(
        canPop: true,
        child: MenuChrome.dialog(
          title: dialogTitle,
          content: Text(
            dialogBody,
            style: GameTheme.readable(color: GameTheme.parchment),
          ),
          actions: [
            GameButton(
              label: 'STAY',
              style: GameButtonStyle.grey,
              expanded: false,
              onPressed: () => Navigator.pop(ctx, false),
            ),
            GameButton(
              label: 'RETURN',
              style: GameButtonStyle.brown,
              expanded: false,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      onLeave();
    }
  } finally {
    WebClickBridge.popLayer();
  }
}

Future<void> confirmGauntletRun(
  BuildContext context,
  GameDirector director,
) async {
  final state = director.state;
  if (!GameLogic.canEnterGauntlet(state)) return;
  final best = state.metaDepth.gauntletBestFloor;
  WebClickBridge.pushLayer();
  try {
    final recommended = GameLogic.recommendedGauntletPact(state);
    final pact = await showDialog<GauntletPact>(
      context: context,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => MenuChrome.dialog(
        title: 'Gauntlet',
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ShellLayout.hint(
              NavCopy.playerText(
                'Pick how this climb plays. Boss every 5 floors. '
                'Leave or a wipe returns you to the hub. '
                'Best clear: F$best',
                state.homeLayout,
              ),
              maxLines: 4,
            ),
            ShellLayout.gap(8),
            Text(
              'Recommended.',
              textAlign: TextAlign.center,
              style: GameTheme.hint(color: GameTheme.torchHot),
            ),
            ShellLayout.gap(4),
            GameButton(
              label: GauntletPacts.title(recommended),
              style: GameButtonStyle.brown,
              primary: true,
              onPressed: () => Navigator.pop(ctx, recommended),
            ),
            ShellLayout.gap(8),
            ShellLayout.hint('Or pick another pact', maxLines: 1),
            ShellLayout.gap(4),
            for (final choice in GauntletPact.values)
              if (choice != recommended) ...[
                ShellLayout.hint(GauntletPacts.blurb(choice), maxLines: 2),
                ShellLayout.gap(2),
                GameButton(
                  label: GauntletPacts.title(choice),
                  style: GameButtonStyle.grey,
                  dense: true,
                  onPressed: () => Navigator.pop(ctx, choice),
                ),
                ShellLayout.gap(6),
              ],
          ],
        ),
        actions: [
          GameButton(
            label: 'CANCEL',
            style: GameButtonStyle.grey,
            expanded: false,
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
    if (pact != null && context.mounted) {
      director.enterGauntlet(pact: pact);
    }
  } finally {
    WebClickBridge.popLayer();
  }
}

Future<void> confirmRiftRun(
  BuildContext context,
  GameDirector director,
) async {
  final state = director.state;
  if (!GameLogic.canEnterRift(state)) return;
  final best = state.metaDepth.riftBestTier;
  final maxSel = Rift.maxTier;
  final initial = Rift.pickerStart(
    preferred: state.metaDepth.riftPreferredTier,
    bestCleared: best,
  );
  final recommended = GameLogic.recommendedRiftTier(state);
  WebClickBridge.pushLayer();
  try {
    final chosen = await showDialog<int>(
      context: context,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => RiftTierPickerDialog(
        title: 'Farm Rift',
        prefix: 'R',
        minusLabel: 'RIFT -',
        plusLabel: 'RIFT +',
        enterLabel: (t) => 'ENTER FARM R$t',
        recommendedTier: recommended,
        initial: initial,
        minTier: Rift.minTier,
        maxTier: maxSel,
        blurb:
            'Stormwake · gold + gear mid-run. Best R$best · pick any R.',
        onStep: director.setRiftPreferredTier,
      ),
    );
    if (chosen != null && context.mounted) {
      director.enterRift(tier: chosen);
    }
  } finally {
    WebClickBridge.popLayer();
  }
}

Future<void> confirmGreaterRiftRun(
  BuildContext context,
  GameDirector director,
) async {
  final state = director.state;
  if (!GameLogic.canEnterGreaterRift(state)) return;
  final best = state.metaDepth.grBestTier;
  final maxSel = GreaterRift.maxTier;
  final initial = GreaterRift.pickerStart(
    preferred: state.metaDepth.grPreferredTier,
    bestCleared: best,
  );
  final recommended = GameLogic.recommendedGreaterRiftTier(state);
  WebClickBridge.pushLayer();
  try {
    final chosen = await showDialog<int>(
      context: context,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => RiftTierPickerDialog(
        title: 'Ranked GR',
        prefix: 'GR',
        minusLabel: 'GR -',
        plusLabel: 'GR +',
        enterLabel: (t) => 'ENTER RANK GR$t',
        recommendedTier: recommended,
        initial: initial,
        minTier: GreaterRift.minTier,
        maxTier: maxSel,
        blurb:
            'Mothveil · clock · no gear. Best GR$best · pick any GR.',
        onStep: director.setGrPreferredTier,
      ),
    );
    if (chosen != null && context.mounted) {
      director.enterGreaterRift(tier: chosen);
    }
  } finally {
    WebClickBridge.popLayer();
  }
}

/// DAILY RUN rules, behind the "How it works" fold.
String dailyRunRules(int echoFloor) =>
    'One free floor scaled from yesterday\'s PUSH peak (F$echoFloor). '
    'Separate from Daily Vault and Quests. LEAVE ends it early.';

Future<void> confirmDailyRun(
  BuildContext context,
  GameDirector director,
) async {
  if (director.isDailyClaimedToday) return;
  final dungeonId = director.dailyDungeonId;
  final echoFloor = director.dailyEchoFloor;
  final rewardE = GameLogic.dailyRunClaimEssence(director.state);
  final rewardLabel = GameLogic.dailyRunRewardLabel(director.state, plain: true);
  WebClickBridge.pushLayer();
  try {
    final ok = await showDialog<bool>(
      context: context,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => MenuChrome.dialog(
        title: 'DAILY RUN',
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              StoryLore.dailyRun(
                dungeonId,
                floor: echoFloor,
                rewardEssence: rewardE,
                // The reward line below says it once (audit F077).
                withReward: false,
              ),
              style: GameTheme.readable(color: GameTheme.parchment),
            ),
            const SizedBox(height: 8),
            Text(
              'Reward: $rewardLabel',
              style: GameTheme.readable(color: GameTheme.torchHot),
            ),
            const SizedBox(height: 4),
            // Rules folded away: START is the first thing to read (F032).
            MenuChrome.fold(
              title: 'How it works',
              children: [
                Text(
                  dailyRunRules(echoFloor),
                  style: GameTheme.section(color: GameTheme.parchmentDim),
                ),
              ],
            ),
          ],
        ),
        actions: [
          GameButton(
            label: 'CANCEL',
            style: GameButtonStyle.grey,
            expanded: false,
            onPressed: () => Navigator.pop(ctx, false),
          ),
          GameButton(
            label: 'START',
            style: GameButtonStyle.go,
            expanded: false,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      director.enterDaily();
    }
  } finally {
    WebClickBridge.popLayer();
  }
}

Future<void> confirmAshenCrown(
  BuildContext context,
  GameDirector director, {
  bool practice = false,
}) async {
  if (!AshenCrown.canEnter(director.state)) return;
  final week = AshenCrown.ensureWeek(director.state);
  final tickets = week.metaDepth.worldBossTickets;
  final cleared = week.metaDepth.worldBossClearedWeek;
  if (!practice && (cleared || tickets <= 0)) {
    director.enterAshenCrown(practice: false); // toast via director
    return;
  }
  final kit = AshenCrown.kitFor();
  WebClickBridge.pushLayer();
  try {
    final ok = await showDialog<bool>(
      context: context,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => MenuChrome.dialog(
        title: practice ? 'Practice ${kit.title}?' : '${kit.title}?',
        content: Text(
          practice
              ? 'Free practice — no ticket spent, no essence reward.\n\n'
                  '${kit.weekLine}\n\n'
                  'Wipe or leave returns to hub. Learn the fight safely.'
              : 'Weekly ticket boss in ${kit.venueName}. First clear this week pays '
                  '+${AshenCrown.essenceReward}e, title ${AshenCrown.titleReward}, '
                  'and +${BlessingConstellation.ashenCrownPointReward} STAR point.\n\n'
                  '${kit.weekLine}\n\n'
                  'Tickets left: $tickets. Wipe or leave before the clear '
                  'returns the ticket. After the paid clear, use PRACTICE '
                  '(free) instead of spending more tickets.\n\n'
                  'Returns to hub on wipe or leave.',
          style: GameTheme.readable(color: GameTheme.parchment),
        ),
        actions: [
          GameButton(
            label: 'CANCEL',
            style: GameButtonStyle.grey,
            expanded: false,
            onPressed: () => Navigator.pop(ctx, false),
          ),
          GameButton(
            label: practice ? 'PRACTICE' : 'ENTER',
            style: practice
                ? GameButtonStyle.brown
                : GameButtonStyle.red,
            expanded: false,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      director.enterAshenCrown(practice: practice);
    }
  } finally {
    WebClickBridge.popLayer();
  }
}
