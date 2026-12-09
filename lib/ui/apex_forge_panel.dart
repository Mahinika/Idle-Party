import 'dart:async';

import 'package:flutter/material.dart';

import '../core/apex_forge.dart';
import '../core/game_director.dart';
import '../core/game_logic.dart';
import '../core/menu_alerts.dart';
import '../core/game_state.dart';
import '../models/apex_craft.dart';
import '../models/dungeon_def.dart';
import '../models/hero_spec.dart';
import '../models/loot.dart';
import 'character_equip_panel.dart';
import 'game_icon.dart';
import 'game_theme.dart';
import 'kenney_button.dart';
import 'menu_chrome.dart';
import 'shell/tutorial_spot.dart';

/// MORE → CRAFT: pick a hero, pick a slot, then CRAFT / UPGRADE.
class ApexHubPanel extends StatefulWidget {
  /// CRAFT slot chips (wrap, polish7 P020).
  static const slotChipsKey = ValueKey('apex-slot-chips');

  /// "i50 · 1H mace · +20 Str" as chips: item level spelled out, one stat a
  /// chip, so the line reads as parts, not a wall of jargon (polish7 P021).
  static Widget statChips(String line, {bool dim = false}) {
    String plain(String t) {
      final m = RegExp(r'^i(\d+)(?:→i(\d+))?$').firstMatch(t);
      if (m == null) return t;
      return m.group(2) == null
          ? 'Item Lv ${m.group(1)}'
          : 'Item Lv ${m.group(1)} → ${m.group(2)}';
    }

    final parts = [
      for (final t in line.split(' · '))
        if (t.trim().isNotEmpty) plain(t.trim()),
    ];
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final t in parts)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: MenuChrome.listCard(inset: true),
            child: Text(
              t,
              style: GameTheme.hint(
                color: dim ? GameTheme.parchmentDim : GameTheme.parchment,
              ),
            ),
          ),
      ],
    );
  }

  /// The NEXT RANK delta line, for tests.
  @visibleForTesting
  static String statDeltaForTest(EquipmentItem from, EquipmentItem to) =>
      _ApexHubPanelState._statDelta(from, to);

  const ApexHubPanel({super.key, required this.director});

  final GameDirector director;

  @override
  State<ApexHubPanel> createState() => _ApexHubPanelState();
}

class _ApexHubPanelState extends State<ApexHubPanel> {
  HeroClassId _apexClass = HeroClassId.warrior;
  SpecRoleTag _apexRole = SpecRoleTag.tank;
  EquipmentSlot _apexSlot = EquipmentSlot.weapon;

  /// After CRAFT or UPGRADE the button turns into the next UPGRADE. A fast
  /// second tap must not spend mats on a rank the player never saw quoted,
  /// or replace the success toast (IP-074).
  static const _primaryTapGap = Duration(milliseconds: 700);
  Timer? _primaryCooldown;

  GameDirector get director => widget.director;

  /// Runs [action] unless the primary button was tapped a moment ago.
  void _guardedPrimary(VoidCallback action) {
    if (_primaryCooldown?.isActive ?? false) return;
    _primaryCooldown = Timer(_primaryTapGap, () {});
    action();
    setState(() {});
  }

