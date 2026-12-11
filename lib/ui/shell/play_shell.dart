import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/chase_dispatcher.dart';
import '../../core/first_power_moment.dart';
import '../../core/game_director.dart';
import '../../core/hub_chase.dart';
import '../../core/hub_primary_cta.dart';
import '../../core/keystone.dart';
import '../../core/menu_alerts.dart';
import '../../core/home_layout.dart';
import '../../core/menu_router.dart';
import 'home/home_shell.dart';
import '../confirm_dialogs.dart';
import '../feedback_toast.dart';
import '../first_session_tips.dart';
import '../../models/hero.dart';
import '../../models/vfx_quality.dart';
import '../../visual/lpc/lpc_fight_body_art.dart';
import '../../visual/rig/hero_rig_painter.dart';
import '../hub_screen.dart';
import '../is2_shell.dart';
import 'app_bottom_bar.dart';
import 'drop_moment_plate.dart';
import 'leave_card_dialog.dart';
import 'menu_surface.dart';
import 'wisp_gift_overlay.dart';
import 'play_nav.dart';
import 'save_recovery_gate.dart';

/// Single play-phase owner: hub or dungeon scene, one [MenuSurface], toast,
/// and one shared bottom nav (TT2-style — bar always visible above home).
class PlayShell extends StatefulWidget {
  const PlayShell({super.key, required this.director, required this.router});

  final GameDirector director;
  final MenuRouter router;

  @override
  State<PlayShell> createState() => _PlayShellState();
}

class _PlayShellState extends State<PlayShell> {
  GameDirector get director => widget.director;
  MenuRouter get router => widget.router;
  late bool _inDungeon;

  @override
  void initState() {
    super.initState();
    _inDungeon = director.state.inDungeon;
    router.addListener(_onRouter);
    _syncPause();
    unawaited(_warmHeroArt(director.state.heroes));
  }

  Future<void> _warmHeroArt(Iterable<PartyHero> heroes) async {
    await HeroRigPainter.warmParty(heroes);
    await LpcFightBodyArt.warmLayerBakesForParty(heroes);
  }

