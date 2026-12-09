import '../models/dungeon_room.dart';
import '../models/loot.dart';
import 'ad_boost.dart';
import 'game_logic.dart';
import 'game_state.dart';
import 'gold_income.dart';
import 'menu_alerts.dart';
import 'menu_router.dart';
import 'meta_systems.dart';
import 'offline_progress.dart';
import 'scroll_well.dart';
import 'town_access.dart';
import 'tutorial_progress.dart';

/// Cards that appear when the player first reaches a feature.
///
/// They are not links in the 8-step chain. OK dismisses one card.
/// None of them add gold.
abstract final class TutorialLessons {
  /// Non-modal copy for an open building sheet (no overlay card).
  static ({String id, String text})? inlineSheetLesson(
    GameState state,
    MenuRouter router,
  ) {
    if (!router.isOpen) return null;
    final progress = state.tutorialProgress;
    if (progress.status == TutorialStatus.skipped) return null;
    for (final id in TutorialSteps.lessons) {
      if (!TutorialSteps.isTownBuilding(id)) continue;
      if (progress.settledStep(id)) continue;
      if (passed(id, state)) continue;
      if (!trigger(id, state, router: router)) continue;
      return (id: id, text: text(id, state));
    }
    return null;
  }

  static bool trigger(String id, GameState state, {MenuRouter? router}) {
    return switch (id) {
      TutorialSteps.bossCard || TutorialSteps.bossWipe => _onBossFloor(state),
      TutorialSteps.townReturn => _backInTown(state),
      // The square card is the only one on the walk home. A building card
      // waits until that building is open.
      TutorialSteps.townQuests =>
        _backInTown(state) &&
            !_trainStepBusy(state) &&
            MenuTabs.showQuests(state) &&
            _buildingOpen(id, router),
      TutorialSteps.townCraft =>
        _backInTown(state) &&
            !_trainStepBusy(state) &&
            TownAccess.forgeOpen(state) &&
            _buildingOpen(id, router),
      TutorialSteps.townMarket =>
        _backInTown(state) &&
            !_trainStepBusy(state) &&
            TownAccess.marketOpen(state) &&
            _buildingOpen(id, router),
      TutorialSteps.townInn =>
        _backInTown(state) &&
            !_trainStepBusy(state) &&
            TownAccess.innOpen(state) &&
            _buildingOpen(id, router),
      TutorialSteps.townVault =>
        _backInTown(state) &&
            !_trainStepBusy(state) &&
            GameLogic.showDailyVault(state) &&
            _buildingOpen(id, router),
      TutorialSteps.trainAbout => state.inDungeon && !_onBossFloor(state),
      TutorialSteps.heroesAbout => _heroesAboutDue(state),
      TutorialSteps.ascendGainAll =>
        _backInTown(state) &&
            state.ascensionLevel == 0 &&
            GameLogic.canAscend(state),
      TutorialSteps.ascendReset || TutorialSteps.ascendStay => false,
      TutorialSteps.offlineAway =>
        _backInTown(state) &&
            state.offlineSecondsRecovered > 0 &&
            state.tutorialProgress.settledStep(TutorialSteps.godHand),
      TutorialSteps.legendaryDrop => _glowingInBag(state),
      TutorialSteps.scrollsDaily =>
        _backInTown(state) &&
            !_trainStepBusy(state) &&
            MenuTabs.showScrolls(state),
      TutorialSteps.farmStrength =>
        _backInTown(state) &&
            !_trainStepBusy(state) &&
            state.highestFloorCleared > 0,
      TutorialSteps.campAbout || TutorialSteps.essenceAbout =>
        _backInTown(state) &&
            !_trainStepBusy(state) &&
            MenuTabs.showCamp(state),
      TutorialSteps.mapAbout =>
        _backInTown(state) &&
            !_trainStepBusy(state) &&
            MenuTabs.showGold(state),
      _ => false,
    };
  }

  /// The building's own screen is up. A closed town does not chain these.
  static bool _buildingOpen(String id, MenuRouter? router) {
    if (router == null) return false;
    return switch (id) {
      TutorialSteps.townQuests =>
        router.route == MenuRoute.more &&
            router.moreSection == MoreSection.quests,
      TutorialSteps.townCraft =>
        router.route == MenuRoute.more &&
            router.moreSection == MoreSection.craft,
      TutorialSteps.townMarket =>
        router.route == MenuRoute.gold && router.goldPanel == GoldPanel.market,
      TutorialSteps.townInn =>
        router.route == MenuRoute.gear && router.gearPanel == GearPanel.roster,
      TutorialSteps.townVault =>
        router.vaultLesson && !router.isOpen && !router.homeGoldSheetOpen,
      _ => false,
    };
  }

