import '../models/dungeon_def.dart';
import '../models/mission.dart';
import 'game_logic.dart';
import 'game_state.dart';
import 'hub_chase.dart';
import 'hub_endgame_act.dart';
import 'keystone.dart';
import 'local_season.dart';
import 'menu_alerts.dart';
import 'menu_router.dart';
import 'mission_board.dart';
import 'nav_intent.dart';

/// Destination-agnostic chase outcome. UI binds this to director / router.
enum ChaseOp {
  none,
  claimVault,
  claimMissions,
  claimMonth,
  syncWeek,
  navMeetHero,
  navEquipBag,
  navMarket,
  navMoreInfo,
  navKey,
  enter,
  enterKey,
  confirmAscend,
  confirmDaily,
  confirmGauntlet,
  confirmRift,
  confirmGreaterRift,
  confirmAshen,
  confirmAshenPractice,
}

class ChasePlan {
  const ChasePlan({
    this.label,
    this.op = ChaseOp.none,
    this.zoneId,
    this.keyLevel,
    this.pickZone = false,
    this.toast,
  });

  final String? label;
  final ChaseOp op;
  final String? zoneId;
  final int? keyLevel;
  final bool pickZone;
  final String? toast;
}

/// One HubChaseKind → plan. Does not import MenuRoute into hub_chase.dart.
abstract final class ChaseDispatcher {
  static ChasePlan plan(
    HubChase chase, {
    required GameState state,
    String? selectedZoneId,
  }) {
    switch (chase.kind) {
      case HubChaseKind.claimDailyVault:
        return const ChasePlan(label: 'CLAIM VAULT', op: ChaseOp.claimVault);
      case HubChaseKind.claimMissions:
        return const ChasePlan(
          label: 'CLAIM QUESTS',
          op: ChaseOp.claimMissions,
        );
      case HubChaseKind.contractAlmost:
        return _contractAlmostPlan(state, chase, selectedZoneId);
      case HubChaseKind.monthGoal:
        if (chase.urgency == HubChaseUrgency.ready) {
          return const ChasePlan(label: 'CLAIM MONTH', op: ChaseOp.claimMonth);
        }
        return _monthAlmostPlan(state, chase, selectedZoneId);
      case HubChaseKind.meetHero:
        return const ChasePlan(label: 'OPEN ROSTER', op: ChaseOp.navMeetHero);
      case HubChaseKind.equipBag:
        final n = MenuAlerts.bagUpgradeCount(state);
        final label = n <= 1 ? 'EQUIP BEST 1' : 'EQUIP BEST $n';
        return ChasePlan(label: label, op: ChaseOp.navEquipBag);
      case HubChaseKind.marketUpgrade:
        return const ChasePlan(label: 'GOLD', op: ChaseOp.navMarket);
      case HubChaseKind.ascend:
        return const ChasePlan(label: 'REBIRTH', op: ChaseOp.confirmAscend);
      case HubChaseKind.dailyRun:
        return const ChasePlan(label: 'DAILY RUN', op: ChaseOp.confirmDaily);
      case HubChaseKind.keystone:
        return _enterKeyPlan(
          state,
          key: chase.keyLevel ?? 1,
          zoneId: chase.zoneId ?? selectedZoneId,
          pickZone: chase.zoneId != null,
        );
      case HubChaseKind.gauntletMilestone:
        return const ChasePlan(label: 'GAUNTLET', op: ChaseOp.confirmGauntlet);
      case HubChaseKind.riftMilestone:
        return const ChasePlan(label: 'FARM RIFT', op: ChaseOp.confirmRift);
      case HubChaseKind.greaterRiftMilestone:
        return ChasePlan(
          label: HubEndgameAct.enterLabelFor(
            HubEndgameHunt.rankedGr,
            grBestTier: state.metaDepth.grBestTier,
          ),
          op: ChaseOp.confirmGreaterRift,
        );
      case HubChaseKind.ashenCrown:
        return const ChasePlan(label: 'ASHEN CROWN', op: ChaseOp.confirmAshen);
      case HubChaseKind.weekGoal:
        final weekKey = state.metaDepth.weeklyKey.isNotEmpty
            ? state.metaDepth.weeklyKey
            : GameLogic.isoWeekKey(DateTime.now().toUtc());
        final week = LocalSeasonCatalog.forWeekKey(weekKey);
        if (chase.urgency == HubChaseUrgency.ready) {
          return const ChasePlan(label: 'CLAIM WEEK', op: ChaseOp.syncWeek);
        }
        if (week.gauntletFloorTarget > 0) {
          return const ChasePlan(
            label: 'GAUNTLET',
            op: ChaseOp.confirmGauntlet,
          );
        }
        if (week.timedKeyTarget > 0) {
          return _enterKeyPlan(
            state,
            key: week.timedKeyTarget,
            zoneId: chase.zoneId ?? selectedZoneId,
            pickZone: chase.zoneId != null,
          );
        }
        return ChasePlan(
          label: 'ENTER',
          op: ChaseOp.enter,
          zoneId: chase.zoneId ?? selectedZoneId,
        );
      case HubChaseKind.dailyVaultProgress:
        final vaultKey =
            chase.keyLevel ??
            (state.metaDepth.dailyBestTimedKey == 1 ? 2 : null);
        if (vaultKey != null && GameLogic.showKeystoneJargon(state)) {
          return _enterKeyPlan(
            state,
            key: vaultKey,
            zoneId: chase.zoneId ?? selectedZoneId,
            pickZone: chase.zoneId != null,
          );
        }
        return ChasePlan(
          label: 'ENTER',
          op: ChaseOp.enter,
          zoneId: chase.zoneId ?? selectedZoneId,
          pickZone: chase.zoneId != null,
        );
      case HubChaseKind.clearFloors:
        return ChasePlan(
          label: 'ENTER',
          op: ChaseOp.enter,
          zoneId: chase.zoneId ?? selectedZoneId,
          pickZone: chase.zoneId != null,
        );
      case HubChaseKind.unlockZone:
        final enterId = GameLogic.recommendedDungeonId(state);
        return ChasePlan(
          label: 'PATH',
          op: ChaseOp.enter,
          zoneId: enterId,
          pickZone: true,
        );
      case HubChaseKind.willRank:
        return const ChasePlan(label: 'CODEX · PETS', op: ChaseOp.navMoreInfo);
      case HubChaseKind.doneForToday:
        return const ChasePlan(label: 'GAUNTLET', op: ChaseOp.confirmGauntlet);
    }
  }

