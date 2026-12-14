import 'dart:math';

import '../models/loot.dart';
import '../spatial/spatial_combat.dart';
import 'ad_boost.dart';
import 'ad_offer.dart';
import 'comeback_chest.dart';
import 'game_logic.dart';
import 'game_state.dart';
import 'gold_income.dart';
import 'offline_sim.dart';
import 'season_pass_premium.dart';

/// What the party did while the phone was in a pocket.
///
/// AFK time is credited from a budget, never from how fast the device ran the
/// walk — see `OfflineSim` for the sliced runner and
/// `test/offline_sim_slice_test.dart` for the guarantee that slicing changes
/// no numbers.
abstract final class OfflineProgress {
  /// Free cave catch-up. Long Away raises this to [dungeonAwayLongSec].
  static const int dungeonAwayBaseSec = 8 * 3600;

  /// Cave catch-up after SHOP Long Away.
  static const int dungeonAwayLongSec = 16 * 3600;

  /// Room budget for a free overnight. The raw clock would clear far more.
  static const int offlineRoomBaseCap = 120;

  /// Room budget after Long Away. Twice the free overnight, still compressed.
  static const int offlineRoomLongCap = 240;

  /// Step budget for a free catch-up. Keeps boot from replaying a whole night.
  static const int offlineStepBaseCap = 12000;

  /// Step budget after Long Away, so the longer clock still fights further.
  static const int offlineStepLongCap = 24000;

  static bool longAwayOwned(GameState state) =>
      SeasonPassPremium.longAwayCaps(state.metaDepth);

  static int dungeonAwayCapSec(GameState state) =>
      longAwayOwned(state) ? dungeonAwayLongSec : dungeonAwayBaseSec;

  static int offlineRoomCapFor(GameState state) =>
      longAwayOwned(state) ? offlineRoomLongCap : offlineRoomBaseCap;

  static int offlineStepCapFor(GameState state) =>
      longAwayOwned(state) ? offlineStepLongCap : offlineStepBaseCap;

  /// Hub absences shorter than this stay on the chest.
  static const int autoCaveMinSec = 5 * 60;

  /// Seconds this absence may credit. Hub and cave use different caps.
  /// A hub absence that moves into the last cave keeps the 12h / 24h chest
  /// clock. The fight may pay more. It does not shrink the window to 8h / 16h.
  static int creditedAwaySec(
    GameState state,
    int away, {
    bool keepHubChestCap = false,
  }) {
    if (away <= 0) return 0;
    if (!state.inDungeon || keepHubChestCap) {
      return min(away, GoldIncome.hubChestCapSecFor(state));
    }
    return min(away, dungeonAwayCapSec(state));
  }

  /// Last cave for a hub absence. Already-in-cave saves stay put.
  /// Floor progress is kept. A KEY dial on the hub does not start a key.
  /// Under [autoCaveMinSec] the hub chest still pays and the cave stays closed.
  static GameState _awayFightState(GameState state, int awaySec) {
    if (state.inDungeon || !state.autoCaveOnLeave) return state;
    if (awaySec < autoCaveMinSec) return state;
    final id = state.dungeonId.trim().isEmpty
        ? GameLogic.recommendedDungeonId(state)
        : state.dungeonId;
    final keepFloor = state.highestFloorCleared;
    final entered = GameLogic.enterDungeon(
      state.copyWith(hardmodeLevel: 0),
      dungeonId: id,
    );
    if (!entered.inDungeon) return state;
    if (entered.highestFloorCleared >= keepFloor) return entered;
    var next = entered.copyWith(highestFloorCleared: keepFloor);
    final dest = max(1, keepFloor);
    if (next.currentRoom.floorNumber != dest) {
      final traveled = GameLogic.travelToFloor(next, dest);
      if (traveled.inDungeon) next = traveled;
    }
    return next;
  }