  @override
  void dispose() {
    _primaryCooldown?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadCraftGoalFromState();
    if (ApexForge.craftGoalFromState(director.state) != null) return;
    if (director.state.heroes.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ApexForge.craftGoalFromState(director.state) != null) return;
      director.setApexCraftGoal(
        classId: _apexClass,
        role: _apexRole,
        slot: _apexSlot,
      );
    });
  }

  void _loadCraftGoalFromState() {
    final goal = ApexForge.craftGoalFromState(director.state);
    if (goal != null) {
      _apexClass = goal.classId;
      _apexRole = goal.role;
      _apexSlot = goal.slot;
      return;
    }
    _defaultFromParty();
  }

  void _defaultFromParty() {
    final heroes = director.state.heroes;
    if (heroes.isEmpty) return;
    final h = heroes.first;
    _apexClass = h.spec.classId;
    _apexRole = h.spec.roleTag;
    _apexSlot =
        ApexForge.nextSlotForPair(director.state, _apexClass, _apexRole) ??
        EquipmentSlot.weapon;
    _syncApexRole();
  }

  void _syncApexRole() {
    final roles = ApexCraft.validRolesFor(_apexClass).toList();
    if (roles.isEmpty) return;
    if (!roles.contains(_apexRole)) {
      _apexRole = roles.first;
    }
    final slots = ApexCraft.craftSlotsFor(_apexClass, _apexRole);
    if (!slots.contains(_apexSlot)) {
      _apexSlot = slots.first;
    }
  }

  void _setCraftGoal(
    HeroClassId classId,
    SpecRoleTag role,
    EquipmentSlot slot,
  ) {
    setState(() {
      _apexClass = classId;
      _apexRole = role;
      _apexSlot = slot;
      _syncApexRole();
    });
    director.setApexCraftGoal(classId: classId, role: role, slot: slot);
  }

  static String _matIcon(CraftMatFamily family) => switch (family) {
    CraftMatFamily.shard => UiIcon.ring,
    CraftMatFamily.core => UiIcon.shieldRound,
    CraftMatFamily.catalyst => UiIcon.flaskBlue,
    CraftMatFamily.slag => UiIcon.gold,
  };

  /// Drop line plus the meter. Slag drops are not the same as the meter.
  static String _farmSources(GameState state, String matId) {
    final def = ApexCraft.materialsById[matId];
    if (def == null) return 'boss drop';
    const meter = 'Any boss fills the meter once this is the target.';
    if (matId == ApexCraft.shardAnyId) {
      return 'Any boss fills the meter. It grants this cave\'s shard.';
    }
    if (matId != ApexCraft.slagId) return '${def.bossSources}. $meter';
    final crystalOpen = DungeonCatalog.isUnlocked(
      'crystal',
      GameLogic.partyMeanLevel(state),
      state.highestDungeonCleared,
    );
    if (GameLogic.endgameUnlocked(state)) {
      return 'Drops: Gauntlet and Crystal Spire bosses. $meter';
    }
    if (crystalOpen) {
      return 'Drops: Crystal Spire bosses. Gauntlet after party '
          'Lv${GameLogic.maxHeroLevel}. $meter';
    }
    final need = DungeonCatalog.unlockHeroLevel(DungeonCatalog.byId('crystal'));
    return 'Drops after Crystal Spire when your party reaches Lv$need. $meter';
  }

  static int _haveForMat(GameState state, String matId) {
    if (matId == ApexCraft.shardAnyId) {
      return ApexCraft.ownedShardCount(state.craftMaterials);
    }
    return state.craftMaterials[matId] ?? 0;
  }

  static EquipmentItem? _existingPiece(
    GameState state,
    HeroClassId classId,
    SpecRoleTag role,
    EquipmentSlot slot,
  ) {
    return ApexForge.findOwnedApex(
      state,
      ApexCraft.pieceId(classId: classId, role: role, slot: slot),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = director.state;
    if (!MenuTabs.showCraft(state)) {
      return Text(
        'FORGE opens after your first boss.',
        textAlign: TextAlign.center,
        style: GameTheme.readable(color: GameTheme.parchmentDim),
      );
    }
    final md = state.metaDepth;
    final roles = ApexCraft.validRolesFor(_apexClass).toList();
    final existingItem = _existingPiece(
      state,
      _apexClass,
      _apexRole,
      _apexSlot,
    );
    final ownedRank = existingItem?.apexRank ?? 0;
    final rankCap = ApexCraft.maxRank(state.ascensionLevel);
    final pricingRank = existingItem == null
        ? 1
        : (ownedRank < rankCap ? ownedRank + 1 : ownedRank);
    final fromRank = existingItem == null ? 0 : ownedRank;
    final recipeCosts = existingItem == null
        ? ApexCraft.absoluteCost(
            classId: _apexClass,
            role: _apexRole,
            slot: _apexSlot,
            rank: 1,
          )
        : ownedRank >= rankCap
        ? const <String, int>{}
        : ApexCraft.upgradeDeltaCost(
            classId: _apexClass,
            role: _apexRole,
            slot: _apexSlot,
            fromRank: ownedRank,
            toRank: pricingRank,
          );
    final canCraft = GameLogic.canCraftApex(
      state,
      classId: _apexClass,
      role: _apexRole,
      slot: _apexSlot,
    );
    final canUpgrade =
        existingItem != null &&
        GameLogic.canUpgradeApex(state, existingItem.id);
    final weaponGate =
        _apexSlot != EquipmentSlot.weapon &&
        !GameLogic.hasApexWeaponRank1(state, _apexClass, _apexRole);
    final shortages = GameLogic.apexSortedMatShortages(
      state,
      classId: _apexClass,
      role: _apexRole,
      slot: _apexSlot,
      rank: existingItem == null ? 1 : pricingRank,
      fromRank: fromRank,
    );
    final targetMatId = GameLogic.resolveApexTargetMatId(state);
    final targetDef = targetMatId != null
        ? ApexCraft.materialsById[targetMatId]
        : null;
    final targetProgress = md.apexTargetProgress;
    final targetRequired = ApexCraft.targetMeterRequired;
    final bossesLeft = GameLogic.apexBossesUntilTargetGrant(state);
    final manualTarget = md.apexTargetMatId.isNotEmpty;
    final goalLabel =
        '${HeroSpecs.classLabel(_apexClass)} · '
        '${_slotLabel(_apexSlot, _apexClass, _apexRole)} · '
        '${existingItem == null ? 'R1' : 'R$ownedRank'}';
    final String primaryLabel;
    final VoidCallback? primaryAction;
    if (existingItem == null) {
      primaryLabel = 'FORGE R1';
      primaryAction = canCraft
          ? () => _guardedPrimary(
              () => director.craftApex(
                classId: _apexClass,
                role: _apexRole,
                slot: _apexSlot,
              ),
            )
          : null;
    } else if (ownedRank >= rankCap) {
      primaryLabel = 'MAX RANK';
      primaryAction = null;
    } else {
      primaryLabel = 'UPGRADE → R$pricingRank';
      primaryAction = canUpgrade
          ? () => _guardedPrimary(() => director.upgradeApex(existingItem.id))
          : null;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MenuChrome.fold(
          title: 'Pick a hero and slot, then craft Apex gear.',
          subtitle:
              'Weapon first. Bosses fill the meter for the target you set here.',
          children: [
            Text(
              'Opening this sheet saves that goal. Keeps through Rebirth. '
              'DPS roll Crit + Haste; healers Mp5 + Crit + Haste.',
              style: GameTheme.hint(color: GameTheme.parchmentDim),
            ),
          ],
        ),
        const SizedBox(height: 8),
        MenuChrome.sectionLabelScoped('HERO'),
        _heroPicker(state),
        const SizedBox(height: 8),
        MenuChrome.sectionLabelScoped('SLOT'),
        _slotPicker(state),
        const SizedBox(height: 10),
        MenuChrome.sectionLabelScoped('RECIPE'),
        Text(
          '$goalLabel${_pieceWhere(state, existingItem)}',
          style: GameTheme.readable(color: GameTheme.torchHot),
        ),
        const SizedBox(height: 2),
        Text(
          ApexCraft.maxRankLabel(state.ascensionLevel),
          style: GameTheme.hint(color: GameTheme.parchmentDim),
        ),
        if (ApexCraft.rankUnlockHint(state.ascensionLevel)
            case final hint?) ...[
          const SizedBox(height: 2),
          Text(hint, style: GameTheme.hint(color: GameTheme.parchmentDim)),
        ],
        ..._rankPreview(state, existingItem, pricingRank, rankCap),
        const SizedBox(height: 6),
        for (final e in recipeCosts.entries)
          _matProgressRow(
            state,
            e.key,
            e.value,
            selected: e.key == targetMatId,
            onTap: () {
              director.setApexTargetMat(e.key);
              setState(() {});
            },
          ),
        if (weaponGate) ...[
          const SizedBox(height: 4),
          Text(
            'Craft weapon R1 first for this class/role.',
            style: GameTheme.hint(color: GameTheme.bloodLit),
          ),
        ],
        if (shortages.isNotEmpty && targetDef != null) ...[
          const SizedBox(height: 8),
          _farmMeter(
            state: state,
            targetDef: targetDef,
            targetProgress: targetProgress,
            targetRequired: targetRequired,
            bossesLeft: bossesLeft,
            manualTarget: manualTarget,
          ),
        ],
        const SizedBox(height: 8),
        GameButton(label: primaryLabel, onPressed: primaryAction),
        if (_craftBlockReason(
              existing: existingItem,
              ownedRank: ownedRank,
              rankCap: rankCap,
              canAct: primaryAction != null,
              weaponGate: weaponGate,
            )
            case final reason?) ...[
          const SizedBox(height: 4),
          Text(reason, style: GameTheme.hint(color: GameTheme.bloodLit)),
        ],
        const SizedBox(height: 8),
        _materialsBag(state),
        const SizedBox(height: 4),
        _changeGoalSection(roles),
        const SizedBox(height: 4),
        _vaultSection(state),
        if (GameLogic.endgameUnlocked(state)) ...[
          const SizedBox(height: 8),
          Builder(
            builder: (_) {
              final month = GameLogic.isoMonthKey(DateTime.now().toUtc());
              final clearedThisMonth =
                  state.metaDepth.apexTrialMonthKey == month &&
                  state.metaDepth.apexTrialCleared;
              final apexNames = <String>[
                for (final hero in state.heroes)
                  for (final item in hero.equipped.values)
                    if (item.isApex) item.name,
              ];
              final apexLine = apexNames.isEmpty
                  ? 'This month the trial counts Apex only. None is worn yet.'
                  : 'This month the trial counts ${apexNames.take(2).join(', ')}.';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    apexLine,
                    textAlign: TextAlign.center,
                    style: GameTheme.hint(color: GameTheme.torchHot),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Worn gear that is not Apex counts as empty. TRAIN and blessings still apply.',
                    textAlign: TextAlign.center,
                    style: GameTheme.hint(color: GameTheme.parchmentDim),
                  ),
                  const SizedBox(height: 6),
                  GameButton(
                    label: clearedThisMonth
                        ? 'FORGE TRIAL · cleared this month'
                        : 'START FORGE TRIAL',
                    style: GameButtonStyle.grey,
                    onPressed: clearedThisMonth || state.inDungeon
                        ? null
                        : director.startApexTrial,
                  ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  static String _pieceWhere(GameState state, EquipmentItem? item) {
    if (item == null) return '';
    for (final hero in state.heroRoster) {
      for (final worn in hero.equipped.values) {
        if (worn.id == item.id && worn.isApex) return ' · worn';
      }
    }
    if (state.gearStash.any((g) => g.id == item.id && g.isApex)) {
      return ' · in bag';
    }
    if (state.apexVault.any((g) => g.id == item.id && g.isApex)) {
      return ' · in vault';
    }
    return '';
  }

  List<Widget> _rankPreview(
    GameState state,
    EquipmentItem? existing,
    int pricingRank,
    int rankCap,
  ) {
    if (existing != null && existing.apexRank >= rankCap) {
      return [
        const SizedBox(height: 4),
        ApexHubPanel.statChips(existing.statsLine),
      ];
    }
    final next = ApexCraft.buildItem(
      classId: _apexClass,
      role: _apexRole,
      slot: _apexSlot,
      rank: pricingRank,
      ascensionLevel: state.ascensionLevel,
    );
    if (existing == null) {
      return [
        const SizedBox(height: 4),
        Text(
          'Crafted at Rebirth ${state.ascensionLevel} power',
          style: GameTheme.hint(color: GameTheme.parchmentDim),
        ),
        const SizedBox(height: 4),
        ApexHubPanel.statChips(next.statsLine),
      ];
    }
    return [
      const SizedBox(height: 4),
      Text('NOW', style: GameTheme.hint(color: GameTheme.parchmentDim)),
      const SizedBox(height: 2),
      ApexHubPanel.statChips(existing.statsLine, dim: true),
      const SizedBox(height: 4),
      Text('NEXT RANK', style: GameTheme.hint(color: GameTheme.torchHot)),
      const SizedBox(height: 2),
      ApexHubPanel.statChips(_statDelta(existing, next)),
    ];
  }

  static String _statDelta(EquipmentItem from, EquipmentItem to) {
    final bits = <String>[];
    // Same numbers as the NOW chips ([EquipmentItem.statsLine]): a legacy
    // piece keeps Armor and Sta in its old fields, so compare the resolved
    // values, or the row quotes a gain the piece already has (IP-236).
    final fromLevel = from.effectiveItemLevel;
    final toLevel = to.effectiveItemLevel;
    if (fromLevel != toLevel) {
      bits.add('i$fromLevel→i$toLevel');
    } else {
      bits.add('i$toLevel');
    }
    void add(String name, int before, int after, {String unit = ''}) {
      final delta = after - before;
      if (delta == 0) return;
      bits.add('${delta > 0 ? '+' : ''}$delta$unit $name');
    }

    add('Str', from.strengthBonus, to.strengthBonus);
    add('Agi', from.agilityBonus, to.agilityBonus);
    add('Sta', from.resolvedStamina, to.resolvedStamina);
    add('Int', from.intellectBonus, to.intellectBonus);
    add('Spi', from.spiritBonus, to.spiritBonus);
    add('SP', from.spellPowerBonus, to.spellPowerBonus);
    add('Armor', from.resolvedArmor, to.resolvedArmor);
    add('AP', from.attackBonus, to.attackBonus);
    add('Mp5', from.mp5Bonus, to.mp5Bonus);
    add('CRIT', from.critChanceBonus, to.critChanceBonus, unit: '%');
    add('Mastery', from.masteryBonus, to.masteryBonus);
    add('Haste', from.attackSpeedBonus, to.attackSpeedBonus, unit: '%');
    add('MOVE', from.moveSpeedBonus, to.moveSpeedBonus, unit: '%');
    return bits.join(' · ');
  }

  static String? _craftBlockReason({
    required EquipmentItem? existing,
    required int ownedRank,
    required int rankCap,
    required bool canAct,
    required bool weaponGate,
  }) {
    if (canAct || weaponGate) return null;
    if (existing != null && ownedRank >= rankCap) return null;
    return 'Need the materials above.';
  }

  Widget _heroPicker(GameState state) {
    final heroes = [
      for (final h in state.heroes)
        if (ApexCraft.isValidPair(h.spec.classId, h.spec.roleTag)) h,
    ];
    if (heroes.isEmpty) {
      return Text(
        'No active heroes for craft. Open Other classes below.',
        style: GameTheme.section(color: GameTheme.parchmentDim),
      );
    }
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var i = 0; i < heroes.length; i++)
          Builder(
            builder: (context) {
              final h = heroes[i];
              final classId = h.spec.classId;
              final role = h.spec.roleTag;
              final selected = _apexClass == classId && _apexRole == role;
              // Name first, class second, as everywhere else (polish7 P004).
              final name = h.displayName(plainEnglish: false);
              final chipLabel = name == h.roleLabel
                  ? name
                  : '$name · ${h.roleLabel}';
              return Semantics(
                button: true,
                selected: selected,
                label: chipLabel,
                child: MenuChrome.chip(
                  label: chipLabel,
                  selected: selected,
                  onTap: () {
                    final keepSlot =
                        selected &&
                        ApexCraft.craftSlotsFor(
                          classId,
                          role,
                        ).contains(_apexSlot);
                    final slot = keepSlot
                        ? _apexSlot
                        : (ApexForge.nextSlotForPair(state, classId, role) ??
                              EquipmentSlot.weapon);
                    _setCraftGoal(classId, role, slot);
                  },
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _slotPicker(GameState state) {
    final slots = ApexCraft.craftSlotsFor(_apexClass, _apexRole);
    // Wraps to a second row instead of cutting "LEG" at 360 (polish7 P020).
    return Wrap(
      key: ApexHubPanel.slotChipsKey,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var i = 0; i < slots.length; i++)
          Builder(
            builder: (context) {
              final slot = slots[i];
              final rank =
                  _existingPiece(
                    state,
                    _apexClass,
                    _apexRole,
                    slot,
                  )?.apexRank ??
                  0;
              final next = ApexForge.nextSlotForPair(
                state,
                _apexClass,
                _apexRole,
              );
              final chipLabel = _slotLabel(slot, _apexClass, _apexRole);
              final chipValue = rank > 0
                  ? 'R$rank'
                  : (slot == next ? 'NEXT' : null);
              final chip = Semantics(
                button: true,
                selected: _apexSlot == slot,
                label: chipValue == null ? chipLabel : '$chipLabel $chipValue',
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: GameTheme.minTouch,
                    minHeight: GameTheme.minTouch,
                  ),
                  child: MenuChrome.chip(
                    label: chipLabel,
                    value: chipValue,
                    selected: _apexSlot == slot,
                    minWidth: GameTheme.minTouch,
                    onTap: () => _setCraftGoal(_apexClass, _apexRole, slot),
                  ),
                ),
              );
              if (slot == next || (next == null && i == 0)) {
                return TutorialSpot(id: TutorialAnchor.craft, child: chip);
              }
              return chip;
            },
          ),
      ],
    );
  }

  Widget _farmMeter({
    required GameState state,
    required CraftMatDef targetDef,
    required int targetProgress,
    required int targetRequired,
    required int bossesLeft,
    required bool manualTarget,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: MenuChrome.cardBox(selected: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            manualTarget
                ? 'Farm locked: ${targetDef.name}'
                : 'Farm: ${targetDef.name}',
            style: GameTheme.section(color: GameTheme.torchHot),
          ),
          Text(
            _farmSources(state, targetDef.id),
            style: GameTheme.hint(color: GameTheme.parchmentDim),
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(GameTheme.radiusHud),
            child: LinearProgressIndicator(
              value: targetRequired > 0
                  ? (targetProgress / targetRequired).clamp(0.0, 1.0)
                  : 0,
              minHeight: 6,
              backgroundColor: GameTheme.panelInset,
              color: GameTheme.mossLit,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '$targetProgress / $targetRequired · '
            '${bossesLeft <= 0 ? 'READY on next boss' : 'about $bossesLeft boss${bossesLeft == 1 ? '' : 'es'}'}',
            style: GameTheme.hint(color: GameTheme.mossLit),
          ),
          if (manualTarget) ...[
            const SizedBox(height: 4),
            GameButton(
              label: 'Use auto target',
              style: GameButtonStyle.grey,
              onPressed: () {
                director.clearApexTargetMatOverride();
                setState(() {});
              },
            ),
          ],
        ],
      ),
    );
  }

  /// Unworn Apex: the vault plus any piece an old save or bag overflow left
  /// in the bag. The recipe line already says "in bag", so the list and the
  /// equip buttons must show that piece too (IP-075, IP-076).
  Widget _vaultSection(GameState state) {
    final bagApex = [
      for (final item in state.gearStash)
        if (item.isApex) item,
    ];
    final count = state.apexVault.length + bagApex.length;
    return MenuChrome.fold(
      title: 'VAULT ($count)',
      subtitle: count == 0 ? 'Empty — craft to fill' : 'Equip crafted Apex',
      children: [
        if (count == 0)
          Text(
            'Empty — craft to fill. Auto-equip runs after craft when a hero matches.',
            style: GameTheme.hint(color: GameTheme.parchmentDim),
          )
        else ...[
          GameButton(
            label: 'EQUIP ALL',
            style: GameButtonStyle.grey,
            onPressed: () {
              director.autoEquipAllApex();
              setState(() {});
            },
          ),
          const SizedBox(height: 6),
          for (final item in state.apexVault)
            _vaultCard(state, item, inBag: false),
          for (final item in bagApex) _vaultCard(state, item, inBag: true),
        ],
      ],
    );
  }

  Widget _materialsBag(GameState state) {
    final owned = ApexCraft.materials
        .where(
          (m) =>
              m.id != ApexCraft.shardAnyId &&
              (state.craftMaterials[m.id] ?? 0) > 0,
        )
        .toList();
    final top = owned.isEmpty
        ? null
        : owned.reduce(
            (a, b) =>
                (state.craftMaterials[a.id] ?? 0) >=
                    (state.craftMaterials[b.id] ?? 0)
                ? a
                : b,
          );
    final subtitle = owned.isEmpty
        ? 'Empty — clear bosses in PUSH'
        : '${owned.length} type${owned.length == 1 ? '' : 's'}'
              '${top == null ? '' : ' · ${top.name} ×${state.craftMaterials[top.id] ?? 0}'}';

    return MenuChrome.fold(
      title: 'MATERIALS (${owned.length})',
      subtitle: subtitle,
      children: [
        if (owned.isEmpty)
          Text(
            'No materials yet — clear bosses in PUSH.',
            style: GameTheme.hint(color: GameTheme.parchmentDim),
          )
        else
          for (final m in owned)
            Container(
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: MenuChrome.cardBox(),
              child: Row(
                children: [
                  GameIcon.asset(_matIcon(m.family), size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      m.name,
                      style: GameTheme.section(color: GameTheme.parchment),
                    ),
                  ),
                  Text(
                    '×${state.craftMaterials[m.id] ?? 0}',
                    style: GameTheme.section(color: GameTheme.torchHot),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  Widget _changeGoalSection(List<SpecRoleTag> roles) {
    return MenuChrome.fold(
      title: 'Other classes',
      subtitle:
          '${HeroSpecs.classLabel(_apexClass)} · ${_roleLabel(_apexRole)}',
      children: [
        Text(
          'Craft for a class that is not in the active party. Slots stay in the row above.',
          style: GameTheme.hint(color: GameTheme.parchmentDim),
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in HeroClassId.values)
                MenuChrome.chip(
                  label: HeroSpecs.classLabel(c),
                  selected: _apexClass == c,
                  onTap: () {
                    _setCraftGoal(
                      c,
                      ApexCraft.validRolesFor(c).first,
                      EquipmentSlot.weapon,
                    );
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final r in roles)
                MenuChrome.chip(
                  label: _roleLabel(r),
                  selected: _apexRole == r,
                  onTap: () {
                    final slots = ApexCraft.craftSlotsFor(_apexClass, r);
                    final slot = slots.contains(_apexSlot)
                        ? _apexSlot
                        : EquipmentSlot.weapon;
                    _setCraftGoal(_apexClass, r, slot);
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _matProgressRow(
    GameState state,
    String matId,
    int need, {
    required bool selected,
    required VoidCallback onTap,
  }) {
    final have = _haveForMat(state, matId);
    final def = ApexCraft.materialsById[matId];
    final family = def?.family ?? CraftMatFamily.shard;
    final label = matId == ApexCraft.shardAnyId
        ? 'Zone Shards (any)'
        : (def?.name ?? matId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        button: true,
        selected: selected,
        label: '$label, $have of $need',
        onTap: onTap,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(GameTheme.radiusSm),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: GameTheme.minTouch),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: MenuChrome.listCard(selected: selected),
                child: Row(
                  children: [
                    GameIcon.asset(_matIcon(family), size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$label  $have/$need',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GameTheme.section(
                              color: have >= need
                                  ? GameTheme.clear
                                  : GameTheme.bloodLit,
                            ),
                          ),
                          if (have < need)
                            Text(
                              _farmSources(state, matId),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GameTheme.hint(
                                color: GameTheme.parchmentDim,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _vaultCard(
    GameState state,
    EquipmentItem item, {
    required bool inBag,
  }) {
    final bestHero = GameLogic.apexBestHeroIndexForItem(state, item);
    final blockReason = bestHero != null
        ? null
        : GameLogic.apexEquipBlockReason(
            inBag ? GameLogic.moveBagApexToVault(state, item.id) : state,
            item.id,
          );

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(8),
      decoration: MenuChrome.cardBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${item.name}  R${item.apexRank}',
            style: GameTheme.section(color: GameTheme.torchHot),
          ),
          Text(
            inBag ? 'In bag' : 'In vault',
            style: GameTheme.hint(color: GameTheme.parchmentDim),
          ),
          const SizedBox(height: 4),
          GameButton(
            label: bestHero != null
                ? 'Equip on ${state.heroes[bestHero].roleLabel}'
                : (blockReason ?? 'No matching hero in party'),
            onPressed: bestHero != null
                ? () {
                    if (inBag) {
                      director.equipApexFromBag(item.id, heroIndex: bestHero);
                    } else {
                      director.equipFromApexVault(item.id, heroIndex: bestHero);
                    }
                    setState(() {});
                  }
                : null,
          ),
        ],
      ),
    );
  }

  static String _roleLabel(SpecRoleTag r) => switch (r) {
    SpecRoleTag.tank => 'Tank',
    SpecRoleTag.healer => 'Healer',
    SpecRoleTag.meleeDps => 'Melee DPS',
    SpecRoleTag.rangedDps => 'Ranged DPS',
    SpecRoleTag.caster => 'Caster',
  };

  String _slotLabel(EquipmentSlot s, HeroClassId classId, SpecRoleTag role) {
    if (s == EquipmentSlot.offHand) {
      return switch (ApexCraft.apexOffHandKind(classId, role)) {
        OffHandKind.shield => 'SHIELD',
        OffHandKind.frill => 'TOME',
        OffHandKind.weapon => 'OFFHAND',
        null => 'OFFHAND',
      };
    }
    return CharacterEquipPanel.slotLabels[s] ?? s.name;
  }
}
