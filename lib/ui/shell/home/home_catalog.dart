import 'package:flutter/material.dart';

import '../../../assets/custom_assets.dart';
import '../../../core/game_director.dart';
import '../../../core/game_logic.dart';
import '../../../core/hub_chase.dart';
import '../../../core/game_state.dart';
import '../../../core/menu_alerts.dart';
import '../../../core/menu_router.dart';
import '../../../core/reinstall_pouch.dart';
import '../../../core/remote_tune.dart';
import '../../../core/today_board.dart';
import '../../../core/town_nav.dart';
import '../../confirm_dialogs.dart';
import '../../game_icon.dart';
import '../../game_button.dart';
import '../../game_theme.dart';
import '../../menu_chrome.dart';
import '../../hub/friend_tip_block.dart';
import '../../hub/hub_powerups.dart';
import '../../redeem_coupon_dialog.dart';
import '../whats_new_overlay.dart';
import 'floor_jump_sheet.dart';
import 'today_panel.dart';

enum HomePlace { leftRail, rightRail, menuGrid }

typedef HomeOpen = void Function(
  BuildContext context,
  GameDirector director,
  MenuRouter router,
);

class HomeEntry {
  const HomeEntry({
    required this.id,
    required this.place,
    required this.order,
    required this.icon,
    required this.label,
    required this.visible,
    required this.badge,
    required this.open,
    this.timer,
    this.labelFor,
    this.accessibilityLabel,
  });

  final String id;
  final HomePlace place;
  final int order;
  final String icon;
  final String label;

  /// Spoken label when [label] is shortened on screen (e.g. rail "RUN").
  final String? accessibilityLabel;
  final bool Function(GameState state, GameDirector director) visible;
  final bool Function(GameState state) badge;
  final String? Function(GameState state)? timer;
  final String Function(GameState state)? labelFor;
  final HomeOpen open;
}