  @override
  void didUpdateWidget(covariant PlayShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.router != router) {
      oldWidget.router.removeListener(_onRouter);
      router.addListener(_onRouter);
    }
    final now = director.state.inDungeon;
    if (_inDungeon && !now) {
      router.close();
      final nav = director.takePendingHubNav();
      if (nav != null) router.apply(nav);
    }
    if (!_inDungeon && now) {
      unawaited(_warmHeroArt(director.state.heroes));
    }
    if (_inDungeon != now) {
      _inDungeon = now;
      _syncPause();
    }
  }

  @override
  void dispose() {
    router.removeListener(_onRouter);
    director.setUiPaused(false);
    super.dispose();
  }

  void _onRouter() {
    _syncPause();
    if (mounted) setState(() {});
  }

  void _syncPause() {
    final home = director.state.homeLayout == HomeLayout.home;
    final menuPauses =
        router.isOpen && !(home && router.route == MenuRoute.gold);
    director.setUiPaused(menuPauses && director.state.inDungeon);
    director.setWispMenuPaused(router.isOpen);
  }

  void _leaveDungeon() {
    router.close();
    director.leaveDungeon();
  }

  void _openMenuFeel(VoidCallback open) {
    final state = director.state;
    final wasOpen = router.isOpen;
    open();
    if (!wasOpen &&
        router.isOpen &&
        state.inDungeon &&
        !state.isPartyDefeated) {
      director.showToast('Fight paused in menu — close to resume', life: 1.6);
    }
  }

  void _dismissCoachTab(MenuRoute dest) {
    switch (dest) {
      case MenuRoute.gear:
        director.dismissTip('bag');
      case MenuRoute.gold:
        director.dismissTip('forge');
      case MenuRoute.essence:
        director.dismissTip('sanctuary');
      default:
        break;
    }
  }

  (MenuRoute?, String?) _coachTab() {
    final hint = FirstSessionTips.active(
      director.state,
      inDungeon: director.state.inDungeon,
      router: router,
    );
    if (hint == null) return (null, null);
    final route = switch (hint.target) {
      CoachTarget.gear || CoachTarget.kit => MenuRoute.gear,
      CoachTarget.gold => MenuRoute.gold,
      CoachTarget.essence => MenuRoute.essence,
      CoachTarget.enter ||
      CoachTarget.godhand ||
      CoachTarget.farmPush ||
      CoachTarget.fightLayout =>
        null,
    };
    if (route == null) return (null, null);
    return (route, hint.line);
  }

  bool _suppressBarReason(String reason) {
    final toast = director.toast;
    if (toast == null || toast.isEmpty || reason.isEmpty) return false;
    if (toast == reason) return true;
    final t = toast.toLowerCase();
    final r = reason.toLowerCase();
    if (t.contains(r) || r.contains(t)) return true;
    return false;
  }

  Widget _bottomBar() {
    final state = director.state;
    final (coachRoute, coachLine) = _coachTab();
    final coachMotion =
        state.vfxQuality != VfxQuality.minimal;
    if (state.inDungeon) {
      final graph = DestinationGraph.dungeon(state);
      return AppBottomBar(
        alerts: MenuAlerts.forDungeon(state),
        route: router.route,
        destinations: graph.destinations,
        showReason: true,
        suppressReason: _suppressBarReason,
        coachRoute: coachRoute,
        coachLine: coachLine,
        coachPulseEnabled: coachMotion,
        onSelect: (dest) => _openMenuFeel(() {
          _dismissCoachTab(dest);
          if (dest == MenuRoute.more) {
            final chase = HubChase.forState(state);
            // Claimables win — don't reopen last CRAFT farm session.
            if (chase.kind == HubChaseKind.claimMissions ||
                chase.kind == HubChaseKind.claimDailyVault) {
              if (router.route == MenuRoute.more) {
                router.close();
              } else {
                router.open(
                  MenuRoute.more,
                  more: chase.kind == HubChaseKind.claimMissions
                      ? MoreSection.quests
                      : MoreSection.info,
                );
              }
              return;
            }
          }
          router.toggle(dest);
        }),
        onLeave: () {
          if (state.isPartyDefeated) {
            director.hubAfterWipe();
            return;
          }
          if (director.spatial?.awaitingExit == true) {
            if (router.isOpen) router.close();
            _leaveDungeon();
            return;
          }
          if (router.isOpen) router.close();
          confirmLeaveDungeon(
            context,
            _leaveDungeon,
            state: state,
            floorCleared: director.spatial?.awaitingExit == true,
            keystoneActive: state.keystoneRunActive,
            keyTimer: state.keystoneRunActive
                ? Keystone.formatTimer(state.keystoneTimerMs)
                : null,
          );
        },
      );
    }
    final chase = HubChase.forState(state);
    final chasePlan = ChaseDispatcher.plan(chase, state: state);
    final enterPrimary =
        chase.urgency != HubChaseUrgency.ready &&
        (chasePlan.op == ChaseOp.enter ||
            chasePlan.op == ChaseOp.enterKey ||
            HubPrimaryCta.isEnterFamilyLabel(chasePlan.label));
    return AppBottomBar(
      alerts: MenuAlerts.forHub(
        state,
        chaseKind: chase.kind,
        urgency: chase.urgency,
        enterPrimary: enterPrimary,
      ),
      route: router.route,
      destinations: DestinationGraph.hub(state).destinations,
      // The enter button is the job. A forge ticker on the tabs fights it.
      showReason: !enterPrimary,
      suppressReason: _suppressBarReason,
      coachRoute: coachRoute,
      coachLine: coachLine,
      coachPulseEnabled: coachMotion,
      onSelect: (dest) {
        _dismissCoachTab(dest);
        if (dest == MenuRoute.more) {
          // Claimables win — don't reopen last CRAFT farm session.
          if (chase.kind == HubChaseKind.claimMissions ||
              chase.kind == HubChaseKind.claimDailyVault) {
            if (router.route == MenuRoute.more) {
              router.close();
            } else {
              router.open(
                MenuRoute.more,
                more: chase.kind == HubChaseKind.claimMissions
                    ? MoreSection.quests
                    : MoreSection.info,
              );
            }
            return;
          }
        }
        router.toggle(dest);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final inDungeon = director.state.inDungeon;
    final noticeAlign = inDungeon
        ? (router.isOpen
              ? const Alignment(0, -0.28)
              // Under the place line and the action row, not across them.
              : Alignment(0, director.celebrating ? -0.55 : -0.62))
        : const Alignment(0, -0.55);
    final dropMoment = director.dropMoment;
    final tipsAndMenus = <Widget>[
      if (!router.isOpen || inDungeon) FirstSessionTips(director: director),
      if (dropMoment != null && !router.isOpen)
        Positioned.fill(
          child: DropMomentPlate(
            moment: dropMoment,
            progress: director.dropMomentProgress,
            reducedVfx: director.state.vfxQuality.reduced,
          ),
        ),
      MenuSurface(director: director, router: router),
      if (director.toast != null && !(inDungeon && !router.isOpen))
        Positioned.fill(
          child: FeedbackToast(
            message: director.toast!,
            kind: director.noticeKind,
            pop: director.powerMoment,
            maxLines: inDungeon ? 2 : 3,
            alignment: noticeAlign,
          ),
        ),
    ];

    final atRoot = !router.isOpen && router.homeDepth == 0;
    // B1: backing out at the root opens the leave card (town or cave).
    final leaveCardOnBack =
        director.state.homeLayout == HomeLayout.home && atRoot;

    return _withRecoveryGate(
      PopScope(
        canPop: atRoot && !leaveCardOnBack,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (leaveCardOnBack) {
            director.showToast('Press back again to exit', life: 2);
            unawaited(showLeaveCard(context, director));
            return;
          }
          router.back();
        },
        child: director.state.homeLayout == HomeLayout.home
            ? PlayNav(
                router: router,
                onEnterDungeon: (id) {
                  router.close();
                  director.enterDungeon(dungeonId: id);
                },
                child: ListenableBuilder(
                  listenable: director,
                  builder: (context, _) {
                    // A1: the first-power banner also shows over the cave
                    // fight, where HOME has no toast row of its own.
                    final showToast = FirstPowerMoment.homeShellShows(
                      hasToast: director.toast != null,
                      inDungeon: inDungeon,
                      routerOpen: router.isOpen,
                      power: director.powerMoment,
                    );
                    final overFight = inDungeon && !router.isOpen;
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        HomeShell(
                          director: director,
                          router: router,
                          onLeave: () {
                    if (director.state.isPartyDefeated) {
                      director.hubAfterWipe();
                      return;
                    }
                    if (director.spatial?.awaitingExit == true) {
                      if (router.isOpen) router.close();
                      _leaveDungeon();
                      return;
                    }
                    if (router.isOpen) router.close();
                    confirmLeaveDungeon(
                      context,
                      _leaveDungeon,
                      state: director.state,
                      floorCleared: director.spatial?.awaitingExit == true,
                      keystoneActive: director.state.keystoneRunActive,
                      keyTimer: director.state.keystoneRunActive
                          ? Keystone.formatTimer(director.state.keystoneTimerMs)
                          : null,
                    );
                          },
                        ),
                        if (showToast)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: FeedbackToast(
                                message: director.toast!,
                                kind: director.noticeKind,
                                pop: director.powerMoment,
                                maxLines: inDungeon ? 2 : 3,
                                alignment: overFight
                                    ? const Alignment(
                                        0,
                                        FirstPowerMoment.homeFightAlignY,
                                      )
                                    : noticeAlign,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              )
            : PlayNav(
                router: router,
                onEnterDungeon: (id) {
                  router.close();
                  director.enterDungeon(dungeonId: id);
                },
                // Dungeon: map full-bleed under the bottom bar; menus stay above it.
                // Hub: bar sits below the scene (World Path must not hide under tabs).
                child: inDungeon
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          Is2Shell(
                            director: director,
                            router: router,
                            pulse: 0.5,
                            onLeaveDungeon: _leaveDungeon,
                          ),
                          Column(
                            children: [
                              Expanded(
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    ...tipsAndMenus,
                                    WispGiftOverlay(director: director),
                                  ],
                                ),
                              ),
                              ListenableBuilder(
                                listenable: router,
                                builder: (context, _) => _bottomBar(),
                              ),
                            ],
                          ),
                        ],
                      )
                    : Column(
                        children: [
                          Expanded(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                IgnorePointer(
                                  ignoring: router.isOpen,
                                  child: HubScreen(
                                    director: director,
                                    router: router,
                                    onEnterDungeon: (id) {
                                      router.close();
                                      director.enterDungeon(dungeonId: id);
                                    },
                                  ),
                                ),
                                ...tipsAndMenus,
                              ],
                            ),
                          ),
                          ListenableBuilder(
                            listenable: router,
                            builder: (context, _) => _bottomBar(),
                          ),
                        ],
                      ),
              ),
      ),
    );
  }

  /// Why here: play is the only screen after boot, for both layouts.
  /// How the player finds it: it covers that screen until RETRY finishes.
  Widget _withRecoveryGate(Widget child) {
    if (!director.saveRecoveryBlocked) return child;
    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(child: child),
        SaveRecoveryGate(
          message: director.saveRecoveryMessage,
          onRetry: director.retrySaveRecovery,
          onExport: director.saveRecoveryAmbiguous
              ? () async {
                  final text = await director.exportRecoveryRecords();
                  await Clipboard.setData(ClipboardData(text: text));
                  director.showToast(
                    'Recovery records copied. Nothing was deleted.',
                    life: 2.8,
                  );
                }
              : null,
          safeSlots: director.safeRecoverySlots,
          onOpenSlot: (slot) async {
            final opened = await director.openSafeRecoverySlot(slot);
            if (opened == RecoverySlotOpen.ready) {
              director.ensureCombatLoop();
            }
          },
        ),
      ],
    );
  }
}
