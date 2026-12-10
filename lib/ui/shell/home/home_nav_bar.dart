import 'package:flutter/material.dart';

import '../../../core/ashen_crown.dart';
import '../../../core/game_state.dart';
import '../../../core/menu_alerts.dart';
import '../../../core/menu_router.dart';
import '../../../core/new_tab_mark.dart';
import '../../menu_chrome.dart';
import '../../chunky_face.dart';
import '../../game_icon.dart';
import '../../game_theme.dart';
import '../../web_click_bridge.dart';
import '../tutorial_spot.dart';
import 'attention_dot.dart';

/// HEROES · ESSENCE · FIGHT · MAP · SHOP. The open tab shows icon_close_tab.
class HomeNavBar extends StatelessWidget {
  /// Count badge on a nav icon (MAP: Ashen Crown tickets).
  static const countKey = ValueKey('home-nav-count');

  const HomeNavBar({
    super.key,
    required this.state,
    required this.router,
    this.alerts,
    this.onTownFight,
  });

  final GameState state;
  final MenuRouter router;
  final MenuAlerts? alerts;

  /// When out of the cave and no sheet is open, FIGHT enters the dungeon.
  final VoidCallback? onTownFight;

  @override
  Widget build(BuildContext context) {
    final tabs = MenuRouter.visibleHomeTabs(state);
    final essence = tabs.contains(MenuRoute.essence);
    final map = tabs.contains(MenuRoute.map);
    final shop = tabs.contains(MenuRoute.shop);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final inset = MenuChrome.systemBottomInset(context);
    // Keep the labels above the gesture inset without stacking a full extra
    // bar on a short phone. A tall bar already has room for the inset.
    final labelH = HomeNavBar.labelHeight(context);
    final fightD = HomeNavBar.fightDiameter(scale);
    return Material(
      color: GameTheme.stoneDeep,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: labelH,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      border: Border(
                        top: BorderSide(color: GameTheme.buyGreyEdge),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _tab(MenuRoute.gear, 'HEROES', UiIcon.gear),
                        ),
                        Expanded(
                          child: essence
                              ? _tab(
                                  MenuRoute.essence,
                                  'ESSENCE',
                                  UiIcon.essence,
                                )
                              : _lockedTab(
                                  'ESSENCE',
                                  UiIcon.essence,
                                  'Unlocks after the first boss',
                                ),
                        ),
                        // The round FIGHT sits over this slot.
                        const Expanded(child: SizedBox.shrink()),
                        Expanded(
                          child: map
                              ? _tab(
                                  MenuRoute.map,
                                  'MAP',
                                  UiIcon.map,
                                  count: _mapTimer(),
                                )
                              : _lockedTab(
                                  'MAP',
                                  UiIcon.map,
                                  'Unlocks after the first boss',
                                ),
                        ),
                        Expanded(
                          child: shop
                              ? _tab(MenuRoute.shop, 'SHOP', UiIcon.shop)
                              : _lockedTab(
                                  'SHOP',
                                  UiIcon.shop,
                                  'Unlocks after the first boss',
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  // Rise over the bar. The rim may dip into the gesture
                  // inset a little; the FIGHT label stays above it.
                  top: -HomeNavBar.fightOverhang(context),
                  left: 0,
                  right: 0,
                  child: Center(
                    child: SizedBox(
                      width: fightD,
                      height: fightD,
                      child: _fight(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: inset),
        ],
      ),
    );
  }

  /// FIGHT rises this far above the bar.
  static const double fightLift = 8;

  /// About 68 dp; grows only past the in-app text ceiling (raw OS scale).
  static double labelHeight(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final inset = MenuChrome.systemBottomInset(context);
    final grown = GameTheme.navBarExtent(scale);
    return grown - inset > GameTheme.minTouch
        ? grown - inset
        : GameTheme.minTouch;
  }

  /// How far the round FIGHT reaches above the bar. Lists that end at the
  /// bar pad their last row by this much ([NavClearance]).
  static double fightOverhang(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final lift = scale > GameTheme.typeScaleMax ? 4.0 : fightLift;
    final rise = fightDiameter(scale) - labelHeight(context) - 10;
    return rise > lift ? rise : lift;
  }

  static double fightDiameter(double textScale) {
    const base = 56.0;
    if (textScale <= GameTheme.typeScaleMax) return base;
    final grown = base * textScale / GameTheme.typeScaleMax;
    return grown < base + 4 ? grown : base + 4;
  }

  String? _mapTimer() {
    if (!AshenCrown.canEnter(state)) return null;
    final left = state.metaDepth.worldBossTickets;
    if (left <= 0) return null;
    return '$left';
  }

  void _onFightTap() {
    if (router.route != MenuRoute.none) {
      router.close();
      return;
    }
    if (!state.inDungeon) {
      onTownFight?.call();
      return;
    }
    router.close();
  }

  Widget _fight() {
    final open = router.route != MenuRoute.none;
    final tone = open ? ChunkyTone.stone : ChunkyTone.gold;
    final (top, bottom, shine, edge) = ChunkyFace.colorsFor(tone);
    final ink = open ? GameTheme.parchment : ChunkyFace.textOn(tone);
    return WebClickScope(
      label: 'FIGHT',
      onPressed: _onFightTap,
      child: Semantics(
        button: true,
        selected: !open,
        label: 'FIGHT',
        child: Material(
          type: MaterialType.transparency,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _onFightTap,
            customBorder: const CircleBorder(),
            child: Ink(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [shine, top, bottom],
                  stops: const [0, 0.18, 1],
                ),
                border: Border.all(
                  color: open ? edge : GameTheme.torchHot,
                  width: 2,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GameIcon.asset(UiIcon.sword, size: 20),
                  Text(
                    'FIGHT',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: GameTheme.body(size: GameTheme.typeHint, color: ink),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Screen-reader label of a nav tab. The open tab keeps its name and says
  /// how to close it (audit F045: the label used to swap to CLOSE).
  static String tabSemantics(String label, {required bool selected}) =>
      selected ? '$label, selected. Tap to close' : label;

  Widget _lockedTab(String label, String icon, String reason) {
    return Semantics(
      label: '$label locked. $reason',
      button: false,
      child: IgnorePointer(
        child: Opacity(
          opacity: 0.42,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  GameIcon.asset(icon, size: 20),
                  const Positioned(
                    right: -6,
                    top: -4,
                    child: GameIcon.glyph(UiGlyph.lock, size: 11),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GameTheme.body(
                    size: GameTheme.typeHint,
                    color: GameTheme.parchmentDim,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tab(MenuRoute route, String label, String icon, {String? count}) {
    final selected = router.route == route;
    final isNew = !selected && NewTabMark.isNew(state, route);
    final alert = !selected && !isNew && _alert(route);
    final button = _button(
      label: selected ? 'Close $label' : label,
      semantics: count != null
          ? '${tabSemantics(label, selected: selected)}, $count waiting'
          : isNew
          ? '${tabSemantics(label, selected: selected)}, new'
          : tabSemantics(label, selected: selected),
      selected: selected,
      onTap: () {
        if (selected) {
          router.close();
        } else {
          router.open(route);
        }
      },
      child: _tabFace(
        route,
        label,
        icon,
        count: count,
        selected: selected,
        alert: alert,
        isNew: isNew,
      ),
    );
    return button;
  }

  /// Icon plus the word. The ring uses this face, not the slot that runs
  /// under the round FIGHT button.
  Widget _tabFace(
    MenuRoute route,
    String label,
    String icon, {
    required String? count,
    required bool selected,
    required bool alert,
    bool isNew = false,
  }) {
    final face = Column(
      key: switch (route) {
        MenuRoute.gear => const ValueKey('tutorial-heroes-face'),
        MenuRoute.shop => const ValueKey('tutorial-shop-face'),
        _ => null,
      },
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            GameIcon.asset(icon, size: 20),
            if (count != null && !selected)
              Positioned(
                right: -10,
                top: -6,
                child: _CountPip(key: HomeNavBar.countKey, text: count),
              )
            else if (isNew)
              const Positioned(right: -16, top: -8, child: NewTabFlag())
            else if (alert)
              const Positioned(right: -4, top: -4, child: AttentionDot()),
            if (selected)
              Positioned(
                right: -6,
                top: -5,
                child: ExcludeSemantics(
                  child: GameIcon.asset(UiIcon.closeTab, size: 10),
                ),
              ),
          ],
        ),
        const SizedBox(height: 2),
        ExcludeSemantics(
          excluding: selected,
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: GameTheme.body(
              size: GameTheme.typeHint,
              color: selected
                  ? GameTheme.toggleOnText
                  : isNew
                  ? GameTheme.torchHot
                  : GameTheme.parchment,
            ),
          ),
        ),
      ],
    );
    final anchor = switch (route) {
      MenuRoute.gear => TutorialAnchor.heroes,
      MenuRoute.shop => TutorialAnchor.shop,
      MenuRoute.map => TutorialAnchor.map,
      MenuRoute.essence => TutorialAnchor.essence,
      _ => null,
    };
    if (anchor == null) return face;
    return TutorialSpot(id: anchor, child: face);
  }

  bool _alert(MenuRoute route) {
    final alerts = this.alerts;
    if (alerts == null) return false;
    final mark = switch (route) {
      MenuRoute.gear => alerts.gear,
      MenuRoute.shop => alerts.shop,
      MenuRoute.essence => alerts.essence,
      MenuRoute.map => alerts.more,
      _ => MenuAlert.quiet,
    };
    return !mark.isQuiet;
  }

  Widget _button({
    required String label,
    required String semantics,
    required bool selected,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return WebClickScope(
      label: label,
      onPressed: onTap,
      child: Semantics(
        button: true,
        selected: selected,
        label: semantics,
        explicitChildNodes: selected,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: GameTheme.minTouch),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              // The frame paints over the slot so the label keeps its width.
              decoration: BoxDecoration(
                // Lit plum face on the open tab (dusk palette, F045).
                gradient: selected
                    ? const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          GameTheme.toggleOnShine,
                          GameTheme.toggleOnTop,
                          GameTheme.toggleOnBottom,
                        ],
                        stops: [0, 0.08, 1],
                      )
                    : null,
                borderRadius: BorderRadius.circular(GameTheme.radiusSm),
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(GameTheme.radiusSm),
                border: Border.all(
                  color: selected
                      ? GameTheme.toggleOnAccent
                      : Colors.transparent,
                  width: 1,
                ),
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CountPip extends StatelessWidget {
  const _CountPip({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        constraints: const BoxConstraints(minWidth: 14, minHeight: 14),
        padding: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          color: GameTheme.hudHpDamage,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: GameTheme.ink, width: 1),
        ),
        alignment: Alignment.center,
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GameTheme.hint(
            color: GameTheme.parchment,
          ).copyWith(height: 1.0),
        ),
      ),
    );
  }
}