/// Rails and the MENU grid. Add a feature by adding one entry.
abstract final class HomeCatalog {
  static final List<HomeEntry> entries = <HomeEntry>[
    // B4: the day's vault, Daily Run and quests on one card.
    HomeEntry(
      id: 'menu_today',
      place: HomePlace.menuGrid,
      order: 5,
      icon: UiIcon.daily,
      label: TodayBoard.title,
      accessibilityLabel: 'Today: vault, Daily Run and quests',
      visible: (s, _) => TodayBoard.visible(s),
      badge: TodayBoard.badge,
      open: (context, director, router) => showTodayPanel(
        context,
        director,
        router,
        openVault: (ctx) => _openVault(ctx, director, router),
      ),
    ),
    HomeEntry(
      id: 'scrolls',
      place: HomePlace.leftRail,
      order: 10,
      icon: UiIcon.scroll,
      label: 'SCROLLS',
      visible: (s, _) => MenuTabs.showScrolls(s),
      badge: (s) => s.metaDepth.adTickets > 0,
      timer: (s) =>
          s.metaDepth.adTickets > 0 ? '${s.metaDepth.adTickets}' : null,
      open: (context, director, _) => openPowerupsSheet(context, director),
    ),
    HomeEntry(
      id: 'watch',
      place: HomePlace.leftRail,
      order: 20,
      icon: UiIcon.watchAd,
      label: 'WATCH',
      visible: (s, _) => MenuTabs.showScrolls(s),
      badge: (_) => false,
      open: (context, director, _) => openPowerupsSheet(context, director),
    ),
    HomeEntry(
      id: 'starter_pouch',
      place: HomePlace.leftRail,
      order: 30,
      icon: UiIcon.gold,
      label: 'STARTER',
      accessibilityLabel: 'Starter gold pouch',
      visible: (s, _) => ReinstallPouch.showOffer(s),
      badge: (_) => true,
      open: (context, director, _) => openPowerupsSheet(
        context,
        director,
        focus: PowerupsFocus.pouch,
      ),
    ),
    HomeEntry(
      id: 'update',
      place: HomePlace.rightRail,
      order: 0,
      icon: UiIcon.update,
      label: 'UPDATE',
      visible: (_, director) => director.showPlayUpdateNotice,
      badge: (_) => true,
      open: (context, director, _) => director.openPlayUpdate(),
    ),
    HomeEntry(
      id: 'quests',
      place: HomePlace.rightRail,
      order: 10,
      icon: UiIcon.quests,
      label: 'QUESTS',
      visible: (s, _) => MenuTabs.showQuests(s),
      badge: (s) => s.missions.any((m) => m.canClaim),
      open: (context, director, router) {
        router.open(MenuRoute.more, more: MoreSection.quests);
      },
    ),
    HomeEntry(
      id: 'vault',
      place: HomePlace.rightRail,
      order: 20,
      icon: UiIcon.chest,
      label: 'VAULT',
      labelFor: (s) => GameLogic.canClaimDailyVault(s) ? 'CLAIM' : 'VAULT',
      accessibilityLabel: 'Daily vault',
      visible: (s, _) =>
          GameLogic.showDailyVault(s) && !s.metaDepth.dailyVaultClaimed,
      badge: (s) =>
          s.metaDepth.dailyVaultClears >= GameLogic.dailyVaultClearTarget,
      open: _openVault,
    ),
    HomeEntry(
      id: 'daily',
      place: HomePlace.rightRail,
      order: 30,
      icon: UiIcon.daily,
      label: 'RUN',
      accessibilityLabel: 'Daily Run',
      visible: (s, _) =>
          GameLogic.showDailyRunOnHub(s) &&
          HubChase.forState(s).kind != HubChaseKind.dailyRun,
      badge: (_) => false,
      open: (context, director, _) => confirmDailyRun(context, director),
    ),
    HomeEntry(
      id: 'wisp',
      place: HomePlace.rightRail,
      order: 40,
      icon: UiIcon.wispLantern,
      label: 'LANTERN',
      visible: (s, _) => s.metaDepth.wispUnlocked,
      badge: (_) => false,
      open: (context, director, _) => openPowerupsSheet(context, director),
    ),
    HomeEntry(
      id: 'menu_quests',
      place: HomePlace.menuGrid,
      order: 10,
      icon: UiIcon.quests,
      label: 'QUESTS',
      visible: (_, _) => true,
      badge: (s) => s.missions.any((m) => m.canClaim),
      open: (context, director, router) {
        router.open(MenuRoute.more, more: MoreSection.quests);
        router.pushSub();
      },
    ),
    HomeEntry(
      id: 'menu_patch',
      place: HomePlace.menuGrid,
      order: 20,
      icon: UiIcon.star,
      label: 'PATCH NOTES',
      visible: (_, _) => true,
      badge: (_) => false,
      open: (context, director, _) => WhatsNewOverlay.show(context, director),
    ),
    HomeEntry(
      id: 'menu_settings',
      place: HomePlace.menuGrid,
      order: 30,
      icon: UiIcon.settings,
      label: 'SETTINGS',
      visible: (_, _) => true,
      badge: (_) => false,
      open: (context, director, router) {
        router.open(MenuRoute.more, more: MoreSection.settings);
        router.pushSub();
      },
    ),
    HomeEntry(
      id: 'menu_info',
      place: HomePlace.menuGrid,
      order: 40,
      icon: UiIcon.more,
      label: 'INFO',
      visible: (_, _) => true,
      badge: (_) => false,
      open: (context, director, router) {
        router.open(MenuRoute.more, more: MoreSection.info);
        router.pushSub();
      },
    ),
    // GUIDES used to open this same INFO screen under another name (F082).
    // CODEX and CRAFT live only in MENU (Robert, audit F099). CODEX is the
    // INFO screen's CODEX pane, the same place the chase deep link lands.
    HomeEntry(
      id: 'menu_codex',
      place: HomePlace.menuGrid,
      order: 50,
      icon: CustomAssets.iconBook,
      label: 'CODEX',
      visible: (s, _) => MenuTabs.showCodex(s),
      badge: (_) => false,
      open: (context, director, router) {
        router.open(MenuRoute.more, more: MoreSection.info, infoPane: 1);
        router.pushSub();
      },
    ),
    HomeEntry(
      id: 'menu_craft',
      place: HomePlace.menuGrid,
      order: 60,
      icon: UiIcon.wand,
      label: 'FORGE',
      visible: (s, _) => MenuTabs.showCraft(s),
      badge: (_) => false,
      open: (context, director, router) {
        router.open(MenuRoute.more, more: MoreSection.craft);
        router.pushSub();
      },
    ),
    HomeEntry(
      id: 'menu_redeem',
      place: HomePlace.menuGrid,
      order: 70,
      icon: UiIcon.redeem,
      label: 'REDEEM',
      visible: (_, _) => true,
      badge: (_) => false,
      open: (context, director, _) => showRedeemCouponDialog(context, director),
    ),
    HomeEntry(
      id: 'menu_scrolls',
      place: HomePlace.menuGrid,
      order: 80,
      icon: UiIcon.scroll,
      label: 'SCROLLS',
      visible: (s, _) => MenuTabs.showScrolls(s),
      badge: (s) => s.metaDepth.adTickets > 0,
      timer: (s) =>
          s.metaDepth.adTickets > 0 ? '${s.metaDepth.adTickets}' : null,
      open: (context, director, _) => openPowerupsSheet(context, director),
    ),
    HomeEntry(
      id: 'menu_watch',
      place: HomePlace.menuGrid,
      order: 81,
      icon: UiIcon.watchAd,
      label: 'WATCH',
      visible: (s, _) => MenuTabs.showScrolls(s),
      badge: (_) => false,
      open: (context, director, _) => openPowerupsSheet(context, director),
    ),
    HomeEntry(
      id: 'menu_vault',
      place: HomePlace.menuGrid,
      order: 82,
      icon: UiIcon.chest,
      label: 'VAULT',
      visible: (s, _) =>
          GameLogic.showDailyVault(s) && !s.metaDepth.dailyVaultClaimed,
      badge: (s) =>
          s.metaDepth.dailyVaultClears >= GameLogic.dailyVaultClearTarget,
      open: _openVault,
    ),
    HomeEntry(
      id: 'menu_daily',
      place: HomePlace.menuGrid,
      order: 83,
      icon: UiIcon.daily,
      label: 'DAILY RUN',
      visible: (s, _) =>
          GameLogic.showDailyRunOnHub(s) &&
          HubChase.forState(s).kind != HubChaseKind.dailyRun,
      badge: (_) => false,
      open: (context, director, _) => confirmDailyRun(context, director),
    ),
    HomeEntry(
      id: 'menu_wisp',
      place: HomePlace.menuGrid,
      order: 84,
      icon: UiIcon.wispLantern,
      label: 'LANTERN',
      visible: (s, _) => s.metaDepth.wispUnlocked,
      badge: (_) => false,
      open: (context, director, _) => openPowerupsSheet(context, director),
    ),
    HomeEntry(
      id: 'menu_pouch',
      place: HomePlace.menuGrid,
      order: 85,
      icon: UiIcon.gold,
      label: 'STARTER',
      accessibilityLabel: 'Starter gold pouch',
      visible: (s, _) => ReinstallPouch.showOffer(s),
      badge: (_) => true,
      open: (context, director, _) => openPowerupsSheet(
        context,
        director,
        focus: PowerupsFocus.pouch,
      ),
    ),
    HomeEntry(
      id: 'menu_update',
      place: HomePlace.menuGrid,
      order: 86,
      icon: UiIcon.update,
      label: 'UPDATE',
      visible: (_, director) => director.showPlayUpdateNotice,
      badge: (_) => true,
      open: (context, director, _) => director.openPlayUpdate(),
    ),
    HomeEntry(
      id: 'menu_floors',
      place: HomePlace.menuGrid,
      order: 90,
      icon: UiIcon.floors,
      label: 'FLOORS',
      visible: (s, _) =>
          s.inDungeon &&
          !s.inGauntlet &&
          !s.inAnyRiftMode &&
          !s.inWorldBoss,
      badge: (_) => false,
      open: (context, director, _) => showFloorJumpSheet(context, director),
    ),
  ];

