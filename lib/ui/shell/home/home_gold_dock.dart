import 'package:flutter/material.dart';

import '../../../core/game_director.dart';
import '../../../core/game_state.dart';
import '../../../core/menu_alerts.dart';
import '../../../core/menu_router.dart';
import '../../../core/next_goal.dart';
import '../../game_icon.dart';
import '../../game_theme.dart';
import '../../menu_chrome.dart';
import '../../web_click_bridge.dart';
import '../shell_layout.dart';
import 'home_nav_bar.dart';
import 'upgrade_panel.dart';
import '../tutorial_overlay.dart';
import '../tutorial_spot.dart';

/// Thin FORGE / CAMP / MARKET row when the fight uses FULL height.
/// Opens a sheet so upgrades do not steal the cave viewport.
class HomeGoldDock extends StatelessWidget {
  const HomeGoldDock({super.key, required this.director, required this.router});

  final GameDirector director;
  final MenuRouter router;

  /// FORGE / CAMP / MARKET: true when that sheet has an affordable buy.
  static List<bool> dots(GameState state) => !MenuTabs.showGold(state)
      ? const [false, false, false]
      : [
          MenuAlerts.forgeAlert(state).count > 0,
          MenuAlerts.essenceAlert(state).count > 0,
          MenuAlerts.marketAlert(state).count > 0,
        ];

  /// 360×640-class phones: fight chrome holds its touch floor, no taller.
  static const double shortScreenHeight = 700;
  static bool shortScreen(BuildContext context) =>
      MediaQuery.sizeOf(context).height < shortScreenHeight;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: GameTheme.panel,
      child: Padding(
        // The raised FIGHT circle rises over this row. Keep the
        // segments above it.
        padding: ShellLayout.seamPadding.copyWith(
          top: 2,
          bottom: 2 + HomeNavBar.fightOverhang(context),
        ),
        child: Stack(
          children: [
            MenuChrome.segmented(
              dense: true,
              // Short phone: hold the row at the 44 dp touch floor instead
              // of growing with large text, so the fight keeps its rows
              // (1.16 F1).
              maxHeight: HomeGoldDock.shortScreen(context)
                  ? GameTheme.primaryTouch + 2 * GameTheme.chunkyRim
                  : null,
              labels: const ['TRAIN', 'CAMP', 'STORE'],
              icons: UiIcon.goldDockSegment,
              // Which rows have something to buy, like Brick (audit F022).
              dots: dots(director.state),
              locked: !MenuTabs.showGold(director.state),
              selectedIndex: -1,
              onSelect: (i) => _openSheet(context, HomeGoldPanel.values[i]),
            ),
            // The first-TRAIN tutorial step rings this segment in the cave.
            // Without it the step only knew the town MARKET and sent the
            // party home, which almost nobody did. Paints nothing.
            if (MenuTabs.showGold(director.state))
              Positioned.fill(
                child: IgnorePointer(
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    // TRAIN is the first of three equal segments.
                    widthFactor: 1 / 3,
                    child: const TutorialSpot(
                      id: TutorialAnchor.train,
                      child: SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            // D1: gold toward the next TRAIN buy, under the TRAIN segment.
            // Painted over the row, so the row keeps its height.
            if (NextGoal.showTrainMeter(director.state))
              Positioned(
                left: GameTheme.chunkyRim + 4,
                bottom: GameTheme.chunkyRim + 2,
                right: 0,
                child: TrainGoalMeter(state: director.state),
              ),
          ],
        ),
      ),
    );
  }

  void _openSheet(BuildContext context, HomeGoldPanel mode) {
    showHomeGoldSheet(
      context,
      director: director,
      router: router,
      initialPanel: mode,
    );
  }
}

/// D1: thin bar under the TRAIN segment. Fills toward the next TRAIN buy.
class TrainGoalMeter extends StatelessWidget {
  const TrainGoalMeter({super.key, required this.state});

  final GameState state;

  static const Key barKey = ValueKey('train-goal-meter');
  static const double height = 3;

  @override
  Widget build(BuildContext context) {
    final fill = NextGoal.trainFill(state);
    final ready = fill >= 1;
    return IgnorePointer(
      child: Semantics(
        label: NextGoal.trainLine(state),
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          // TRAIN is the first of three equal segments.
          widthFactor: 1 / 3,
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ClipRRect(
              key: barKey,
              borderRadius: BorderRadius.circular(height),
              child: SizedBox(
                height: height,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Lit track, so an empty bar still reads on the dark row.
                    ColoredBox(
                      color: GameTheme.borderLit.withValues(alpha: 0.45),
                    ),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: fill,
                      child: ColoredBox(
                        color: ready ? GameTheme.clear : GameTheme.torchHot,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// FORGE / CAMP / MARKET sheet. Fight or camp stays behind it.
void showHomeGoldSheet(
  BuildContext context, {
  required GameDirector director,
  required MenuRouter router,
  required HomeGoldPanel initialPanel,
}) {
  router.noteHomeGoldSheetOpened(tab: initialPanel.index);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => HomeGoldSheet(
      director: director,
      router: router,
      initialPanel: initialPanel,
    ),
  ).whenComplete(router.noteHomeGoldSheetClosed);
}

/// Scrollable FORGE / CAMP / MARKET while the fight keeps running behind.
class HomeGoldSheet extends StatefulWidget {
  const HomeGoldSheet({
    super.key,
    required this.director,
    required this.router,
    required this.initialPanel,
  });

  final GameDirector director;
  final MenuRouter router;
  final HomeGoldPanel initialPanel;

  @override
  State<HomeGoldSheet> createState() => _HomeGoldSheetState();
}

class _HomeGoldSheetState extends State<HomeGoldSheet> {
  late HomeGoldPanel _panel = widget.initialPanel;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * 0.58;
    return Padding(
      padding: EdgeInsets.only(
        top: 8,
        bottom: MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: Material(
        color: GameTheme.sheet,
        borderRadius: MenuChrome.sheetRadius,
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: height.clamp(280.0, 520.0),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: MenuChrome.sheetHandle(),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 8, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: MenuChrome.segmented(
                            dense: true,
                            labels: const ['TRAIN', 'CAMP', 'STORE'],
                            icons: UiIcon.goldDockSegment,
                            tutorialSpotIndex: 0,
                            tutorialSpotAnchor: TutorialAnchor.train,
                            // Locked: padlocks, and no lit plum tab (F039).
                            locked: !MenuTabs.showGold(widget.director.state),
                            selectedIndex:
                                MenuTabs.showGold(widget.director.state)
                                ? _panel.index
                                : -1,
                            onSelect: (i) {
                              setState(() => _panel = HomeGoldPanel.values[i]);
                              widget.router.noteHomeGoldTab(i);
                            },
                          ),
                        ),
                        WebClickScope(
                          label: 'Close',
                          onPressed: () => Navigator.pop(context),
                          child: Semantics(
                            button: true,
                            label: 'Close',
                            child: InkWell(
                              onTap: () => Navigator.pop(context),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: GameTheme.minTouch,
                                  minHeight: GameTheme.minTouch,
                                ),
                                child: Center(
                                  child: GameIcon.glyph(
                                    UiGlyph.close,
                                    size: 18,
                                    color: GameTheme.parchmentDim,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  TutorialRecoveryBanner(
                    director: widget.director,
                    router: widget.router,
                  ),
                  Expanded(
                    child: UpgradePanel(
                      director: widget.director,
                      router: widget.router,
                      sheetPanel: _panel,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