  /// Result of crediting AFK time on boot / resume.
  /// Same credit as [applyOfflineProgress], but the dungeon replay runs in
  /// slices with the frame handed back between them — boot stays paintable
  /// even after a full night away.
  static Future<OfflineProgressResult> applyOfflineProgressAsync(
    GameState state,
    Duration elapsed, {
    bool clockRolledBack = false,
    int? comebackAwaySec,
  }) async {
    final away = elapsed.inSeconds;
    final prepared = _awayFightState(state, away);
    final autoEntered = !state.inDungeon && prepared.inDungeon;
    final seconds = creditedAwaySec(
      prepared,
      away,
      keepHubChestCap: autoEntered,
    );
    if (clockRolledBack || seconds == 0 || !prepared.inDungeon) {
      return applyOfflineProgress(
        state,
        elapsed,
        clockRolledBack: clockRolledBack,
        comebackAwaySec: comebackAwaySec,
      );
    }
    final timed = GameLogic.advanceKeystoneTimer(prepared, seconds * 1000);
    final sim = OfflineSim(timed, seconds);
    while (!sim.done) {
      sim.runSlice(OfflineSim.sliceSteps);
      if (!sim.done) {
        // A zero delay can run the next slice before the frame, so Loading
        // hitches and a tap is not dispatched. One millisecond lets it paint.
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
    }
    final raw = _atLeastHubChest(
      before: state,
      progressed: sim.state,
      seconds: seconds,
      autoEntered: autoEntered,
    );
    final settled = _settleAwayGold(state, raw, secondsAway: away);
    return _offlineResultFrom(
      before: state,
      progressed: settled.state,
      seconds: seconds,
      secondsAway: away,
      comebackAwaySec: comebackAwaySec ?? away,
      roomsCleared: sim.roomsCleared,
      kills: sim.kills,
      stoppedOnWipe: sim.stoppedOnWipe,
      farmedSafeFloor: sim.farmedSafeFloor,
      wasInDungeon: true,
      autoEnteredCave: autoEntered,
      awayGoldMultiplied: settled.restMultiplied,
    );
  }

  /// [clockRolledBack]: the device clock is behind the last time this save
  /// saw. Nothing is paid and [GameState.lastUpdated] stays where it is.
  ///
  /// [comebackAwaySec]: the trusted, uncapped absence for [ComebackChest].
  /// Null uses [elapsed]. The director passes 0 when the clock is not
  /// trusted for this resume.
  static OfflineProgressResult applyOfflineProgress(
    GameState state,
    Duration elapsed, {
    bool clockRolledBack = false,
    int? comebackAwaySec,
  }) {
    // Dungeon catch-up is an 8h fight, 16h with Long Away. Hub gold is its
    // own chest: 12h, or 24h with Long Away, then it stops.
    if (clockRolledBack || elapsed.isNegative) {
      // Clock rolled back. Leave the save clock where it is so a later
      // correction does not pay the gap as time away.
      return OfflineProgressResult(
        state: state,
        secondsApplied: 0,
        goldGained: 0,
        essenceGained: 0,
        roomsCleared: 0,
        highestFloorDelta: 0,
        bossDelta: 0,
        wasInDungeon: state.inDungeon,
      );
    }
    final away = elapsed.inSeconds;
    if (away == 0) {
      final next = state.copyWith(lastUpdated: DateTime.now());
      return OfflineProgressResult(
        state: next,
        secondsApplied: 0,
        goldGained: 0,
        essenceGained: 0,
        roomsCleared: 0,
        highestFloorDelta: 0,
        bossDelta: 0,
        wasInDungeon: state.inDungeon,
      );
    }
    final prepared = _awayFightState(state, away);
    final autoEntered = !state.inDungeon && prepared.inDungeon;
    final seconds = creditedAwaySec(
      prepared,
      away,
      keepHubChestCap: autoEntered,
    );
    final hubCap = prepared.inDungeon
        ? 0
        : GoldIncome.hubChestCapSecFor(state);

    var roomsCleared = 0;
    var kills = 0;
    var stoppedOnWipe = false;
    var farmedSafeFloor = false;
    late GameState progressed;
    if (prepared.inDungeon) {
      // Idle-friendly keystone: AFK time counts on the timer.
      final timed = GameLogic.advanceKeystoneTimer(prepared, seconds * 1000);
      final sim = simulateSpatialOffline(timed, seconds);
      progressed = _atLeastHubChest(
        before: state,
        progressed: sim.state,
        seconds: seconds,
        autoEntered: autoEntered,
      );
      roomsCleared = sim.roomsCleared;
      kills = sim.kills;
      stoppedOnWipe = sim.stoppedOnWipe;
      farmedSafeFloor = sim.farmedSafeFloor;
    } else {
      // Hub AFK: sanctuary idle gold only — no ghost combat / boss farms.
      progressed = applyHubIdleProgress(state, seconds);
    }
    final settled = _settleAwayGold(state, progressed, secondsAway: away);
    return _offlineResultFrom(
      before: state,
      progressed: settled.state,
      seconds: seconds,
      secondsAway: away,
      comebackAwaySec: comebackAwaySec ?? away,
      hubChestCapSec: hubCap,
      roomsCleared: roomsCleared,
      kills: kills,
      stoppedOnWipe: stoppedOnWipe,
      farmedSafeFloor: farmedSafeFloor,
      wasInDungeon: prepared.inDungeon,
      autoEnteredCave: autoEntered,
      awayGoldMultiplied: settled.restMultiplied,
    );
  }

  /// Rest ×3 first. VIP then takes the Welcome Back ×3 and its floor
  /// when Rest did not already multiply the gold, so the two never stack.
  /// The same 5-minute gate as the Welcome Back card applies.
  static ({GameState state, bool restMultiplied}) _settleAwayGold(
    GameState before,
    GameState progressed, {
    required int secondsAway,
  }) {
    final boosted = applyAwayBonus(before, progressed);
    final rest = _restMultipliedGold(before, progressed, boosted);
    if (rest || !before.metaDepth.hasVipPerks) {
      return (state: boosted, restMultiplied: rest);
    }
    if (secondsAway < AdOffer.welcomeCardMinMinutes * 60) {
      return (state: boosted, restMultiplied: false);
    }
    if (!GameLogic.showDailyChase(before)) {
      return (state: boosted, restMultiplied: false);
    }
    final baseGold = boosted.gold - before.gold;
    final baseEssence = boosted.essence - before.essence;
    if (baseGold <= 0 && baseEssence <= 0) {
      return (state: boosted, restMultiplied: false);
    }
    return (
      state: GameLogic.grantWelcomeBackWatchGold(
        boosted,
        baseGold,
        baseEssence: baseEssence,
        allowAdFree: true,
        minutesAway: secondsAway ~/ 60,
      ),
      restMultiplied: false,
    );
  }

  /// Cave loot can beat the hub chest. The same window must not pay less.
  static GameState _atLeastHubChest({
    required GameState before,
    required GameState progressed,
    required int seconds,
    required bool autoEntered,
  }) {
    if (!autoEntered || seconds <= 0) return progressed;
    final chestGold = GoldIncome.hubGoldForSeconds(before, seconds);
    final gained = progressed.gold - before.gold;
    var next = progressed;
    if (gained < chestGold) {
      final extra = chestGold - gained;
      next = next.copyWith(
        gold: next.gold + extra,
        lifetimeGoldEarned: next.lifetimeGoldEarned + extra,
      );
    }
    final accBefore = before.metaDepth.hubAfkSec;
    final chestEssence =
        GoldIncome.essenceDue(accBefore + seconds, before.sanctuaryPowerLevel) -
        GoldIncome.essenceDue(accBefore, before.sanctuaryPowerLevel);
    final essenceGained = next.essence - before.essence;
    if (essenceGained < chestEssence) {
      next = next.copyWith(
        essence: next.essence + (chestEssence - essenceGained),
      );
    }
    // The hub clock moves with the cave, or the next hub tick pays this
    // essence again.
    return next.copyWith(
      metaDepth: next.metaDepth.copyWith(
        hubAfkSec: accBefore + seconds,
        hubIdleSubSec: _hubIdleLeftover(before, seconds),
      ),
    );
  }

  /// Same leftover [GoldIncome.applyHubIdle] would bank for [seconds].
  static int _hubIdleLeftover(GameState before, int seconds) {
    final perMinute = GoldIncome.hubRawPerMinute(before);
    final total = before.metaDepth.hubIdleSubSec + seconds;
    if (perMinute <= 0) return total;
    final raw = max(0, (total * perMinute) ~/ 60);
    if (raw <= 0) return total;
    final consumed = (raw * 60 + perMinute - 1) ~/ perMinute;
    var leftover = max(0, total - consumed);
    if ((leftover * perMinute) ~/ 60 > 0) leftover = 0;
    return leftover;
  }

  /// True when Scroll of Rest (or Forever Rest) added gold on top of [raw].
  static bool _restMultipliedGold(
    GameState before,
    GameState raw,
    GameState boosted,
  ) {
    if (!AdBoost.awayBonusReady(before.metaDepth)) return false;
    final plain = raw.gold - before.gold;
    return plain > 0 && boosted.gold > raw.gold;
  }

  static GameState applyAwayBonus(GameState before, GameState progressed) =>
      GameLogic.applyAwayBonusToOfflineGold(before, progressed);

  static OfflineProgressResult _offlineResultFrom({
    required GameState before,
    required GameState progressed,
    required int seconds,
    int secondsAway = 0,
    int comebackAwaySec = 0,
    int hubChestCapSec = 0,
    required int roomsCleared,
    int kills = 0,
    bool stoppedOnWipe = false,
    bool farmedSafeFloor = false,
    required bool wasInDungeon,
    bool autoEnteredCave = false,
    bool awayGoldMultiplied = false,
  }) {
    // The chest reads the whole trusted absence, not the capped window:
    // the gold cap is at most 24h and the chest starts at 3 days.
    final noted = ComebackChest.noteAbsence(progressed, comebackAwaySec);
    // Entering the last cave clears the hub KEY dial so the absence is not
    // a keystone. Put the dial back; the next manual enter starts the key.
    final keptDial = autoEnteredCave
        ? noted.copyWith(hardmodeLevel: before.hardmodeLevel)
        : noted;
    final next = keptDial.copyWith(
      offlineSecondsRecovered: noted.offlineSecondsRecovered + seconds,
      lastUpdated: DateTime.now(),
    );
    return OfflineProgressResult(
      state: next,
      secondsApplied: seconds,
      secondsAway: secondsAway,
      hubChestCapSec: hubChestCapSec,
      goldGained: next.gold - before.gold,
      essenceGained: next.essence - before.essence,
      roomsCleared: roomsCleared,
      kills: kills,
      bestDrop: _bestNewGearName(before, next),
      stoppedOnWipe: stoppedOnWipe,
      farmedSafeFloor: farmedSafeFloor,
      wasInDungeon: wasInDungeon,
      autoEnteredCave: autoEnteredCave,
      highestFloorDelta: next.highestFloorCleared - before.highestFloorCleared,
      bossDelta: next.bossVictories - before.bossVictories,
      levelsGained: _partyLevelSum(next) - _partyLevelSum(before),
      gearFinds: (_ownedGearCount(next) - _ownedGearCount(before)).clamp(
        0,
        999,
      ),
      rareFinds: (_rareGearCount(next) - _rareGearCount(before)).clamp(0, 999),
      awayGoldMultiplied: awayGoldMultiplied,
      materialsGained: GameLogic.apexMaterialGain(before, progressed),
      newFinds: newGearRarestFirst(
        before,
        next,
        limit: OfflineProgressResult.maxRevealFinds,
      ),
    );
  }

  /// New pieces in [after] that [before] did not own, rarest first, then
  /// highest item level. Stash and worn gear both count (AUTO EQUIP may
  /// have put a find on a hero while the app was closed).
  static List<EquipmentItem> newGearRarestFirst(
    GameState before,
    GameState after, {
    int limit = OfflineProgressResult.maxRevealFinds,
  }) {
    final beforeIds = <String>{
      for (final item in before.gearStash) item.id,
      for (final hero in before.heroRoster)
        for (final item in hero.equipped.values) item.id,
    };
    final seen = <String>{};
    final found = <EquipmentItem>[];
    void consider(EquipmentItem item) {
      if (beforeIds.contains(item.id) || !seen.add(item.id)) return;
      found.add(item);
    }
    for (final hero in after.heroRoster) {
      for (final item in hero.equipped.values) {
        consider(item);
      }
    }
    for (final item in after.gearStash) {
      consider(item);
    }
    found.sort((a, b) {
      final r = b.rarity.index.compareTo(a.rarity.index);
      if (r != 0) return r;
      return b.effectiveItemLevel.compareTo(a.effectiveItemLevel);
    });
    if (limit <= 0) return const <EquipmentItem>[];
    return found.length <= limit ? found : found.sublist(0, limit);
  }

  static int _rareGearCount(GameState state) {
    var n = 0;
    for (final item in state.gearStash) {
      if (item.rarity.index >= LootRarity.rare.index) n++;
    }
    for (final hero in state.heroRoster) {
      for (final item in hero.equipped.values) {
        if (item.rarity.index >= LootRarity.rare.index) n++;
      }
    }
    return n;
  }

  static int _partyLevelSum(GameState state) =>
      state.heroes.fold<int>(0, (n, h) => n + h.level);

  static int _ownedGearCount(GameState state) {
    var n = state.gearStash.length;
    for (final h in state.heroRoster) {
      n += h.equipped.length;
    }
    return n;
  }

  /// Hub-only AFK: small gold (and rare essence) from sanctuary — no combat ticks.
  static GameState applyHubIdleProgress(GameState state, int seconds) =>
      GoldIncome.applyHubIdle(state, seconds);

  /// How many room clears offline combat may award for [seconds] away.
  /// Front-loaded for the first 30 minutes, then half rate, hard-capped.
  /// Free play caps at [offlineRoomBaseCap]. Long Away uses [offlineRoomLongCap].
  static int offlineFloorBudget(
    int seconds, {
    int roomCap = offlineRoomBaseCap,
  }) {
    if (seconds <= 0) return 0;
    // ~1 clear / 40s for the first 30 minutes (5m≈7, 30m≈45).
    if (seconds <= 30 * 60) {
      return max(1, min(roomCap, seconds ~/ 40));
    }
    const firstBand = (30 * 60) ~/ 40; // 45
    // After 30m: ~1 clear / 80s (1h≈45+22, 8h≈45+337 → cap).
    final extra = (seconds - 30 * 60) ~/ 80;
    return min(roomCap, firstBand + extra);
  }

  /// Replays in-dungeon combat while offline using [SpatialCombat] (same
  /// authority as live play). See [OfflineSim] — boot runs the same walk in
  /// slices so a long absence cannot freeze the app on return.
  static ({
    GameState state,
    int roomsCleared,
    int kills,
    bool stoppedOnWipe,
    bool farmedSafeFloor,
  }) simulateSpatialOffline(
    GameState state,
    int seconds,
  ) {
    if (!state.inDungeon || seconds <= 0) {
      return (
        state: state,
        roomsCleared: 0,
        kills: 0,
        stoppedOnWipe: false,
        farmedSafeFloor: false,
      );
    }
    final sim = OfflineSim(state, seconds)..runAll();
    return (
      state: sim.state,
      roomsCleared: sim.roomsCleared,
      kills: sim.kills,
      stoppedOnWipe: sim.stoppedOnWipe,
      farmedSafeFloor: sim.farmedSafeFloor,
    );
  }

  static String _bestNewGearName(GameState before, GameState after) {
    final beforeIds = <String>{
      for (final item in before.gearStash) item.id,
      for (final hero in before.heroRoster)
        for (final item in hero.equipped.values) item.id,
    };
    EquipmentItem? best;
    void consider(EquipmentItem item) {
      if (beforeIds.contains(item.id)) return;
      if (best == null || item.rarity.index > best!.rarity.index) {
        best = item;
      }
    }
    for (final item in after.gearStash) {
      consider(item);
    }
    for (final hero in after.heroRoster) {
      for (final item in hero.equipped.values) {
        consider(item);
      }
    }
    return best?.name ?? '';
  }

  /// Nearest awake enemy to living party centroid, or null if none.
  /// Shared by AFK catch-up and balance sims (live/AFK assist aim).
  static (double, double)? godHandAim(SpatialWorld world) {
    return _offlineGodHandAim(world);
  }

  /// Nearest awake enemy to living party centroid, or null if none.
  static (double, double)? _offlineGodHandAim(SpatialWorld world) {
    final aliveHeroes = <SpatialActor>[
      for (final h in world.heroes)
        if (h.hp > 0) h,
    ];
    var cx = world.cols / 2.0;
    var cy = world.rows / 2.0;
    if (aliveHeroes.isNotEmpty) {
      cx = 0;
      cy = 0;
      for (final h in aliveHeroes) {
        cx += h.x;
        cy += h.y;
      }
      cx /= aliveHeroes.length;
      cy /= aliveHeroes.length;
    }
    SpatialActor? best;
    var bestD2 = double.infinity;
    for (final e in world.enemies) {
      if (e.hp <= 0 || e.dormant) continue;
      final dx = e.x - cx;
      final dy = e.y - cy;
      final d2 = dx * dx + dy * dy;
      if (d2 < bestD2) {
        bestD2 = d2;
        best = e;
      }
    }
    if (best == null) return null;
    return (best.x, best.y);
  }
}
