import 'package:flutter/material.dart';

import '../../../core/chase_contract.dart';
import '../../../core/first_climb_coach.dart';
import '../../../core/game_director.dart';
import '../../../core/game_logic.dart';
import '../../../core/hub_chase.dart';
import '../../../core/keystone.dart';
import '../../../core/game_state.dart';
import '../../../core/gold_income.dart';
import '../../../core/home_layout.dart';
import '../../../core/menu_alerts.dart';
import '../../../core/menu_router.dart';
import '../../../core/nav_copy.dart';
import '../../../core/nav_intent.dart';
import '../../../core/party_meter.dart';
import '../dungeon_target_hud.dart';
import '../dungeon_top_hud.dart';
import '../../chunky_face.dart';
import '../../game_icon.dart';
import '../../game_theme.dart';
import '../tutorial_spot.dart';
import '../../hub/hub_header.dart';
import '../../menu_chrome.dart';
import '../../web_click_bridge.dart';
import '../shell_common.dart';
import 'director_select.dart';
import 'home_catalog.dart';
import 'al_ascension_sheet.dart';
import 'floor_jump_sheet.dart';
import 'hud_pills.dart';
import 'gold_count_pop.dart';

/// Spoken label for the gold capsule (decorative numbers live under
/// [ExcludeSemantics] on [HudPill]).
String goldPillSemanticsLabel(
  GameState state, {
  required int perMin,
  required bool tightWallet,
}) {
  final amount = formatGold(state.gold);
  var label = 'Gold, $amount';
  if (perMin > 0 && !tightWallet) {
    label += ', +${GoldIncome.perMinuteLabel(perMin)} per minute';
  }
  return label;
}

double _hudTextWidth(String text, TextStyle style, TextScaler scaler) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  return painter.width;
}

/// AL, essence, gold, a context currency, speed, and MENU.
class HomeTopBar extends StatelessWidget {
  const HomeTopBar({super.key, required this.director, required this.router});

  final GameDirector director;
  final MenuRouter router;

  /// AL and essence pills wait until either means something: first ascend,
  /// first essence, or first boss. A new save does not open on two zeros.
  static bool showsMetaPills(GameState s) =>
      s.ascensionLevel > 0 || s.essence > 0 || s.bossVictories > 0;

