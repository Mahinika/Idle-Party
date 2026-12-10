import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/chase_contract.dart';
import '../../../core/chase_dispatcher.dart';
import '../../../core/film_capture_gate.dart';
import '../../../core/film_runtime.dart';
import '../../../core/first_climb_coach.dart';
import '../../../core/return_week.dart';
import '../../../core/game_director.dart';
import '../../../core/game_logic.dart';
import '../../../core/game_state.dart';
import '../../../core/hub_chase.dart';
import '../../../core/menu_alerts.dart';
import '../../../core/menu_router.dart';
import '../../../core/new_tab_mark.dart';
import '../../../core/remote_tune.dart';
import '../../../core/tutorial_machine.dart';
import '../../first_session_tips.dart';
import '../../game_icon.dart';
import '../../game_theme.dart';
import '../../loot_glow_layer.dart';
import '../../web_click_bridge.dart';
import '../live_event_strip.dart';
import '../../hub/hub_ranks.dart';
import '../rank_change_strip.dart';
import '../level_up_strip.dart';
import '../power_pulse_strip.dart';
import '../menu_surface.dart';
import 'director_select.dart';
import 'fight_seam.dart';
import 'fight_viewport.dart';
import 'home_gold_dock.dart';
import 'home_nav_bar.dart';
import 'home_prompts.dart';
import 'nav_clearance.dart';
import 'home_top_bar.dart';
import 'town_viewport.dart';
import 'upgrade_panel.dart';
import '../tutorial_overlay.dart';
import '../tutorial_spot.dart';

/// Fight-first shell. Out of the cave the party rests in town.
class HomeShell extends StatefulWidget {
  /// BACK strip above the nav (tests check it clears the FIGHT button).
  static const backRowKey = ValueKey('home-back-row');

  /// Capture builds with HIDE HUD on: no top bar, seam, panel, prompts, or
  /// nav. Always false on Play builds (compile-time gate).
  static bool get filmCleanFrame => filmCaptureActive && FilmRuntime.hudHidden;

  /// The town card's one big button label (same rule as [TownViewport]).
  static String townCtaLabel(GameState state) =>
      ChaseDispatcher.plan(HubChase.forState(state), state: state).label ??
      'ENTER';

  /// True when a town coach line points somewhere the big button does not,
  /// or repeats its claim (polish7 P012).
  static bool coachDisagreesWithTownCta(String? line, GameState state) {
    if (line == null || line.isEmpty) return false;
    final cta = townCtaLabel(state).toUpperCase();
    final text = line.toUpperCase();
    if (text.startsWith('TAP ENTER') && !cta.startsWith('ENTER')) return true;
    if (cta.startsWith('CLAIM') && text.startsWith('CLAIM')) return true;
    return false;
  }

  const HomeShell({
    super.key,
    required this.director,
    required this.router,
    required this.onLeave,
  });

  final GameDirector director;
  final MenuRouter router;
  final VoidCallback onLeave;

  @override
  State<HomeShell> createState() => _HomeShellState();

  /// Global y of the bottom of the HUD (top bar + climb row), or null outside
  /// a home shell. Sheets opened from the rails start here so the HUD stays
  /// on screen, like the menu panels (audit F048).
  static double? topChromeBottom(BuildContext context) {
    final st = context.findAncestorStateOfType<_HomeShellState>();
    final box = st?._topChromeKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return null;
    return box.localToGlobal(Offset(0, box.size.height)).dy;
  }
}

class _HomeShellState extends State<HomeShell> {
  GameDirector get director => widget.director;
  MenuRouter get router => widget.router;
  HomeGoldPanel _goldFocus = HomeGoldPanel.forge;
  int _goldFocusGen = 0;
  bool _farmPushSeamAcked = false;
  final GlobalKey _topChromeKey = GlobalKey();
  bool _wasInDungeon = false;
  DateTime? _fightTapMuteUntil;
  Timer? _fightTapMuteTimer;

  static const Duration _postEntryTapMute = Duration(milliseconds: 350);

  @override
  void initState() {
    super.initState();
    _wasInDungeon = director.state.inDungeon;
    router.addListener(_onRouter);
    director.addListener(_onDirector);
  }