  /// Already past this lesson, so an old save does not replay it.
  static bool passed(String id, GameState state) {
    return switch (id) {
      TutorialSteps.bossCard || TutorialSteps.bossWipe =>
        state.bossVictories > 0 || state.ascensionLevel > 0,
      TutorialSteps.townInn => state.ascensionLevel > 1,
      TutorialSteps.townReturn ||
      TutorialSteps.townQuests ||
      TutorialSteps.townCraft ||
      TutorialSteps.townMarket ||
      TutorialSteps.townVault => state.ascensionLevel > 0,
      TutorialSteps.trainAbout => GameLogic.hasForgePurchases(state),
      TutorialSteps.heroesAbout => _wornDrop(state),
      TutorialSteps.ascendGainAll ||
      TutorialSteps.ascendReset ||
      TutorialSteps.ascendStay =>
        state.ascensionLevel > 0 ||
            state.tutorialProgress.settledStep(TutorialSteps.ascendGainAll),
      TutorialSteps.offlineAway =>
        _existing(state) && state.offlineSecondsRecovered > 0,
      TutorialSteps.legendaryDrop =>
        _existing(state) && (_glowingInBag(state) || _glowingWorn(state)),
      TutorialSteps.scrollsDaily =>
        state.ascensionLevel > 0 ||
            (_existing(state) && MenuTabs.showScrolls(state)),
      TutorialSteps.farmStrength =>
        state.ascensionLevel > 0 ||
            (_existing(state) && state.highestFloorCleared > 0),
      TutorialSteps.campAbout || TutorialSteps.essenceAbout =>
        state.ascensionLevel > 0 ||
            (_existing(state) && MenuTabs.showCamp(state)),
      TutorialSteps.mapAbout =>
        state.ascensionLevel > 0 ||
            (_existing(state) && MenuTabs.showGold(state)),
      _ => false,
    };
  }

  /// The one-line cards this id replaces were all dismissed already.
  static bool replaced(String id, TutorialProgress progress) {
    bool done(String old) => progress.settledStep(old);
    return switch (id) {
      TutorialSteps.bossCard || TutorialSteps.bossWipe =>
        done(TutorialSteps.bossWhat) &&
            done(TutorialSteps.bossFail) &&
            done(TutorialSteps.bossHow),
      TutorialSteps.ascendGainAll =>
        done(TutorialSteps.ascendWhen) &&
            done(TutorialSteps.ascendGain) &&
            done(TutorialSteps.ascendBlessing) &&
            done(TutorialSteps.ascendParty) &&
            done(TutorialSteps.ascendEssence),
      TutorialSteps.ascendReset =>
        done(TutorialSteps.ascendLost) && done(TutorialSteps.ascendFloors),
      TutorialSteps.ascendStay => done(TutorialSteps.ascendKeep),
      _ => false,
    };
  }

  static String text(String id, GameState state) {
    final need = GameLogic.bossesRequiredForAscension(state.ascensionLevel);
    final nextAl = state.ascensionLevel + 1;
    final reward = _essenceReward(state);
    final bosses = need == 1 ? '1 boss' : '$need bosses';
    final blessing =
        '+${GameLogic.ascendBlessingAtk} AP, '
        '+${GameLogic.ascendBlessingDef} Armor, '
        '+${GameLogic.ascendBlessingVit} STA, '
        '+${GameLogic.ascendBlessingGoldPct}% gold';
    return switch (id) {
      TutorialSteps.bossCard =>
        'Boss floors hit harder and pay better. Clear to continue.',
      TutorialSteps.bossWipe =>
        'A wipe retries in ${GameLogic.wipeRetrySeconds} seconds. '
            '${GameLogic.pushWipesBeforeFarm} wipes farm down a floor.',
      TutorialSteps.townReturn =>
        'Town rests the party between runs. ENTER goes back to the cave.',
      TutorialSteps.townQuests =>
        'QUESTS pay essence for jobs you finish. Claim when ready.',
      TutorialSteps.townCraft =>
        'FORGE makes Apex gear from embers. Open under MENU.',
      TutorialSteps.townMarket =>
        'STORE: buy flasks and gear with gold — tap one to buy.',
      TutorialSteps.townInn =>
        'INN swaps who walks in the active party. Tap a hero to bench.',
      TutorialSteps.townVault =>
        'Daily Vault pays once per day. Clear it, then tap CLAIM.',
      TutorialSteps.trainAbout =>
        'TRAIN makes the whole party stronger until your next Rebirth.',
      TutorialSteps.heroesAbout =>
        'HEROES equips loot you picked up in the cave.',
      TutorialSteps.ascendGainAll =>
        'Rebirth restarts from floor 1 with extra power that stays forever: '
            'AL$nextAl after $bosses, +${reward}e, and $blessing. '
            'Heroes, essence, and CAMP stay. Gold and this run reset.',
      TutorialSteps.ascendReset => '',
      TutorialSteps.ascendStay => '',
      TutorialSteps.offlineAway => _offlineText(state),
      TutorialSteps.legendaryDrop =>
        'Epic and legendary drops glow. Equip the piece under HEROES.',
      TutorialSteps.scrollsDaily => _scrollsText(state),
      TutorialSteps.farmStrength =>
        'FARM 1×, 2×, 4×: stronger packs, more loot. '
            'Only on floors you\'ve cleared, in FARM mode. '
            '2× unlocks with the daily chase (beat a boss). '
            '4× unlocks after 20 floor clears or Ascension.',
      TutorialSteps.campAbout =>
        'CAMP: spend essence here on lasting boosts. Gold Find, Attack, Health (STA), '
            'Defense (DEF), and XP Well. The tracks stay after Rebirth.',
      TutorialSteps.mapAbout =>
        'MAP is the continent. A cave opens from the party\'s mean level, '
            'or from clearing the cave before it.',
      TutorialSteps.essenceAbout =>
        'ESSENCE is permanent power: Blessing, relics, and pets. '
            'Essence drops from PUSH clears, bosses, and quests. '
            'It stays when you start a Rebirth.',
      _ => '',
    };
  }