  /// AL 0 stays hidden; essence visibility follows [showsMetaPills].
  static bool showsAlPill(GameState s) => s.ascensionLevel >= 1;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: router,
      builder: (context, _) {
        return DirectorSelect<String>(
          director: director,
          select: (s) {
            final chase = HubChase.forState(s).title;
            return '${s.ascensionLevel}|${s.essence}|${s.gold}|${s.combatPace}|'
                '${s.bossVictories}|'
                '${s.metaDepth.adTickets}|${s.metaDepth.cinders}|'
                '${s.metaDepth.embers}|${s.hardmodeLevel}|$chase|'
                '${s.keystoneRunActive}|${s.keystoneTimerMs}|'
                '${s.inDungeon}|${s.currentRoom.floorNumber}|'
                '${GoldIncome.hubGoldPerMinute(s)}|'
                '${HomeCatalog.townMenuBadge(s, director, menuOpen: router.isOpen && router.route == MenuRoute.more)}';
          },
          builder: (context, state) =>
              _bar(context, state, router.route, router.essencePanel),
        );
      },
    );
  }

  Widget _bar(
    BuildContext context,
    GameState state,
    MenuRoute route,
    EssencePanel essencePanel,
  ) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final compactTop = state.homeLayout == HomeLayout.home && state.inDungeon;
    final shortViewport = MediaQuery.sizeOf(context).height < 680;
    final tightWallet =
        !state.inDungeon &&
        shortViewport &&
        textScale >= GameTheme.typeScaleMax - 0.01;
    final chaseHub = HubChase.forState(state);
    final questReady = chaseHub.kind == HubChaseKind.claimMissions;
    final goal = questReady
        ? null
        : ChaseContract.goalLine(state, inDungeon: state.inDungeon);
    final climbCoach = FirstClimbCoach.line(state, inDungeon: state.inDungeon);
    final vaultClaimInCave =
        state.inDungeon && GameLogic.canClaimDailyVault(state);
    final showBarGoal =
        goal != null &&
        goal.isNotEmpty &&
        !vaultClaimInCave &&
        climbCoach != goal &&
        !(compactTop && climbCoach != null);
    final chase = showBarGoal ? NavCopy.playerText(goal, HomeLayout.home) : '';
    // Split fight: the plate kicker already names the zone and gate job.
    final suppressDungeonChase =
        compactTop &&
        state.inDungeon &&
        !state.isPartyDefeated &&
        !director.awaitingWipeChoice;
    final third = _third(context, state, route, essencePanel);
    final perMin = GoldIncome.hubGoldPerMinute(state);
    final fast = state.combatPace >= 2;
    final goldHasSub = perMin > 0;
    final alSub = alPillSubLine(state);
    final showMeta = HomeTopBar.showsMetaPills(state);
    final showMetaPills =
        showMeta && !(compactTop && textScale > GameTheme.typeScaleMax);
    final menuCaption = textScale <= GameTheme.typeScaleMax;
    final menuCaptionTight = textScale <= 1.1;
    final tightChrome = compactTop && textScale > 1.9;
    final chromeInset = textScale > GameTheme.typeScaleMax ? 6.0 : 8.0;
    // Town has no quick rail (F100): SCROLLS / POUCH / UPDATE wait in MENU,
    // so their red dot moves onto the MENU button.
    final menuDot = HomeCatalog.townMenuBadge(
      state,
      director,
      menuOpen: router.isOpen && router.route == MenuRoute.more,
    );
    // Stone fills the cutout. The words start below it.
    final topInset = MenuChrome.systemTopInset(context);
    return Material(
      color: GameTheme.stoneDeep,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          chromeInset,
          2 + topInset,
          chromeInset,
          tightChrome ? 0 : (compactTop ? 2 : 4),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (showMetaPills) ...[
                  if (HomeTopBar.showsAlPill(state)) ...[
                    Flexible(
                      flex: 0,
                      fit: FlexFit.loose,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: tightWallet ? 64 : 72,
                        ),
                        child: _tap(
                          label: 'Rebirth Level ${state.ascensionLevel}',
                          onTap: () => showAlAscensionSheet(
                            context,
                            director: director,
                            router: router,
                          ),
                          child: ExcludeSemantics(
                            child: HudPill(
                              icon: UiIcon.ascend,
                              text: 'AL ${state.ascensionLevel}',
                              sub: alSub,
                              edge: GameTheme.levelAccent,
                              reserveSub: goldHasSub && alSub == null,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  _essencePill(context, state, goldHasSub),
                ],
                if (compactTop && state.keystoneRunActive) ...[
                  const SizedBox(width: 4),
                  Text(
                    Keystone.formatTimer(state.keystoneTimerMs),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GameTheme.hint(color: GameTheme.torchHot),
                  ),
                ],
                const SizedBox(width: 4),
                Expanded(
                  child: _tap(
                    label: goldPillSemanticsLabel(
                      state,
                      perMin: perMin,
                      tightWallet: tightWallet,
                    ),
                    onTap: () => _openGold(context, state),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ExcludeSemantics(
                        child: GoldCountPop(
                          gold: state.gold,
                          child: HudPill(
                            icon: UiIcon.gold,
                            text: formatGold(state.gold),
                            sub: perMin > 0 && !tightWallet
                                ? '+${GoldIncome.perMinuteLabel(perMin)}'
                                : null,
                            edge: GameTheme.buyGoldBottom,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (third != null && !compactTop) ...[
                  const SizedBox(width: 4),
                  _tap(
                    label: '${third.$1}, ${third.$2}',
                    onTap: third.$3,
                    child: ExcludeSemantics(
                      child: HudPill(
                        icon: third.$4,
                        text: third.$2,
                        reserveSub: goldHasSub,
                      ),
                    ),
                  ),
                ],
                if (state.inDungeon) ...[
                  const SizedBox(width: 4),
                  _tap(
                    label: fast ? 'PACE 2×' : 'PACE 1×',
                    onTap: director.cycleCombatPace,
                    child: ChunkyFace(
                      tone: fast ? ChunkyTone.orange : ChunkyTone.stone,
                      minWidth: 40,
                      minHeight: GameTheme.chunkyFaceDense * textScale,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'PACE',
                            maxLines: 1,
                            style: GameTheme.hint(
                              color: fast
                                  ? ChunkyFace.textOn(ChunkyTone.orange)
                                  : GameTheme.parchment,
                            ).copyWith(height: 1),
                          ),
                          Text(
                            fast ? '2×' : '1×',
                            maxLines: 1,
                            style: GameTheme.button(
                              size: GameTheme.typeButtonDense,
                              color: fast
                                  ? ChunkyFace.textOn(ChunkyTone.orange)
                                  : GameTheme.parchment,
                            ).copyWith(height: 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                TutorialSpot(
                  id: TutorialAnchor.menu,
                  child: _tap(
                  label: menuDot ? 'MENU, ready' : 'MENU',
                  onTap: () => router.toggle(MenuRoute.more),
                  child: _withDot(
                    menuDot,
                    ChunkyFace(
                      tone: ChunkyTone.stone,
                      minWidth: 36,
                      minHeight: GameTheme.chunkyFaceDense,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: menuCaption
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GameIcon.asset(UiIcon.menu, size: 14),
                                // At 1.0 the caption stays in a 28 dp slot so
                                // the face keeps its 36 dp minimum. Up to
                                // 1.45 the word is allowed to take its own
                                // width — no FittedBox, no shrink.
                                ExcludeSemantics(
                                  child: menuCaptionTight
                                      ? SizedBox(
                                          width: 28,
                                          child: Text(
                                            'MENU',
                                            maxLines: 1,
                                            softWrap: false,
                                            overflow: TextOverflow.clip,
                                            textAlign: TextAlign.center,
                                            style: GameTheme.hint(
                                              color: GameTheme.parchment,
                                            ).copyWith(height: 1),
                                          ),
                                        )
                                      : Text(
                                          'MENU',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          softWrap: false,
                                          textAlign: TextAlign.center,
                                          style: GameTheme.hint(
                                            color: GameTheme.parchment,
                                          ).copyWith(height: 1),
                                        ),
                                ),
                              ],
                            )
                          : GameIcon.asset(UiIcon.menu, size: 20),
                    ),
                  ),
                ),
                ),
              ],
            ),
            if (compactTop) ...[
              SizedBox(height: textScale > 1.4 ? 0 : 2),
              _DungeonTargetRow(
                director: director,
                router: router,
                state: state,
                questReady: questReady,
                questCount: state.missions.where((m) => m.canClaim).length,
                textScale: textScale,
                onFloorTap: () => showFloorJumpSheet(context, director),
              ),
              if (chase.isNotEmpty &&
                  !suppressDungeonChase &&
                  textScale <= GameTheme.typeScaleMax) ...[
                SizedBox(height: textScale > 1.4 ? 0 : 1),
                Text(
                  chase,
                  maxLines: textScale <= GameTheme.typeScaleMax ? 2 : 1,
                  softWrap: true,
                  overflow: TextOverflow.ellipsis,
                  style: GameTheme.hint(color: GameTheme.parchmentDim),
                ),
              ],
            ] else ...[
              SizedBox(height: textScale > 1.4 ? 0 : 2),
              Row(
                children: [
                  Expanded(
                    child: chase.isEmpty
                        ? const SizedBox.shrink()
                        : Text(
                            chase,
                            maxLines: textScale <= GameTheme.typeScaleMax
                                ? 2
                                : 1,
                            softWrap: true,
                            overflow: TextOverflow.ellipsis,
                            style: GameTheme.hint(
                              color: GameTheme.parchmentDim,
                            ),
                          ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _openGold(BuildContext context, GameState state) {
    final perMin = GoldIncome.hubGoldPerMinute(state);
    showHubIncomeSheet(
      context,
      incomeLine: GoldIncome.perMinuteLabel(perMin),
      // What makes up the rate, not a bare " · Gold" (polish7 P034).
      multiplierLine: GoldIncome.multiplierLine(state),
      displayTitle: '',
      willRank: '',
      collectionScore: 0,
    );
  }

  /// Label, value, tap, icon.
  (String, String, VoidCallback, String)? _third(
    BuildContext context,
    GameState state,
    MenuRoute route,
    EssencePanel essencePanel,
  ) {
    if (route == MenuRoute.shop) {
      return (
        'Tickets',
        formatCount(state.metaDepth.adTickets),
        () => router.open(MenuRoute.shop),
        UiIcon.ticket,
      );
    }
    if (route == MenuRoute.essence) {
      return (
        'Cinders',
        formatCount(state.metaDepth.cinders),
        () {
          if (!router.homeAtSub) router.pushSub();
        },
        UiIcon.cinders,
      );
    }
    if (route == MenuRoute.map) {
      return (
        'Keystones',
        '+${state.hardmodeLevel}',
        () => router.open(MenuRoute.key),
        UiIcon.key,
      );
    }
    return null;
  }

  /// Red dot on the MENU button while a moved rail cell has something ready.
  static const Key menuDotKey = ValueKey('home-top-menu-dot');

  Widget _withDot(bool on, Widget child) {
    if (!on) return child;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          right: -2,
          top: -2,
          child: Container(
            key: menuDotKey,
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: GameTheme.hudHpDamage,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ],
    );
  }

  Widget _essencePill(BuildContext context, GameState state, bool goldHasSub) {
    final unlocked = MenuTabs.showCamp(state);
    final count = formatCount(state.essence);
    final pill = HudPill(
      icon: UiIcon.essence,
      text: count,
      edge: GameTheme.levelAccent,
      reserveSub: goldHasSub,
    );
    final label = 'Essence, $count';
    if (unlocked) {
      return _tap(
        label: label,
        onTap: () => router.open(MenuRoute.essence),
        child: ExcludeSemantics(child: pill),
      );
    }
    return Tooltip(
      message: 'ESSENCE opens at 1st essence',
      child: Semantics(
        label: '$label · locked',
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: GameTheme.minTouch,
            minHeight: GameTheme.minTouch,
          ),
          child: Center(child: pill),
        ),
      ),
    );
  }

  Widget _tap({
    required String label,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return WebClickScope(
      label: label,
      onPressed: onTap,
      child: Semantics(
        button: true,
        label: label,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: GameTheme.minTouch,
              minHeight: GameTheme.minTouch,
            ),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

class _DungeonTargetRow extends StatelessWidget {
  const _DungeonTargetRow({
    required this.director,
    required this.router,
    required this.state,
    required this.questReady,
    required this.questCount,
    required this.textScale,
    required this.onFloorTap,
  });

  final GameDirector director;
  final MenuRouter router;
  final GameState state;
  final bool questReady;
  final int questCount;
  final double textScale;
  final VoidCallback onFloorTap;

  @override
  Widget build(BuildContext context) {
    final floorLabel = 'F${state.currentRoom.floorNumber}';
    const gap = 4.0;
    return ListenableBuilder(
      listenable: director.combatFrame,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final needFull = questReady
              ? MissionClaimChip.layoutWidth(
                  context,
                  questCount,
                  dense: true,
                  compact: false,
                )
              : 0.0;
          final showDps = textScale <= GameTheme.typeScaleMax;
          final scaler = MediaQuery.textScalerOf(context);
          final dpsW = showDps ? _liveDpsWidth(context, scaler) : 0.0;
          final floorText = _hudTextWidth(
            floorLabel,
            GameTheme.hint(color: GameTheme.parchment),
            scaler,
          );
          final floorW = floorText + 18 > GameTheme.minTouch
              ? floorText + 18
              : GameTheme.minTouch;
          final hpText = _hudTextWidth(
            'HP 9999',
            GameTheme.hint(color: GameTheme.parchmentDim),
            scaler,
          );
          // The quest chip shares the HP row. The title strip's minimum
          // is a different line, and the DPS pill is 0 until a hit lands.
          // Compact only when this row cannot hold "QUESTS · n".
          const stripPad = 16.0;
          const hpBarSliver = 12.0;
          const kickerGap = 4.0;
          final kickerShown =
              !state.isPartyDefeated &&
              !director.awaitingWipeChoice &&
              director.spatial != null;
          // The kicker is flex 2 and the HP cluster is flex 1, so the
          // number only receives a third of the space left after the chips.
          final hpSlot = hpBarSliver + 6 + hpText;
          final hpMin = kickerShown ? hpSlot * 3 : hpSlot;
          var fixed = gap + floorW + gap + dpsW;
          if (questReady) fixed += gap + needFull;
          final inner = constraints.maxWidth - stripPad;
          final compactQuest =
              questReady && hpMin + kickerGap + fixed > inner;
          final chip = MissionClaimChip(
            count: questCount,
            dense: true,
            compact: compactQuest,
            onTap: director.claimAllReadyMissions,
            onLongPress: () => router.apply(NavIntent.quests),
          );
          final trailing = <Widget>[
            const SizedBox(width: gap),
            _floorBadge(context, floorLabel),
            const SizedBox(width: gap),
            if (textScale <= GameTheme.typeScaleMax)
              HudDpsPill(director: director),
            if (questReady) ...[const SizedBox(width: gap), chip],
          ];
          return ListenableBuilder(
            listenable: director.combatFrame,
            builder: (context, _) => TargetCornerHud(
              director: director,
              edgeInset: false,
              hpRowTrailing: trailing,
              plateKicker:
                  state.isPartyDefeated ||
                      director.awaitingWipeChoice ||
                      director.spatial == null
                  ? null
                  : homeFightPlateKicker(state: state, director: director),
            ),
          );
        },
      ),
    );
  }

  double _liveDpsWidth(BuildContext context, TextScaler scaler) {
    final world = director.spatial;
    if (world == null || world.combatElapsed <= 0.05) return 0;
    final snap = PartyMeter.fromHeroes(
      world.heroes,
      elapsed: world.combatElapsed,
    );
    if (snap.isEmpty || snap.chipLabel == '0 DPS') return 0;
    return _hudTextWidth(
          snap.chipLabel,
          GameTheme.combat(color: GameTheme.parchment, height: 1.2),
          scaler,
        ) +
        12;
  }

  Widget _floorBadge(BuildContext context, String floorLabel) {
    return WebClickScope(
      label: 'Floor ${state.currentRoom.floorNumber}, open floor list',
      onPressed: onFloorTap,
      child: Semantics(
        button: true,
        label: 'Floor ${state.currentRoom.floorNumber}, open floor list',
        child: InkWell(
          onTap: onFloorTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: GameTheme.minTouch,
              minHeight: GameTheme.minTouch,
            ),
            child: Center(
              child: ExcludeSemantics(
                child: HexBadge(
                  label: floorLabel,
                  semanticLabel: 'Floor ${state.currentRoom.floorNumber}',
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
