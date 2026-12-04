import '../models/dungeon_room.dart';
import 'game_logic.dart';
import 'game_state.dart';
import 'menu_alerts.dart';
import 'meta_systems.dart';
import 'town_access.dart';
import 'tutorial_progress.dart';

/// Cards that appear when the player first reaches a feature.
///
/// They are not links in the 8-step chain. SKIP dismisses one card.
/// None of them add gold.
abstract final class TutorialLessons {
  static bool trigger(String id, GameState state) {
    return switch (id) {
      TutorialSteps.bossWhat ||
      TutorialSteps.bossFail ||
      TutorialSteps.bossHow => _onBossFloor(state),
      TutorialSteps.townReturn => _backInTown(state),
      TutorialSteps.townQuests =>
        _backInTown(state) && MenuTabs.showQuests(state),
      TutorialSteps.townCraft =>
        _backInTown(state) && TownAccess.forgeOpen(state),
      TutorialSteps.townMarket =>
        _backInTown(state) && TownAccess.marketOpen(state),
      TutorialSteps.townInn => _backInTown(state) && TownAccess.innOpen(state),
      TutorialSteps.townVault =>
        _backInTown(state) && GameLogic.showDailyVault(state),
      TutorialSteps.trainAbout =>
        state.inDungeon && !_onBossFloor(state),
      TutorialSteps.heroesAbout => true,
      TutorialSteps.ascendWhen ||
      TutorialSteps.ascendGain ||
      TutorialSteps.ascendBlessing ||
      TutorialSteps.ascendParty ||
      TutorialSteps.ascendLost ||
      TutorialSteps.ascendFloors ||
      TutorialSteps.ascendKeep ||
      TutorialSteps.ascendEssence =>
        _backInTown(state) &&
            state.ascensionLevel == 0 &&
            GameLogic.canAscend(state),
      _ => false,
    };
  }

  /// Already past this lesson, so an old save does not replay it.
  static bool passed(String id, GameState state) {
    return switch (id) {
      TutorialSteps.bossWhat ||
      TutorialSteps.bossFail ||
      TutorialSteps.bossHow =>
        state.bossVictories > 0 || state.ascensionLevel > 0,
      TutorialSteps.townInn => state.ascensionLevel > 1,
      TutorialSteps.townReturn ||
      TutorialSteps.townQuests ||
      TutorialSteps.townCraft ||
      TutorialSteps.townMarket ||
      TutorialSteps.townVault => state.ascensionLevel > 0,
      TutorialSteps.trainAbout => GameLogic.hasForgePurchases(state),
      TutorialSteps.heroesAbout => _wornDrop(state),
      TutorialSteps.ascendWhen ||
      TutorialSteps.ascendGain ||
      TutorialSteps.ascendBlessing ||
      TutorialSteps.ascendParty ||
      TutorialSteps.ascendLost ||
      TutorialSteps.ascendFloors ||
      TutorialSteps.ascendKeep ||
      TutorialSteps.ascendEssence => state.ascensionLevel > 0,
      _ => false,
    };
  }

  static String text(String id, GameState state) {
    final need = GameLogic.bossesRequiredForAscension(state.ascensionLevel);
    final nextAl = state.ascensionLevel + 1;
    final reward = _essenceReward(state);
    final bosses = need == 1 ? '1 boss' : '$need bosses';
    return switch (id) {
      TutorialSteps.bossWhat =>
        'This floor is a boss. PUSH clear returns to town.',
      TutorialSteps.bossFail =>
        'Wipe retries in ${GameLogic.wipeRetrySeconds} seconds. '
            '${GameLogic.pushWipesBeforeFarm} wipes farm the floor below.',
      TutorialSteps.bossHow =>
        'Wear loot in HEROES. TRAIN gold buys help the next try.',
      TutorialSteps.townReturn =>
        'Town square. Buildings have one job. ENTER goes back in.',
      TutorialSteps.townQuests => 'QUESTS: claim jobs that are already done.',
      TutorialSteps.townCraft =>
        'Town forge is CRAFT: Apex craft and upgrades.',
      TutorialSteps.townMarket => 'MARKET: buy flasks and listed upgrades.',
      TutorialSteps.townInn => 'INN: choose who walks in the active party.',
      TutorialSteps.townVault =>
        'VAULT: Daily Vault. One clear, then claim.',
      TutorialSteps.trainAbout =>
        'TRAIN spends gold on AP, Armor, and STA.',
      TutorialSteps.heroesAbout => 'HEROES wears loot from the fight.',
      TutorialSteps.ascendWhen =>
        'Ascend is ready after $bosses this run.',
      TutorialSteps.ascendGain => 'Gain: AL$nextAl and one Blessing stack.',
      TutorialSteps.ascendBlessing =>
        'Blessing: +${GameLogic.ascendBlessingAtk} AP, '
            '+${GameLogic.ascendBlessingDef} Armor, '
            '+${GameLogic.ascendBlessingVit} STA, '
            '+${GameLogic.ascendBlessingGoldPct}% gold.',
      TutorialSteps.ascendParty =>
        'First Ascend unlocks a fourth hero and party swaps.',
      TutorialSteps.ascendLost =>
        'Lost: gold, forge tracks, market listings, and loadouts.',
      TutorialSteps.ascendFloors =>
        'This run\'s floors reset. Gear returns to starter pieces.',
      TutorialSteps.ascendKeep =>
        'Heroes and Apex stay. Essence, pets, relics, CAMP stay.',
      TutorialSteps.ascendEssence =>
        'Essence reward: +${reward}e. You keep the essence you hold.',
      _ => '',
    };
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