  static bool _existing(GameState state) =>
      state.tutorialProgress.cohort == TutorialProgress.cohortExisting;

  static bool _glows(EquipmentItem item) =>
      item.rarity.index >= LootRarity.epic.index;

  static bool _glowingInBag(GameState state) => state.gearStash.any(_glows);

  static bool _glowingWorn(GameState state) {
    for (final hero in state.heroRoster) {
      for (final item in hero.equipped.values) {
        if (_glows(item)) return true;
      }
    }
    return false;
  }

  /// Hub chest hours and the cave fight cap. Essence waits 10 minutes.
  static String _offlineText(GameState state) {
    final hubHours = GoldIncome.hubChestCapHoursFor(state);
    final fightHours = OfflineProgress.dungeonAwayCapSec(state) ~/ 3600;
    return 'Hub gold fills for $hubHours hours, then stops. '
        'Essence after 10 min. '
        'A cave keeps fighting, up to $fightHours hours.';
  }

  /// F2P well is 1 free ticket plus 2 ad steps. Ad-free is the daily five.
  static String _scrollsText(GameState state) {
    final ticket = state.metaDepth.adFree
        ? '${AdBoost.adFreeDailyTickets} free tickets a day'
        : '1 free ticket a day, then ${ScrollWell.bonusSteps - 1} ad steps';
    return 'SCROLLS: $ticket. '
        'Daily Vault, Daily Run, and the Daily quest reset at midnight.';
  }

  static bool _onBossFloor(GameState state) {
    if (!state.inDungeon) return false;
    if (state.inGauntlet || state.inAnyRiftMode || state.inWorldBoss) {
      return false;
    }
    return state.currentRoom.type == RoomType.boss;
  }

  static bool _backInTown(GameState state) {
    if (state.inDungeon || state.inGauntlet || state.inAnyRiftMode) {
      return false;
    }
    return state.highestFloorCleared >= 1 ||
        state.metaDepth.lifetimeFloorClears >= 1 ||
        state.bossVictories > 0 ||
        state.ascensionLevel > 0;
  }

  /// HEROES tip only while the chain is on wear better gear.
  static bool _heroesAboutDue(GameState state) {
    final progress = state.tutorialProgress;
    if (progress.status != TutorialStatus.active) return false;
    if (progress.settledStep(TutorialSteps.heroesAbout)) return false;
    if (progress.settledStep(TutorialSteps.wearGear)) return false;
    return progress.stepId == TutorialSteps.wearGear;
  }

  /// Walk-home building lessons wait until the first TRAIN buy lands.
  static bool _trainStepBusy(GameState state) {
    final progress = state.tutorialProgress;
    if (progress.status != TutorialStatus.active) return false;
    if (progress.settledStep(TutorialSteps.trainPower)) return false;
    if (GameLogic.hasForgePurchases(state)) return false;
    return state.bossVictories > 0 && !state.inDungeon;
  }

  static bool _wornDrop(GameState state) {
    for (final hero in state.heroRoster) {
      for (final item in hero.equipped.values) {
        if (!item.id.startsWith('start_')) return true;
      }
    }
    return false;
  }

  /// Same sum the Ascend confirm shows.
  static int _essenceReward(GameState state) {
    final nextAl = state.ascensionLevel + 1;
    return GameLogic.ascendEssenceReward(nextAl) +
        MetaSystems.ascendMilestoneReward(state.ascensionLevel, nextAl) +
        MetaSystems.ascendStreakEssence(state);
  }
}
