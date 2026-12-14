import 'package:flutter/material.dart';
import '../../core/ashen_crown.dart';
import '../../core/away_fight_tip.dart';
import '../../core/first_climb_coach.dart';
import '../../core/enemy_flavor.dart';
import '../../core/gauntlet_anomaly.dart';
import '../../core/gauntlet_pact.dart';
import '../../core/farm_intensity.dart';
import '../../core/game_director.dart';
import '../../core/game_logic.dart';
import '../../core/game_state.dart';
import '../../core/season_pass_premium.dart';
import '../../core/greater_rift.dart';
import '../../core/keystone.dart';
import '../../core/rift.dart';
import '../../core/menu_alerts.dart';
import '../../core/party_meter.dart';
import '../../core/nav_copy.dart';
import '../../models/dungeon_mode.dart';
import '../../models/dungeon_room.dart';
import '../../models/enemy.dart';
import '../../spatial/floor_blueprint.dart';
import '../../spatial/spatial_combat.dart';
import '../../spatial/tile_map.dart';
import '../coach_pulse.dart';
import 'shell_common.dart';
import '../first_session_tips.dart';
import '../dungeon_environment.dart';
import '../game_theme.dart';
import '../kenney_button.dart';
import '../menu_chrome.dart';
import '../spatial_dungeon_view.dart';
import 'rift_progress_hud.dart';
import 'wallet_strip.dart';

/// Floor mood name between fights ("Frozen Halls"); the pack job wins mid-fight.
String _floorMoodBit(SpatialWorld world) {
  final theme = world.map.floorTheme;
  final mood = theme == null ? '' : ' · ${theme.label}';
  final hasShrine = world.map.chambers.any(
    (c) => c.beatKind == FloorBeatKind.shrine,
  );
  final awakeFight = world.enemies.any((e) => e.isAlive && !e.dormant);
  if (hasShrine && !awakeFight) {
    return '$mood · Shrine';
  }
  return mood;
}

String? _partyRoomWord(SpatialWorld world) {
  if (world.heroes.isEmpty) return null;
  final hero = world.heroes.firstWhere(
    (h) => h.hp > 0,
    orElse: () => world.heroes.first,
  );
  return roomPlaceWordAt(world.map.chambers, hero.x, hero.y);
}

String _packJobBit(SpatialWorld? world) {
  if (world == null) return '';
  final room = _partyRoomWord(world);
  final pack = world.enemies;
  if (pack.isEmpty) return room != null ? ' · $room' : _floorMoodBit(world);
  if (world.awaitingExit) return '';
  final awake = pack.where((e) => !e.dormant && e.isAlive).toList();
  final sleep = pack.where((e) => e.dormant && e.isAlive).length;
  if (awake.isEmpty && sleep <= 0) {
    return room != null ? ' · $room' : _floorMoodBit(world);
  }
  final next = sleep > 0 ? ' · $sleep to the door' : '';
  if (awake.isEmpty) {
    return room != null ? ' · $room$next' : '${_floorMoodBit(world)}$next';
  }
  if (room != null) return ' · $room$next';
  final bossRoom = pack.any((e) => e.role == EnemyRole.boss);
  final eliteRoom = pack.any((e) => e.role == EnemyRole.elite);
  final roomType = bossRoom
      ? RoomType.boss
      : eliteRoom
      ? RoomType.elite
      : RoomType.normal;
  final flavorId = world.keystoneWeekDungeonId.isNotEmpty
      ? world.keystoneWeekDungeonId
      : world.dungeonId;
  final jobs = <PackJob>{
    for (var i = 0; i < awake.length; i++)
      EnemyFlavor.packJobFor(
        index: i,
        count: awake.length,
        type: roomType,
        isBossUnit: awake[i].role == EnemyRole.boss,
        dungeonId: flavorId,
      ),
  };
  // One job word so the top line stays readable on a phone.
  final lead = jobs.contains(PackJob.swarm)
      ? PackJob.swarm
      : jobs.contains(PackJob.backline)
      ? PackJob.backline
      : jobs.contains(PackJob.elite)
      ? PackJob.elite
      : jobs.first;
  // Pack jobs stay plain English — enum names (swarm/backline) are jargon.
  return ' · ${lead.plainHudBit()}$next';
}

String _keyAffixBit(GameState state) {
  if (!state.keystoneRunActive || state.keystoneRunAffixes.isEmpty) {
    return '';
  }
  final names = state.keystoneRunAffixes.map(Keystone.label).join('/');
  return ' · $names';
}

