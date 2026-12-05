import 'package:flutter/material.dart';

import '../../core/game_director.dart';
import '../../core/game_logic.dart';
import '../../core/menu_alerts.dart';
import '../../core/menu_router.dart';
import '../game_theme.dart';
import '../menu_chrome.dart';
import 'forge_overlay.dart';
import 'market_overlay.dart';
import 'shell_common.dart';
import 'shell_layout.dart';
import 'tutorial_spot.dart';

/// GOLD sheet: FORGE (this-run) + gold market (flasks / listings).
class GoldDock extends StatefulWidget {
  const GoldDock({
    super.key,
    required this.director,
    required this.panel,
    required this.onPanelChanged,
    this.router,
  });

  final GameDirector director;
  final GoldPanel panel;
  final ValueChanged<GoldPanel> onPanelChanged;
  final MenuRouter? router;

  @override
  State<GoldDock> createState() => _GoldDockState();
}

class _GoldDockState extends State<GoldDock> with TickerProviderStateMixin {
  late final FlexTabs _tabs;
  List<GoldPanel> _visible = const [GoldPanel.tracks, GoldPanel.market];
  GoldPanel? _resyncScheduled;

  @override
  void initState() {
    super.initState();
    _visible = MenuRouter.visibleGoldPanels(widget.director.state);
    final initial =
        _visible.indexOf(widget.panel).clamp(0, _visible.length - 1);
    _tabs = FlexTabs(
      vsync: this,
      length: _visible.length,
      initialIndex: initial,
      onChanged: (i) {
        if (i >= 0 && i < _visible.length) widget.onPanelChanged(_visible[i]);
      },
    );
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Widget _goldTab({required int index, required String label}) {
    final tab = MenuChrome.bridgedTab(
      label,
      onSelect: () {
        _tabs.controller.animateTo(index);
        widget.onPanelChanged(_visible[index]);
        setState(() {});
      },
    );
    return tab;
  }

  void _schedulePanelResync(GoldPanel target) {
    if (_resyncScheduled == target) return;
    _resyncScheduled = target;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _resyncScheduled = null;
      if (mounted && widget.panel != target) widget.onPanelChanged(target);
    });
  }

  @override
  Widget build(BuildContext context) {
    _visible = MenuRouter.visibleGoldPanels(widget.director.state);
    final safeTab =
        _visible.contains(widget.panel) ? widget.panel : _visible.first;
    if (safeTab != widget.panel) {
      _schedulePanelResync(safeTab);
    }
    final pages = <({String label, Widget body})>[
      for (final tab in _visible)
        switch (tab) {
          GoldPanel.tracks => (
            label: 'TRAIN',
            body: ForgeOverlay(director: widget.director),
          ),
          GoldPanel.market => (
            label: 'MARKET',
            body: MarketOverlay(
              director: widget.director,
              router: widget.router,
            ),
          ),
        },
    ];
    _tabs.syncToId(_visible, safeTab);
    final marketAlert = MenuAlerts.marketAlert(widget.director.state);
    final showMarketIntro = GameLogic.plainPlayerChrome(widget.director.state) &&
        safeTab == GoldPanel.market;
    final trainIndex = _visible.indexOf(GoldPanel.tracks);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _GoldTabRail(
          trainIndex: trainIndex,
          tabCount: pages.length,
          child: MenuChrome.tabRail(
            controller: _tabs.controller,
            scrollable: pages.length > 2 ? null : false,
            tabs: [
              for (var i = 0; i < pages.length; i++)
                _goldTab(
                  index: i,
                  label: () {
                    final tab = _visible[i];
                    if (tab == GoldPanel.market && !marketAlert.isQuiet) {
                      return 'MARKET · ${marketAlert.count}';
                    }
                    return pages[i].label;
                  }(),
                ),
            ],
          ),
        ),
        if (showMarketIntro) ...[
          ShellLayout.gap(6),
          ShellLayout.hint(
            'THIS RUN · MARKET — flasks and listings spend gold only',
            maxLines: 2,
          ),
        ],
        ShellLayout.gap(8),
        Expanded(
          child: IndexedStack(
            index: _visible.indexOf(safeTab).clamp(0, pages.length - 1),
            children: [for (final p in pages) p.body],
          ),
        ),
      ],
    );
  }
}

/// TabBar labels stay intrinsic width; the tutorial ring needs the full tab slot.
class _GoldTabRail extends StatelessWidget {
  const _GoldTabRail({
    required this.trainIndex,
    required this.tabCount,
    required this.child,
  });

  final int trainIndex;
  final int tabCount;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (trainIndex < 0 || tabCount <= 0) return child;
    return Stack(
      fit: StackFit.passthrough,
      alignment: Alignment.center,
      children: [
        child,
        IgnorePointer(
          child: Row(
            children: [
              for (var i = 0; i < tabCount; i++)
                Expanded(
                  child: i == trainIndex
                      ? TutorialSpot(
                          id: TutorialAnchor.train,
                          child: SizedBox(
                            height: GameTheme.primaryTouch,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