  @override
  void didUpdateWidget(HomeShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    // pumpWidget reuses this State. Keep listening to the router and
    // director the shell is showing now.
    if (oldWidget.router != widget.router) {
      oldWidget.router.removeListener(_onRouter);
      widget.router.addListener(_onRouter);
    }
    if (oldWidget.director != widget.director) {
      oldWidget.director.removeListener(_onDirector);
      widget.director.addListener(_onDirector);
      _wasInDungeon = director.state.inDungeon;
    }
  }

  @override
  void dispose() {
    _fightTapMuteTimer?.cancel();
    director.removeListener(_onDirector);
    router.removeListener(_onRouter);
    super.dispose();
  }

  void _onDirector() {
    final inDungeon = director.state.inDungeon;
    if (!_wasInDungeon && inDungeon) {
      _armFightTapMute();
    }
    _wasInDungeon = inDungeon;
  }

  void _armFightTapMute() {
    final until = DateTime.now().add(_postEntryTapMute);
    _fightTapMuteTimer?.cancel();
    if (mounted) {
      setState(() => _fightTapMuteUntil = until);
    } else {
      _fightTapMuteUntil = until;
    }
    _fightTapMuteTimer = Timer(_postEntryTapMute, () {
      if (!mounted) return;
      if (_fightTapMuteUntil == until) {
        setState(() => _fightTapMuteUntil = null);
      }
    });
  }

  bool get _fightTapsMuted =>
      _fightTapMuteUntil != null &&
      DateTime.now().isBefore(_fightTapMuteUntil!);