String _zoneShortWord(String dungeonName) {
  final parts = dungeonName.split(RegExp(r"[\s']+"));
  final word = parts.firstWhere((p) => p.isNotEmpty, orElse: () => dungeonName);
  return word.length > 10 ? word.substring(0, 10) : word;
}

/// Home target-strip kicker: the old place line minus the floor badge (F#).
String homeFightPlateKicker({
  required GameState state,
  required GameDirector director,
}) {
  final world = director.spatial;
  final floor = state.currentRoom.floorNumber;
  final dungeonName =
      GameLogic.dungeonNames[state.dungeonId] ?? state.dungeonId;
  final zoneShort = _zoneShortWord(dungeonName);
  final jargon = GameLogic.showKeystoneJargon(state);
  final keyBit = !jargon
      ? ''
      : state.keystoneRunActive
      ? ' · KEY +${state.keystoneRunLevel}'
      : (state.hardmodeLevel > 0 ? ' · KEY +${state.hardmodeLevel}' : '');
  final awaitingExit = world?.awaitingExit == true;
  final partyDown = state.isPartyDefeated || director.awaitingWipeChoice;
  if (partyDown) {
    final wipedPlace = state.inGauntlet || state.inAnyRiftMode
        ? 'WIPED · End → hub'
        : 'WIPED · Retry / Hub';
    return NavCopy.playerText(wipedPlace, state.homeLayout);
  }
  if (awaitingExit) {
    return '$zoneShort · GO stairs';
  }
  if (state.inGauntlet) {
    String? bossName;
    for (final e in state.enemies) {
      if (e.role == EnemyRole.boss && !e.isDefeated) {
        bossName = e.name;
        break;
      }
    }
    var line = GauntletAnomalies.climbPlaceLine(floor, liveBossName: bossName);
    final pact = GauntletPacts.parse(state.gauntletPact);
    if (pact != null) line = '$line · ${GauntletPacts.title(pact)}';
    return line;
  }
  if (state.inRift) return Rift.roomLine(state.riftTier);
  if (state.inGreaterRift) return GreaterRift.roomLine(state.grTier);
  if (state.inWorldBoss) {
    return AshenCrown.kitByDungeonId(state.dungeonId).roomLine;
  }
  final bossBit = _firstBossBit(state, floor);
  final fightBit = bossBit.isNotEmpty ? bossBit : _packJobBit(world);
  // Zone name stays on the hub; the target strip keeps the fight job only.
  final bit = fightBit.isNotEmpty ? fightBit : keyBit;
  if (bit.isEmpty) return '';
  final line = bit.startsWith(' · ') ? bit.substring(3) : bit;
  return GameTheme.readableType ? readableKicker(line) : line;
}

/// Readable text grows the hint font, and on an A56 with the DPS pill and
/// a quest chip on the same row "swarm · 6 to the door" cut to
/// "6 to the do…". Keep only the last bit (the door count, or the room):
/// the pack job already shows as the role tag on line 1.
String readableKicker(String line) {
  final at = line.lastIndexOf(' · ');
  return at < 0 ? line : line.substring(at + 3);
}

/// Drop a one-glyph prefix (`↻ FARM` → `FARM`) so the classic row fits.
/// Longer labels, including gauntlet chips, stay whole.
String _modeChipWord(String label) {
  final space = label.indexOf(' ');
  if (space > 0 && space <= 2) return label.substring(space + 1);
  return label;
}

class DungeonTopHud extends StatelessWidget {
  const DungeonTopHud({
    super.key,
    required this.state,
    required this.director,
    required this.onOpenSettings,
    required this.onOpenContracts,
    this.onOpenMore,
    this.onOpenKey,
    this.onOpenForge,
    this.onOpenParty,
    this.placeLineOnly = false,
    this.placeLineDps = true,
    this.onFloorLineTap,
  });

  final GameState state;
  final GameDirector director;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenContracts;
  final VoidCallback? onOpenMore;
  final VoidCallback? onOpenKey;
  final VoidCallback? onOpenForge;
  final VoidCallback? onOpenParty;

  /// Home fight already has FARM / PUSH. This paints only the floor line.
  final bool placeLineOnly;

  /// DPS chip after the floor line. Off when the home HUD shows DPS.
  final bool placeLineDps;

  /// Opens the floor jump sheet on the home layout.
  final void Function(BuildContext context)? onFloorLineTap;