  static void _openVault(
    BuildContext context,
    GameDirector director,
    MenuRouter router,
  ) {
    router.noteVaultOpened();
    final state = director.state;
    final clears = state.metaDepth.dailyVaultClears;
    final target = GameLogic.dailyVaultClearTarget;
    if (!state.metaDepth.dailyVaultClaimed && clears >= target) {
      director.claimDailyVault();
      return;
    }
    // VAULT used to open the QUESTS board (a screen titled QUESTS). It
    // now says what the vault needs, in a vault-titled card (audit F005).
    showDialog<void>(
      context: context,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => MenuChrome.dialog(
        title: vaultTitle,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              vaultBody(clears: clears, target: target),
              style: GameTheme.readable(),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: target <= 0 ? 1 : (clears / target).clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: GameTheme.stoneDeep,
                color: GameTheme.toggleOnTop,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Today: $clears/$target',
              style: GameTheme.hint(color: GameTheme.parchmentDim),
            ),
          ],
        ),
        actions: [
          // The only action: amber go face (polish7 P036).
          GameButton(
            label: 'OK',
            style: GameButtonStyle.go,
            expanded: false,
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
  }

  static const String vaultTitle = 'DAILY VAULT';

  static String vaultBody({required int clears, required int target}) {
    final left = (target - clears).clamp(0, target);
    final floors = left == 1 ? 'floor' : 'floors';
    return 'Clear $left more $floors today. '
        'Then tap VAULT to take the chest.';
  }

  /// [town]: out of the dungeon the rails are empty (the buildings are the
  /// entry points, audit F100) and MENU also holds the rail entries that
  /// have no building ([TownNavPolicy.townMenuFromRail]).
  static List<HomeEntry> of(HomePlace place, {bool town = false}) {
    final list = entries.where((e) => e.place == place).toList();
    list.sort((a, b) => a.order.compareTo(b.order));
    if (place == HomePlace.menuGrid) {
      return town
          ? TownNavPolicy.filterTownMenuGrid(list, (e) => e.id)
          : TownNavPolicy.filterMenuGrid(list, (e) => e.id);
    }
    if (town) return const [];
    return TownNavPolicy.filterEntries(list, (e) => e.id);
  }

  /// Red dot on the town MENU button: only when a moved rail cell has a claim.
  static bool townMenuBadge(
    GameState state,
    GameDirector director, {
    bool menuOpen = false,
  }) {
    if (menuOpen) return false;
    if (!RemoteTune.townSquareActive(state.inDungeon)) return false;
    return of(HomePlace.menuGrid, town: true).any(
      (e) =>
          TownNavPolicy.townMenuFromRail.contains(e.id) &&
          e.visible(state, director) &&
          _townMenuDot(e.id, state),
    );
  }

  static bool _townMenuDot(String id, GameState state) => switch (id) {
        'menu_pouch' => ReinstallPouch.showOffer(state),
        'menu_vault' => GameLogic.canClaimDailyVault(state),
        _ => false,
      };
}

/// Friend invite sits on the MENU grid. It is a block, not a rail icon.
class HomeFriendTip extends StatelessWidget {
  const HomeFriendTip({super.key, required this.director});

  final GameDirector director;

  @override
  Widget build(BuildContext context) => FriendTipBlock(director: director);
}