  static ChasePlan _enterKeyPlan(
    GameState state, {
    required int key,
    required String? zoneId,
    required bool pickZone,
  }) {
    final affixes = Keystone.previewAffixesForKey(state, key);
    final par = Keystone.formatTimer(
      Keystone.parTimeMs(bossFloor: GameLogic.bossFloorFor(state), key: key),
    );
    return ChasePlan(
      label: 'ENTER KEY +$key',
      op: ChaseOp.enterKey,
      zoneId: zoneId,
      keyLevel: key,
      pickZone: pickZone,
      toast: Keystone.nightJobLine(key: key, affixes: affixes, clock: par),
    );
  }

  static ChasePlan _contractAlmostPlan(
    GameState state,
    HubChase chase,
    String? selectedZoneId,
  ) {
    if (state.missions.length <= MissionBoard.contractSlot) {
      return ChasePlan(
        label: 'ENTER',
        op: ChaseOp.enter,
        zoneId: chase.zoneId ?? selectedZoneId,
        pickZone: chase.zoneId != null,
      );
    }
    final contract = state.missions[MissionBoard.contractSlot];
    return switch (contract.type) {
      MissionType.timedKeys => _enterKeyPlan(
          state,
          key: contract.target,
          zoneId: chase.zoneId ?? selectedZoneId,
          pickZone: chase.zoneId != null,
        ),
      MissionType.gauntletFloors => const ChasePlan(
          label: 'GAUNTLET',
          op: ChaseOp.confirmGauntlet,
        ),
      MissionType.clearRifts => const ChasePlan(
          label: 'FARM RIFT',
          op: ChaseOp.confirmRift,
        ),
      MissionType.clearGreaterRifts => ChasePlan(
          label: HubEndgameAct.enterLabelFor(
            HubEndgameHunt.rankedGr,
            grBestTier: state.metaDepth.grBestTier,
          ),
          op: ChaseOp.confirmGreaterRift,
        ),
      MissionType.ashenCrown => const ChasePlan(
          label: 'ASHEN CROWN',
          op: ChaseOp.confirmAshen,
        ),
      MissionType.clearBosses ||
      MissionType.clearFloors ||
      MissionType.defeatEnemies ||
      MissionType.defeatElites ||
      MissionType.earnGold ||
      MissionType.openChests ||
      MissionType.useFlasks ||
      MissionType.flawlessFloors ||
      MissionType.wearUpgrades =>
        ChasePlan(
          label: 'ENTER',
          op: ChaseOp.enter,
          zoneId: chase.zoneId ??
              selectedZoneId ??
              GameLogic.recommendedDungeonId(state),
          pickZone: chase.zoneId != null,
        ),
    };
  }

  static ChasePlan _monthAlmostPlan(
    GameState state,
    HubChase chase,
    String? selectedZoneId,
  ) {
    final monthKey = state.metaDepth.monthPassKey.isNotEmpty
        ? state.metaDepth.monthPassKey
        : GameLogic.isoMonthKey(DateTime.now().toUtc());
    final month = LocalSeasonCatalog.forMonthKey(monthKey);
    if (month.grTierTarget > 0) {
      return ChasePlan(
        label: HubEndgameAct.enterLabelFor(
          HubEndgameHunt.rankedGr,
          grBestTier: state.metaDepth.grBestTier,
        ),
        op: ChaseOp.confirmGreaterRift,
      );
    }
    if (month.timedKeyTarget > 0) {
      return _enterKeyPlan(
        state,
        key: month.timedKeyTarget,
        zoneId: chase.zoneId ?? selectedZoneId,
        pickZone: chase.zoneId != null,
      );
    }
    return ChasePlan(
      label: 'ENTER',
      op: ChaseOp.enter,
      zoneId: chase.zoneId ?? selectedZoneId,
    );
  }

  static NavIntent? navIntent(ChasePlan plan, GameState state) {
    switch (plan.op) {
      case ChaseOp.navMeetHero:
        return NavIntent(
          route: MenuRoute.gear,
          gear: MenuTabs.showRoster(state) ? GearPanel.roster : GearPanel.gear,
        );
      case ChaseOp.navEquipBag:
        return const NavIntent(route: MenuRoute.gear, gear: GearPanel.bag);
      case ChaseOp.navMarket:
        return NavIntent.market;
      case ChaseOp.navMoreInfo:
        return const NavIntent(route: MenuRoute.more, more: MoreSection.info);
      case ChaseOp.navKey:
        return const NavIntent(route: MenuRoute.key);
      default:
        return null;
    }
  }

  static bool zoneUnlocked(GameState state, String id) =>
      DungeonCatalog.isUnlocked(
        id,
        GameLogic.partyMeanLevel(state),
        state.highestDungeonCleared,
      );
}