  List<PopupMenuEntry<String>> _floorMenuItems({
    required int floor,
    required bool includeExtras,
  }) {
    final maxFloor = state.maxReachableFloor;
    final items = <PopupMenuEntry<String>>[
      PopupMenuItem(
        enabled: false,
        child: Text(
          (state.inGauntlet || state.inAnyRiftMode)
              ? 'Gauntlet — no floor jump'
              : 'Floor · F$floor'
                    '${GameLogic.showKeystoneJargon(state) && state.keystoneRunActive ? ' · KEY+${state.keystoneRunLevel}' : ''}',
          style: GameTheme.combat(color: GameTheme.torchHot),
        ),
      ),
    ];
    for (var f = 1; f <= maxFloor; f++) {
      final here = f == floor;
      final unlocked = GameLogic.canTravelToFloor(state, f);
      items.add(
        PopupMenuItem(
          value: 'floor_$f',
          enabled: unlocked && !here,
          child: Text(
            here
                ? 'F$f · here'
                : unlocked
                ? 'F$f'
                : 'F$f · locked',
            style: GameTheme.combat(
              color: here
                  ? GameTheme.torchHot
                  : unlocked
                  ? GameTheme.parchment
                  : GameTheme.parchmentDim,
            ),
          ),
        ),
      );
    }
    final canDown = GameLogic.canTravelToFloor(state, floor - 1);
    final canUp = GameLogic.canTravelToFloor(state, floor + 1);
    items.add(const PopupMenuDivider());
    items.add(
      PopupMenuItem(
        value: 'down',
        enabled: canDown,
        child: Text(
          canDown ? 'FLOOR −1' : 'FLOOR −1 · locked',
          style: GameTheme.combat(),
        ),
      ),
    );
    items.add(
      PopupMenuItem(
        value: 'up',
        enabled: canUp,
        child: Text(
          canUp ? 'FLOOR +1' : 'FLOOR +1 · locked',
          style: GameTheme.combat(),
        ),
      ),
    );
    if (includeExtras) {
      final claimable = state.missions.where((m) => m.canClaim).length;
      if (claimable > 0) {
        items.add(
          PopupMenuItem(
            value: 'quests',
            child: Text('QUESTS ($claimable)', style: GameTheme.combat()),
          ),
        );
      }
      items.add(const PopupMenuDivider());
      if (onOpenKey != null) {
        items.add(
          PopupMenuItem(
            value: 'key',
            child: Text('KEY', style: GameTheme.combat()),
          ),
        );
      }
      items.add(
        PopupMenuItem(
          value: 'more',
          child: Text('MENU', style: GameTheme.combat()),
        ),
      );
      items.add(
        PopupMenuItem(
          value: 'settings',
          child: Text('SETTINGS', style: GameTheme.combat()),
        ),
      );
    }
    return items;
  }