  void _onRouter() {
    // Opening ESSENCE, MAP or SHOP clears its "NEW!" flag for good.
    final opened = router.route;
    if (NewTabMark.routes.contains(opened)) {
      final id = NewTabMark.tipId(opened);
      if (!director.state.seenTips.contains(id)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          director.dismissTip(id);
        });
      }
    }
    // In the cave GOLD is the dock under the fight, not a destination.
    // In town MARKET is a real GoldDock overlay (listings), so leave it open.
    if (router.route == MenuRoute.gold && director.state.inDungeon) {
      final panel = router.goldPanel == GoldPanel.market
          ? HomeGoldPanel.market
          : HomeGoldPanel.forge;
      _goldFocus = panel;
      _goldFocusGen++;
      router.close();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final state = director.state;
        final split = state.inDungeon && !state.homePanelFull;
        if (split || router.route != MenuRoute.none) return;
        showHomeGoldSheet(
          context,
          director: director,
          router: router,
          initialPanel: panel,
        );
      });
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final composed = GameTheme.composeTextScaler(
      platform: mq.textScaler,
      gameScale: director.state.uiTextScale,
    );
    return MediaQuery(
      data: mq.copyWith(textScaler: composed),
      child: Builder(builder: (context) => _buildShell(context)),
    );
  }

  static String _rankMonthKey(GameState state) {
    final season = state.metaDepth.leaderboardSeasonKey;
    return season.isNotEmpty
        ? season
        : GameLogic.isoMonthKey(DateTime.now().toUtc());
  }

  Widget _buildShell(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final state = director.state;
    final route = router.route;
    final interceptGold = state.inDungeon && route == MenuRoute.gold;
    final sheet = route != MenuRoute.none && !interceptGold;
    final townSquare = RemoteTune.townSquareActive(state.inDungeon);
    // Capture builds only (Shorts): HIDE HUD leaves nothing but the cave.
    final film = HomeShell.filmCleanFrame;
    final showPanel =
        !film && !sheet && (state.inDungeon || !RemoteTune.townEnabled);
    final full = state.homePanelFull;
    // OS text above the app cap on a short phone: drop the split town
    // strip so the cave and nav stay inside the viewport (audit P010).
    final crampedFight =
        showPanel &&
        !full &&
        textScale > GameTheme.typeScaleMax &&
        MediaQuery.sizeOf(context).height < 820;
    final panelFull = full || crampedFight;
    final alerts = MenuAlerts.forHub(
      state,
      chaseKind: HubChase.forState(state).kind,
    );
    if (showPanel) _ackFarmPushSeamTip(state);
    return Material(
      color: GameTheme.stoneDeep,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Column(
            children: [
              if (!film)
                Column(
                  key: _topChromeKey,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TutorialSpot(
                      id: TutorialAnchor.hud,
                      child: HomeTopBar(director: director, router: router),
                    ),
                    _climbRow(state, sheet: sheet),
                    // Remote Config gold event. Paints nothing when off.
                    if (!sheet) const LiveEventStrip(compact: true),
                    // Power went up (gear, level, TRAIN): a few seconds only.
                    if (!sheet)
                      PowerPulseStrip(director: director, compact: true),
                    // A hero leveled up: short banner with a gold flash.
                    if (!sheet) LevelUpStrip(director: director, compact: true),
                    // Play board rank moved since last launch. Once a session.
                    if (!sheet)
                      RankChangeStrip(
                        director: director,
                        compact: true,
                        monthKey: _rankMonthKey(state),
                        onOpen: () => openHubRanksSheet(context, director),
                      ),
                  ],
                ),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Column(
                      children: [
                        Expanded(
                          flex: showPanel
                              ? (panelFull
                                    ? 1
                                    : () {
                                        final h = MediaQuery.sizeOf(
                                          context,
                                        ).height;
                                        final large =
                                            textScale >
                                            GameTheme.typeScaleMax - 0.01;
                                        if (!large) return 3;
                                        if (h < 680) return 1;
                                        if (h < 800) return 2;
                                        return 3;
                                      }())
                              : 5,
                          child: RepaintBoundary(
                            child: townSquare
                                ? NavClearance(
                                    bottom: HomeNavBar.fightOverhang(context),
                                    child: TownViewport(
                                      director: director,
                                      router: router,
                                    ),
                                  )
                                : FightViewport(
                                    director: director,
                                    router: router,
                                    onLeave: widget.onLeave,
                                    controls: showPanel,
                                  ),
                          ),
                        ),
                        if (showPanel)
                          IgnorePointer(
                            ignoring: _fightTapsMuted,
                            child: FightSeam(
                              director: director,
                              router: router,
                              onLeave: widget.onLeave,
                              // Town off out of the cave: rails replace buildings.
                              hideRails:
                                  panelFull &&
                                  (state.inDungeon || RemoteTune.townEnabled),
                            ),
                          ),
                        if (showPanel && !panelFull)
                          Expanded(
                            flex: 2,
                            child: RepaintBoundary(
                              child: DirectorSelect<int>(
                                director: director,
                                select: (s) => s.gold + s.essence,
                                builder: (context, _) => IgnorePointer(
                                  ignoring: _fightTapsMuted,
                                  child: NavClearance(
                                    bottom: HomeNavBar.fightOverhang(context),
                                    child: UpgradePanel(
                                      director: director,
                                      router: router,
                                      focusPanel: _goldFocus,
                                      focusGeneration: _goldFocusGen,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (showPanel && panelFull && full)
                          HomeGoldDock(director: director, router: router),
                      ],
                    ),
                    if (sheet) _sheet(),
                    const IgnorePointer(child: SizedBox.shrink()),
                    if (!film)
                      HomePromptHost(director: director, router: router),
                    const LootGlowLayer(),
                  ],
                ),
              ),
              if (_showBack && !film) _backRow(),
              if (!film)
                HomeNavBar(
                  state: state,
                  router: router,
                  alerts: alerts,
                  onTownFight: state.inDungeon
                      ? null
                      : () {
                          final zoneId = GameLogic.recommendedDungeonId(state);
                          if (!ChaseDispatcher.zoneUnlocked(state, zoneId)) {
                            return;
                          }
                          router.close();
                          director.enterDungeon(dungeonId: zoneId);
                        },
                ),
            ],
          ),
          TutorialOverlay(director: director, router: router),
        ],
      ),
    );
  }

  /// First fight and first vault claim. One line, and CLAIM while the
  /// party is still in the cave. Camp already has CLAIM VAULT.
  Widget _climbRow(GameState state, {required bool sheet}) {
    // Shorts never show tutorial or coach lines (capture builds only).
    if (filmCaptureActive) return const SizedBox.shrink();
    final climb = FirstClimbCoach.line(state, inDungeon: state.inDungeon);
    // A tutorial card replaces the session tip so the town column still
    // fits. The first-climb line stays, so "Boss on floor 2." is on screen.
    if (TutorialPresenter.card(state) != null && climb == null) {
      return const SizedBox.shrink();
    }
    // Keep this row mounted while the first climb is on screen. Removing it
    // in the same build that opens PARTY marks the top bar dirty.
    if (sheet &&
        (climb == null ||
            (climb.contains('Tap ENTER') && climb.contains('ENTER')))) {
      return const SizedBox.shrink();
    }
    final goal = ChaseContract.goalLine(state, inDungeon: state.inDungeon);
    final rawBack = climb == null && ReturnWeek.active(state)
        ? ReturnWeek.coachLine(state)
        : null;
    final backLine = rawBack != null && rawBack == goal ? null : rawBack;
    // The town card owns "Tomorrow: …". This row is the sky above town.
    final back = backLine != null && backLine.startsWith('Tomorrow:')
        ? null
        : backLine;
    final recovery = !state.inDungeon && climb == null
        ? TutorialPresenter.recovery(state, router: router)
        : null;
    final tip =
        !state.inDungeon && climb == null && back == null && recovery == null
        ? FirstSessionTips.active(state, inDungeon: false, router: router)
        : null;
    final text =
        climb ??
        recovery?.text ??
        back ??
        (tip == null ? null : FirstSessionTips.displayLine(tip, state));
    // The top bar already paints this chase title. A second copy steals
    // rows from the cave. A real first-climb tip stays, even when it matches.
    final duplicateCoach = climb == null && _duplicatesChaseLine(text, state);
    // In town the coach must agree with the one big button (polish7 P012):
    // no "Tap ENTER." over CLAIM VAULT, no "Claim …" over a CLAIM button.
    final offCta =
        climb == null &&
        RemoteTune.townSquareActive(state.inDungeon) &&
        HomeShell.coachDisagreesWithTownCta(text, state);
    var shown = duplicateCoach || offCta ? null : text;
    final vaultReadyInCave =
        state.inDungeon && GameLogic.canClaimDailyVault(state);
    // In-cave claim lives on the fight seam VAULT chip, not over the floor.
    if (vaultReadyInCave ||
        (shown != null && shown.toUpperCase().contains('CLAIM'))) {
      shown = null;
    }
    if (shown == null) return const SizedBox.shrink();
    final line = shown;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        8,
        0,
        8,
        textScale > GameTheme.typeScaleMax ? 0 : 2,
      ),
      child: Text(
        line,
        maxLines: textScale >= 2 ? 1 : 2,
        overflow: TextOverflow.ellipsis,
        style: GameTheme.hint(color: GameTheme.torchHot),
      ),
    );
  }

  // BACK only when it goes somewhere the header CLOSE does not; on KEY it
  // just closed the sheet, a third exit next to CLOSE and FIGHT (F009).
  bool get _showBack => router.homeAtSub;

  /// Full-width strip with BACK at the left edge: the raised round FIGHT
  /// sits in the middle of the nav right below, and a centred pill landed
  /// on top of it.
  Widget _backRow() {
    return Material(
      key: HomeShell.backRowKey,
      color: GameTheme.panel,
      child: Align(
        alignment: Alignment.centerLeft,
        child: WebClickScope(
          label: 'BACK',
          onPressed: router.back,
          child: Semantics(
            button: true,
            label: 'BACK',
            child: InkWell(
              onTap: router.back,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: GameTheme.minTouch,
                  minHeight: GameTheme.minTouch,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GameIcon.glyph(UiGlyph.prev, size: 14),
                      const SizedBox(width: 6),
                      Text(
                        'BACK',
                        style: GameTheme.readable(color: GameTheme.parchment),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sheet() {
    return MenuSurface(director: director, router: router, home: true);
  }

  void _ackFarmPushSeamTip(GameState state) {
    if (_farmPushSeamAcked || !state.inDungeon) return;
    final tip = FirstSessionTips.active(state, inDungeon: true);
    if (tip?.id != 'farm_push') return;
    if (state.seenTips.contains('farm_push')) {
      _farmPushSeamAcked = true;
      return;
    }
    _farmPushSeamAcked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      director.dismissTip('farm_push');
    });
  }

  bool _duplicatesChaseLine(String? text, GameState state) {
    if (text == null) return false;
    final chaseTitle = HubChase.forState(state).title;
    if (text == chaseTitle) return true;
    if (chaseTitle.isNotEmpty && text.contains(chaseTitle)) return true;
    final cave = chaseTitle.split(' · ').first.trim();
    if (cave.isNotEmpty && text.startsWith(cave)) return true;
    return false;
  }
}