  void _requestTravel(BuildContext context, int target) {
    final world = director.spatial;
    final alive = world?.enemies.any((e) => e.isAlive) ?? false;
    // Mid-chamber: living pack, damaged/killed enemies, loot on ground, or timer.
    final midFloor =
        world != null &&
        (alive ||
            world.combatElapsed > 1.0 ||
            world.groundLoot.any((loot) => !loot.banked) ||
            world.enemies.any((e) => e.hp < e.maxHp));
    if (!midFloor) {
      director.travelToFloor(target);
      return;
    }
    final keyNote =
        GameLogic.showKeystoneJargon(state) &&
            (state.keystoneRunActive || state.hardmodeLevel > 0)
        ? '\n\nKEY timer keeps running — a jump can burn the par.'
        : '';
    showDialog<bool>(
      context: context,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => DismissDialogOnLeave(
        director: director,
        child: MenuChrome.dialog(
          title: 'Leave this floor?',
          content: Text(
            alive
                ? 'Enemies are still alive on this floor.\n\n'
                      'Jump to F$target anyway? Loot on the ground is lost and '
                      'chamber progress resets.'
                      '$keyNote'
                : 'This floor is mid-run.\n\n'
                      'Jump to F$target anyway? Loot still on the ground is lost '
                      'and chamber progress resets.'
                      '$keyNote',
            style: GameTheme.readable(color: GameTheme.parchment),
          ),
          actions: [
            GameButton(
              label: 'CANCEL',
              style: GameButtonStyle.brown,
              expanded: false,
              onPressed: () => Navigator.pop(ctx, false),
            ),
            GameButton(
              label: 'JUMP',
              style: GameButtonStyle.grey,
              expanded: false,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      ),
    ).then((ok) {
      if (ok == true) director.travelToFloor(target);
    });
  }

  void _onFloorMenu(BuildContext context, String value, int floor) {
    if (value.startsWith('floor_')) {
      final target = int.tryParse(value.substring(6));
      if (target != null) _requestTravel(context, target);
      return;
    }
    switch (value) {
      case 'down':
        _requestTravel(context, floor - 1);
      case 'up':
        _requestTravel(context, floor + 1);
      case 'settings':
        onOpenSettings();
      case 'more':
        (onOpenMore ?? onOpenSettings)();
      case 'key':
        onOpenKey?.call();
      case 'quests':
        onOpenContracts();
    }
  }

  Future<void> _showFloorTravelSheet(BuildContext context, int floor) async {
    final entries = _floorMenuItems(floor: floor, includeExtras: false);
    final picked = await showDialog<String>(
      context: context,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => MenuChrome.dialog(
        title: 'TRAVEL',
        content: SizedBox(
          width: 280,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final entry in entries)
                if (entry is PopupMenuItem<String>)
                  ListTile(
                    dense: true,
                    enabled: entry.enabled,
                    title: entry.child,
                    onTap: entry.enabled && entry.value != null
                        ? () => Navigator.pop(ctx, entry.value)
                        : null,
                  )
                else if (entry is PopupMenuDivider)
                  const Divider(height: 12),
            ],
          ),
        ),
        actions: [
          GameButton(
            label: 'CANCEL',
            style: GameButtonStyle.grey,
            expanded: false,
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
    if (picked == null || !context.mounted) return;
    _onFloorMenu(context, picked, floor);
  }

  void _claimAllReadyMissions() {
    director.claimAllReadyMissions();
  }

  @override
  Widget build(BuildContext context) {
    final dungeonName =
        GameLogic.dungeonNames[state.dungeonId] ?? state.dungeonId;
    final claimable = state.missions.where((m) => m.canClaim).length;
    final floor = state.currentRoom.floorNumber;
    final world = director.spatial;
    final farm = state.dungeonMode == DungeonMode.farm;
    final plain = GameLogic.plainPlayerChrome(state);
    final huntChrome =
        state.inGauntlet || state.inAnyRiftMode || state.inWorldBoss;
    final showFightTools = huntChrome || FirstSessionTips.leftPorch(state);
    final showClaimChip = claimable > 0;
    final softcap = GameLogic.levelsUntilSoftcap(state);
    final bagUpgrades = MenuAlerts.bagUpgradeCount(state);
    final showSoftcap =
        softcap > 0 &&
        !state.inGauntlet &&
        bagUpgrades < 5 &&
        (state.wipeStreakCount >= 1 || softcap >= 4);
    final jargon = GameLogic.showKeystoneJargon(state);
    final coachGod = FirstSessionTips.lineFor(
      state,
      CoachTarget.godhand,
      inDungeon: true,
    );
    final coachFarm = FirstSessionTips.lineFor(
      state,
      CoachTarget.farmPush,
      inDungeon: true,
    );
    final bossStairs =
        world?.awaitingExit == true && state.currentRoom.type == RoomType.boss;
    final firstBoss =
        GameLogic.firstBossPending(state) &&
        !state.inGauntlet &&
        !state.inAnyRiftMode &&
        !state.inWorldBoss;
    final awayLine =
        AwayFightTip.shouldShow(state, bossStairs: bossStairs, inCave: true)
        ? AwayFightTip.lineFor(state)
        : null;
    final coachLine = AwayFightTip.caveCoach(
      wiped: director.awaitingWipeChoice,
      godhand: coachGod,
      away: awayLine,
      farm: coachFarm,
      firstBoss: firstBoss,
      climb: FirstClimbCoach.line(state, inDungeon: true),
    );
    final keyBit = !jargon
        ? ''
        : state.keystoneRunActive
        ? ' · KEY +${state.keystoneRunLevel}'
        : (state.hardmodeLevel > 0 ? ' · KEY +${state.hardmodeLevel}' : '');
    // Timer is its own chip — never ellipsis behind zone/KEY in placeLine.
    final keyTimerLabel = state.keystoneRunActive
        ? Keystone.formatTimer(state.keystoneTimerMs)
        : null;
    final zoneShort = _zoneShortWord(dungeonName);
    final awaitingExit = director.spatial?.awaitingExit == true;
    final partyLine = state.isPartyDefeated || awaitingExit
        ? null
        : world?.map.partyMarkLine;
    // Boss hint wins the one line. Pack job plus "N next" pushed "BOSS NEXT"
    // into the Repeat chip on a 360-wide phone.
    final bossBit = _firstBossBit(state, floor);
    final affixLine = _keyAffixBit(state).replaceFirst(' · ', '');
    final fightBit = bossBit.isNotEmpty ? bossBit : _packJobBit(world);
    final partyDown = state.isPartyDefeated || director.awaitingWipeChoice;
    final placeLine = partyDown
        ? NavCopy.playerText(
            state.inGauntlet || state.inAnyRiftMode
                ? 'WIPED · End → hub'
                : 'WIPED · Retry / Hub',
            state.homeLayout,
          )
        : awaitingExit
        ? '$zoneShort · F$floor · GO stairs'
        : state.inGauntlet
        ? () {
            String? bossName;
            for (final e in state.enemies) {
              if (e.role == EnemyRole.boss && !e.isDefeated) {
                bossName = e.name;
                break;
              }
            }
            final line = GauntletAnomalies.climbPlaceLine(
              floor,
              liveBossName: bossName,
            );
            final pact = GauntletPacts.parse(state.gauntletPact);
            if (pact == null) return line;
            return '$line · ${GauntletPacts.title(pact)}';
          }()
        : state.inRift
        ? Rift.roomLine(state.riftTier)
        : state.inGreaterRift
        ? GreaterRift.roomLine(state.grTier)
        : state.inWorldBoss
        ? AshenCrown.kitByDungeonId(state.dungeonId).roomLine
        : placeLineOnly
        ? 'F$floor$keyBit$fightBit'
        : '$zoneShort · F$floor$keyBit$fightBit';
    if (placeLineOnly) {
      final snap = world != null && world.combatElapsed > 0.05
          ? PartyMeter.fromHeroes(world.heroes, elapsed: world.combatElapsed)
          : null;
      final showDps =
          placeLineDps &&
          snap != null &&
          !snap.isEmpty &&
          snap.chipLabel != '0 DPS';
      final lineColor = awaitingExit || partyDown
          ? GameTheme.clear
          : GameTheme.parchment;
      return Container(
        padding: EdgeInsets.zero,
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                label: 'Floor line · $placeLine',
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: GameTheme.stoneDeep.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(GameTheme.radiusSm),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Text(
                      placeLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GameTheme.hint(color: lineColor),
                    ),
                  ),
                ),
              ),
            ),
            if (showDps) ...[
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: MenuChrome.hudWell(),
                child: Text(
                  snap.chipLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GameTheme.combat(color: GameTheme.parchmentDim),
                ),
              ),
            ],
          ],
        ),
      );
    }
    void setMode(DungeonMode mode) {
      final fighting = (world?.enemies.any((e) => e.isAlive) ?? false);
      if (fighting && state.dungeonMode != mode) {
        showDialog<bool>(
          context: context,
          barrierColor: MenuChrome.scrim,
          builder: (ctx) => DismissDialogOnLeave(
            director: director,
            child: MenuChrome.dialog(
              title: mode == DungeonMode.farm
                  ? 'Switch to FARM?'
                  : 'Switch to PUSH?',
              content: Text(
                mode == DungeonMode.farm
                    ? (plain
                          ? 'FARM stays on this floor after clear for more loot. No essence.\n\n'
                                'You are mid-fight — switch anyway?'
                          : 'FARM loops the same floor after clear for more loot. No essence.\n\n'
                                'You are mid-fight — switch anyway?')
                    : (plain
                          ? 'PUSH goes to the next floor after each clear. +1 essence a clear, +2 on a boss.\n\n'
                                'You are mid-fight — switch anyway?'
                          : 'PUSH advances toward the boss after each clear. +1 essence a clear, +2 on a boss.\n\n'
                                'You are mid-fight — switch anyway?'),
                style: GameTheme.readable(color: GameTheme.parchment),
              ),
              actions: [
                GameButton(
                  label: 'CANCEL',
                  style: GameButtonStyle.grey,
                  expanded: false,
                  onPressed: () => Navigator.pop(ctx, false),
                ),
                GameButton(
                  label: 'SWITCH',
                  style: GameButtonStyle.brown,
                  expanded: false,
                  onPressed: () => Navigator.pop(ctx, true),
                ),
              ],
            ),
          ),
        ).then((ok) {
          if (ok == true) director.setDungeonMode(mode);
        });
        return;
      }
      director.setDungeonMode(mode);
    }

    List<Widget> modeSlots() {
      if (state.inGauntlet) {
        final floor = state.currentRoom.floorNumber;
        final nextBoss = GauntletAnomalies.nextBossFloor(floor);
        final anomaly = GauntletAnomalies.forFloor(
          floor,
          inGauntlet: true,
          pact: GauntletPacts.parse(state.gauntletPact),
        );
        final nextAnom = GauntletAnomalies.nextAnomalyFloor(floor);
        final pb = state.metaDepth.gauntletBestFloor;
        final treasure = GauntletAnomalies.isTreasureFloor(floor);
        final chip = anomaly != null
            ? 'F$floor · ${GauntletAnomalies.chip(anomaly)}'
            : treasure
            ? 'F$floor · LOOT'
            : 'F$floor';
        final extra = anomaly != null
            ? '\n${GauntletAnomalies.oneLiner(anomaly)}'
            : treasure
            ? '\nTreasure floor (every 6th) — no anomaly this landing.'
            : '';
        final nextBit = nextAnom != null ? ' Next anomaly F$nextAnom.' : '';
        final pbBit = pb > 0 ? ' PB F$pb.' : '';
        return [
          Expanded(
            child: DungeonModeChip(
              label: chip,
              selected: true,
              expand: true,
              interactive: false,
              tip: NavCopy.playerText(
                'Next boss F$nextBoss.$nextBit$pbBit Wipe or leave returns to the hub.$extra',
                state.homeLayout,
              ),
              onTap: () {},
            ),
          ),
        ];
      }
      if (state.inRift || state.inGreaterRift) {
        return const [];
      }
      return [
        Expanded(
          child: CoachPulse(
            active: coachFarm != null,
            child: DungeonModeChip(
              label: _modeChipWord(
                GameLogic.dungeonModeChipLabel(DungeonMode.farm, state),
              ),
              selected: farm,
              expand: true,
              tip:
                  coachFarm ??
                  GameLogic.dungeonModeChipTip(DungeonMode.farm, state),
              onTap: () {
                director.dismissTip('farm_push');
                director.dismissTip('farm_push_mode_ack');
                setMode(DungeonMode.farm);
              },
            ),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: CoachPulse(
            active: coachFarm != null,
            child: DungeonModeChip(
              label: _modeChipWord(
                GameLogic.dungeonModeChipLabel(DungeonMode.push, state),
              ),
              selected: !farm,
              expand: true,
              tip:
                  coachFarm ??
                  GameLogic.dungeonModeChipTip(DungeonMode.push, state),
              onTap: () {
                director.dismissTip('farm_push');
                director.dismissTip('farm_push_mode_ack');
                setMode(DungeonMode.push);
              },
            ),
          ),
        ),
      ];
    }

    final slots = showFightTools ? modeSlots() : const <Widget>[];
    final showZoneAccent =
        !state.inGauntlet &&
        !state.inRift &&
        !state.inGreaterRift &&
        !state.inWorldBoss;

    return Container(
      padding: const EdgeInsets.fromLTRB(6, 2, 2, 2),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            GameTheme.ink.withValues(alpha: 0.78),
            GameTheme.stoneDeep.withValues(alpha: 0.28),
          ],
        ),
        border: Border(
          left: showZoneAccent
              ? BorderSide(
                  color: DungeonEnvironment.hudZoneAccent(state.dungeonId),
                  width: 3,
                )
              : BorderSide.none,
          bottom: BorderSide(color: GameTheme.border.withValues(alpha: 0.3)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Place line owns the width. Actions sit on the next row at 44dp
          // so a FittedBox cannot shrink FARM, the fist, or SPEED away.
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      placeLine,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GameTheme.hint(
                        color: awaitingExit || state.isPartyDefeated
                            ? GameTheme.clear
                            : GameTheme.parchment,
                      ),
                    ),
                    if (affixLine.isNotEmpty)
                      Text(
                        affixLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GameTheme.hint(color: GameTheme.parchmentDim),
                      ),
                  ],
                ),
              ),
              if (keyTimerLabel != null)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text(
                    keyTimerLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GameTheme.combat(color: GameTheme.torchHot),
                  ),
                ),
            ],
          ),
          if (farm && FarmIntensity.applies(state) && showFightTools) ...[
            const SizedBox(height: 2),
            Row(
              children: [
                for (var i = 0; i < FarmIntensity.allowed.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final mult = FarmIntensity.allowed[i];
                        final canPick = FarmIntensity.canPick(state, mult);
                        return DungeonModeChip(
                          label: '$mult×',
                          selected: FarmIntensity.effectiveMult(state) == mult,
                          expand: true,
                          tip: canPick
                              ? 'FARM $mult× monster packs · $mult× gold and XP'
                              : 'TRY $mult× this room · ${state.metaDepth.farmTryUsesLeft} left',
                          onTap: canPick
                              ? () => director.setFarmIntensity(mult)
                              : () => director.tryFarmIntensity(mult),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 2),
          SizedBox(
            height: GameTheme.minTouch,
            child: Row(
              children: [
                if (slots.isNotEmpty) ...[...slots, const SizedBox(width: 4)],
                if (showFightTools && world != null) ...[
                  Semantics(
                    button: true,
                    label: plain
                        ? 'Long-press the fight, or tap the fist'
                        : 'God Hand — long-press the fight or tap the fist',
                    child: CoachPulse(
                      active: coachGod != null,
                      child: GodHandRing(
                        cooldown: world.godHandCooldown,
                        maxCooldown: state.godHandCooldownSeconds,
                        urgent: state.wipeStreakCount >= 2 && !plain,
                        readyLabel:
                            coachGod ??
                            (plain
                                ? 'Long-press the fight, or tap the fist'
                                : null),
                        coolingLabel:
                            'Cooling ${formatCombatSeconds(world.godHandCooldown)}',
                        onTap: () => director.godHandAtFocus(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                Expanded(
                  child: DungeonModeChip(
                    label: SeasonPassPremium.paceChipLabel(
                      SeasonPassPremium.clampCombatPace(
                        state.metaDepth,
                        state.combatPace,
                      ),
                    ),
                    selected: state.combatPace > 1,
                    prominent: true,
                    expand: true,
                    tip: state.metaDepth.paidSeasonPass
                        ? 'Fight speed 1×, 2×, or 3× with Season pass premium. Loot and time away stay the same.'
                        : 'Fight speed 1× or 2×. Season pass premium unlocks 3×. Loot and time away stay the same.',
                    onTap: director.cycleCombatPace,
                  ),
                ),
                const SizedBox(width: 4),
                SizedBox(
                  width: GameTheme.minTouch,
                  height: GameTheme.minTouch,
                  child: Semantics(
                    button: true,
                    label: 'Floor menu',
                    excludeSemantics: true,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => _showFloorTravelSheet(context, floor),
                        child: Center(
                          child: Text(
                            state.inGauntlet ? '...' : 'F$floor',
                            style: GameTheme.combat(color: GameTheme.torchHot),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (partyLine != null && coachLine == null)
            Text(
              partyLine,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GameTheme.hint(color: GameTheme.parchmentDim),
            ),
          if (coachLine != null)
            Padding(
              padding: const EdgeInsets.only(top: 2, right: 4),
              child: Text(
                coachLine,
                textAlign: TextAlign.right,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GameTheme.hint(color: GameTheme.torchHot),
              ),
            ),
          if (state.inRift)
            RiftProgressHud(
              progress01: state.riftProgress01,
              guardianActive: state.riftGuardianActive,
              farm: true,
              tier: state.riftTier,
              timerMs: state.riftTimerMs,
            ),
          if (state.inGreaterRift)
            RiftProgressHud(
              progress01: state.grProgress01,
              guardianActive: state.grGuardianActive,
              farm: false,
              tier: state.grTier,
              timerMs: state.grTimerMs,
              parMs: state.grParMs,
            ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(
              children: [
                Flexible(
                  child: WalletStrip(
                    gold: state.gold,
                    essence: state.essence,
                    dense: true,
                    showEssence: MenuTabs.showCamp(state),
                  ),
                ),
                if (GameLogic.canClaimDailyVault(state))
                  _VaultClaimChip(onTap: director.claimDailyVault),
                if (showClaimChip)
                  MissionClaimChip(
                    count: claimable,
                    dense: true,
                    onTap: _claimAllReadyMissions,
                    onLongPress: onOpenContracts,
                  ),
              ],
            ),
          ),
          if (!state.inGauntlet &&
              !state.inAnyRiftMode &&
              awaitingExit &&
              !state.isPartyDefeated)
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      GameLogic.dungeonModeAfterClearHint(
                        state,
                        state.dungeonMode,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GameTheme.hint(color: GameTheme.parchmentDim),
                    ),
                  ),
                ],
              ),
            ),
          if (showSoftcap)
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      plain
                          ? 'Too weak · buy power or better gear'
                          : 'Underleveled · about $softcap lvl or gear',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: GameTheme.hint(color: GameTheme.torchHot),
                    ),
                  ),
                  if (onOpenForge != null) ...[
                    const SizedBox(width: 6),
                    Semantics(
                      button: true,
                      label: 'Open GOLD',
                      child: MenuChrome.textLink(
                        label: 'GOLD',
                        onPressed: onOpenForge,
                      ),
                    ),
                  ],
                  if (onOpenParty != null) ...[
                    const SizedBox(width: 6),
                    Semantics(
                      button: true,
                      label: 'Open GEAR',
                      child: MenuChrome.textLink(
                        label: 'GEAR',
                        onPressed: onOpenParty,
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _VaultClaimChip extends StatelessWidget {
  const _VaultClaimChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Claim the vault before the day ends',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(3),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: GameTheme.minTouch),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: GameTheme.hudFarmGreen,
                borderRadius: BorderRadius.circular(3),
                border: Border.all(color: GameTheme.clear),
              ),
              child: Text(
                'CLAIM',
                style: GameTheme.combat(color: GameTheme.clear),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MissionClaimChip extends StatelessWidget {
  const MissionClaimChip({
    super.key,
    required this.count,
    required this.onTap,
    this.onLongPress,
    this.dense = false,
    this.compact = false,
  });
  final int count;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool dense;

  /// Tight fight row: `Q · n` with full quest semantics.
  final bool compact;

  static String _label(int count, {required bool compact}) =>
      compact ? 'Q · $count' : 'QUESTS · $count';

  /// Layout width for inline fight-row placement (no [FittedBox]).
  static double layoutWidth(
    BuildContext context,
    int count, {
    bool dense = false,
    bool compact = false,
  }) {
    final label = _label(count, compact: compact);
    final scaler = MediaQuery.textScalerOf(context);
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: GameTheme.combat(color: GameTheme.toggleOnText),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final hPad = (dense ? 6 : 8) * 2.0;
    return painter.width + hPad;
  }

  @override
  Widget build(BuildContext context) {
    final label = _label(count, compact: compact);
    final semantics = count == 1 ? 'Quests, 1 ready' : 'Quests, $count ready';
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(3),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: GameTheme.minTouch,
              minWidth: GameTheme.minTouch,
            ),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: dense ? 6 : 8,
                vertical: dense ? 3 : 6,
              ),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: GameTheme.toggleOnBottom,
                borderRadius: BorderRadius.circular(3),
                border: Border.all(color: GameTheme.toggleOnAccent),
              ),
              child: Text(
                label,
                style: GameTheme.combat(color: GameTheme.toggleOnText),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Closes a mid-fight question when the party is already back on the hub.
class DismissDialogOnLeave extends StatefulWidget {
  const DismissDialogOnLeave({
    super.key,
    required this.director,
    required this.child,
  });

  final GameDirector director;
  final Widget child;

  @override
  State<DismissDialogOnLeave> createState() => _DismissDialogOnLeaveState();
}

class _DismissDialogOnLeaveState extends State<DismissDialogOnLeave> {
  var _wasInDungeon = false;

  @override
  void initState() {
    super.initState();
    _wasInDungeon = widget.director.state.inDungeon;
    widget.director.addListener(_onDirector);
  }

  @override
  void dispose() {
    widget.director.removeListener(_onDirector);
    super.dispose();
  }

  void _onDirector() {
    final inside = widget.director.state.inDungeon;
    final left = _wasInDungeon && !inside;
    _wasInDungeon = inside;
    if (!mounted || !left) return;
    Navigator.of(context, rootNavigator: true).pop(false);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// First climb only: say the boss is this floor or the next one.
String _firstBossBit(GameState state, int floor) {
  if (!GameLogic.firstBossPending(state)) return '';
  if (state.inGauntlet || state.inAnyRiftMode || state.inWorldBoss) return '';
  final boss = GameLogic.bossFloorFor(state);
  if (floor == boss) return ' · BOSS';
  if (floor + 1 == boss) {
    // The first-climb coach line already says "Boss on floor N". Do not
    // say it twice on the same screen (audit F094).
    if (FirstClimbCoach.line(state, inDungeon: true) != null) return '';
    return ' · BOSS NEXT';
  }
  return '';
}

/// Test hook for the first-climb boss suffix.
@visibleForTesting
String firstBossBitForTest(GameState state, int floor) =>
    _firstBossBit(state, floor);
