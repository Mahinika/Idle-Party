import 'package:flutter/material.dart';

import '../../core/game_director.dart';
import '../../core/game_logic.dart';
import '../../core/chase_contract.dart';
import '../../core/keystone.dart';
import '../../core/local_season.dart';
import '../game_icon.dart';
import '../game_theme.dart';
import '../kenney_button.dart';
import '../menu_chrome.dart';
import '../web_click_bridge.dart';
import 'farm_strength_picker.dart';

/// Keystone run prefs — set before entering a dungeon (Mythic+-style).
class ChallengeToggles extends StatefulWidget {
  const ChallengeToggles({
    super.key,
    required this.director,
    this.collapsed = false,
    this.lockExpanded = false,
    this.foldEssays = false,
    this.onEnter,
  });

  /// KEY sheet: ENTER right under the dial (audit F034). Null hides it.
  final VoidCallback? onEnter;

  static const Key enterKey = ValueKey('key-dial-enter');
  static const Key valueKey = ValueKey('key-dial-value');
  static const String nextEnterLine =
      'The dial applies on your next ENTER from town.';

  static String enterLabel(int level) =>
      level <= 0 ? 'ENTER' : 'ENTER KEY +$level';
  final GameDirector director;
  final bool collapsed;

  /// KEY sheet: keep dial visible — accidental collapse looked like an empty tab.
  final bool lockExpanded;

  /// KEY sheet: dial stays open. Affix essays, week, and the vault sit in a fold.
  final bool foldEssays;

  @override
  State<ChallengeToggles> createState() => _ChallengeTogglesState();
}

class _ChallengeTogglesState extends State<ChallengeToggles> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    if (widget.lockExpanded) {
      _expanded = true;
      return;
    }
    final keyOn =
        widget.director.state.hardmodeLevel > 0 ||
        GameLogic.endgameUnlocked(widget.director.state) ||
        widget.director.state.challengeBossRush ||
        widget.director.state.challengeNoFlask ||
        widget.director.state.challengeTiny;
    _expanded = !widget.collapsed || keyOn;
  }

  @override
  Widget build(BuildContext context) {
    final director = widget.director;
    final state = director.state;
    final md = state.metaDepth;
    final maxKey = state.effectiveMaxHardmode;
    final vaultReady = GameLogic.canClaimDailyVault(state);
    final affixes = Keystone.previewAffixes(state);
    final vaultE = GameLogic.dailyVaultClaimPreviewEssence(state);
    final weekKey = md.weeklyKey.isNotEmpty
        ? md.weeklyKey
        : GameLogic.isoWeekKey(DateTime.now().toUtc());
    final week = LocalSeasonCatalog.forWeekKey(weekKey);
    final weekClaimed = LocalSeasonCatalog.weekGoalClaimed(state, week);
    final weekReady = LocalSeasonCatalog.weekGoalReady(state, week);
    final weekAlmost = LocalSeasonCatalog.weekGoalAlmost(state, week);
    final month = LocalSeasonCatalog.forMonthKey(
      md.seasonKey.contains('·')
          ? md.seasonKey.split('·').last.trim()
          : GameLogic.isoMonthKey(DateTime.now().toUtc()),
    );
    final activeBits = <String>[
      if (state.hardmodeLevel > 0) 'KEY+${state.hardmodeLevel}',
      if (state.challengeBossRush) 'Boss Rush',
      if (state.challengeNoFlask) 'No Flask',
      if (state.challengeTiny) 'Tiny',
      if (vaultReady) 'Vault ready',
    ];
    final chase = ChaseContract.fromState(state);

    final headerLabel = _expanded
        ? (activeBits.isEmpty ? '▾ KEY +0' : '▾ KEY ${activeBits.join(' · ')}')
        : (activeBits.isEmpty ? '▸ KEY +0' : '▸ KEY ${activeBits.join(' · ')}');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.lockExpanded)
          WebClickScope(
            label: headerLabel,
            onPressed: widget.lockExpanded
                ? null
                : () => setState(() => _expanded = !_expanded),
            child: Semantics(
              button: !widget.lockExpanded,
              label: headerLabel,
              excludeSemantics: true,
              child: InkWell(
                onTap: widget.lockExpanded
                    ? null
                    : () => setState(() => _expanded = !_expanded),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Text(
                        widget.lockExpanded
                            ? 'KEY'
                            : (_expanded ? '▾ KEY' : '▸ KEY'),
                        style: GameTheme.hint(color: GameTheme.torchHot),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          activeBits.isEmpty ? 'off' : activeBits.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GameTheme.section(
                            color: GameTheme.parchmentDim,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (_expanded || widget.lockExpanded) ...[
          const SizedBox(height: 4),
          _HardmodeStepper(
            level: state.hardmodeLevel,
            maxLevel: maxKey,
            onChanged: director.setHardmodeLevel,
          ),
          const SizedBox(height: 4),
          Text(
            state.hardmodeLevel <= 0
                ? 'Normal caves. Loot bonus starts at KEY +1.'
                : 'Loot +${Keystone.lootItemLevelBonus(state.hardmodeLevel)} iLvl · ${Keystone.goldMulLabel(state.hardmodeLevel)}',
            textAlign: TextAlign.center,
            style: GameTheme.hint(color: GameTheme.parchmentDim),
          ),
          if (widget.onEnter != null) ...[
            // FARM strength is picked with the key, before ENTER.
            if (FarmStrengthPicker.showBeforeEnter(state)) ...[
              const SizedBox(height: 6),
              FarmStrengthPicker(director: director),
            ],
            const SizedBox(height: 6),
            if (state.inDungeon)
              Text(
                ChallengeToggles.nextEnterLine,
                textAlign: TextAlign.center,
                style: GameTheme.hint(color: GameTheme.torchHot),
              )
            else
              GameButton(
                key: ChallengeToggles.enterKey,
                label: ChallengeToggles.enterLabel(state.hardmodeLevel),
                style: GameButtonStyle.gold,
                primary: true,
                onPressed: widget.onEnter,
              ),
          ],
          ...() {
            final essays = <Widget>[
              if (GameLogic.endgameUnlocked(state)) ...[
                const SizedBox(height: 4),
                Text(
                  Keystone.weekFightLine(weekKey),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GameTheme.hint(color: GameTheme.torchHot),
                ),
              ],
              if (affixes.isNotEmpty) ...[
                const SizedBox(height: 4),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final a in affixes)
                      _KeyAffixChip(
                        label: Keystone.label(a),
                        blurb: Keystone.blurb(a),
                        risk: Keystone.riskTier(a),
                      ),
                  ],
                ),
              ],
              if (week.hasGoal) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: MenuChrome.cardBox(
                    selected: weekReady || weekAlmost,
                  ),
                  child: Column(
                    children: [
                      Text(
                        weekReady
                            ? 'WEEK GOAL READY'
                            : weekAlmost
                            ? 'WEEK GOAL ALMOST'
                            : 'WEEK GOAL',
                        textAlign: TextAlign.center,
                        style: GameTheme.hint(
                          color: weekReady || weekAlmost
                              ? GameTheme.torchHot
                              : GameTheme.parchmentDim,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        week.name,
                        textAlign: TextAlign.center,
                        style: GameTheme.section(color: GameTheme.parchment),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        weekClaimed
                            ? 'Claimed · ${week.titleReward ?? week.name}'
                            : '${week.blurb}\n'
                                  '${LocalSeasonCatalog.weekProgressLabel(state, week)}'
                                  '${weekReady ? ' · auto-claims on hub sync' : ''}',
                        textAlign: TextAlign.center,
                        style: GameTheme.hint(color: GameTheme.parchmentDim),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: _ChallengeChip(
                      label: 'BOSS RUSH',
                      active: state.challengeBossRush,
                      onTap: () => director.setChallengeBossRush(
                        !state.challengeBossRush,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ChallengeChip(
                      label: 'NO FLASK',
                      active: state.challengeNoFlask,
                      onTap: () =>
                          director.setChallengeNoFlask(!state.challengeNoFlask),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Boss Rush: tougher elite packs (not extra bosses) · +2e on clear · '
                  'No Flask: healing flasks disabled · +2e on clear',
                  textAlign: TextAlign.center,
                  style: GameTheme.hint(color: GameTheme.parchmentDim),
                ),
              ),
              const SizedBox(height: 6),
              _ChallengeChip(
                label: 'TINY (3 heroes)',
                active: state.challengeTiny,
                onTap: () => director.setChallengeTiny(!state.challengeTiny),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Tiny: 3 heroes max · +2e on clear (not a harder threat)',
                  textAlign: TextAlign.center,
                  style: GameTheme.hint(color: GameTheme.parchmentDim),
                ),
              ),
              if (state.metaDepth.challengeBestBossRushKey > 0 ||
                  state.metaDepth.challengeBestNoFlaskKey > 0 ||
                  state.metaDepth.challengeBestTinyKey > 0) ...[
                const SizedBox(height: 4),
                Text(
                  'PB · Rush +${state.metaDepth.challengeBestBossRushKey} · '
                  'No Flask +${state.metaDepth.challengeBestNoFlaskKey} · '
                  'Tiny +${state.metaDepth.challengeBestTinyKey}',
                  textAlign: TextAlign.center,
                  style: GameTheme.hint(color: GameTheme.parchmentDim),
                ),
              ],
              Text(
                'Party power ${GameLogic.partyPowerScore(state)} · '
                'levels, worn gear, Rebirth, blessings, Apex, Full Bench, endgame unlock',
                textAlign: TextAlign.center,
                style: GameTheme.hint(color: GameTheme.mossLit),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: MenuChrome.cardBox(selected: vaultReady),
                child: Column(
                  children: [
                    Text(
                      'DAILY VAULT',
                      textAlign: TextAlign.center,
                      style: GameTheme.hint(
                        color: vaultReady
                            ? GameTheme.torchHot
                            : GameTheme.parchmentDim,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      md.dailyVaultClaimed
                          ? 'Today: claimed'
                          : 'Today: clears ${md.dailyVaultClears}/'
                                '${GameLogic.dailyVaultClearTarget}'
                                ' · best timed KEY +${md.dailyBestTimedKey}'
                                '${vaultReady ? ' · ready' : ''}',
                      textAlign: TextAlign.center,
                      style: GameTheme.hint(color: GameTheme.parchmentDim),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      md.seasonKey.isEmpty
                          ? 'Season: rotating…'
                          : 'Season: ${month.name}',
                      textAlign: TextAlign.center,
                      style: GameTheme.hint(color: GameTheme.parchmentDim),
                    ),
                    if (md.seasonKey.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        '+${GameLogic.seasonWeeklyBonusEssence} essence on the '
                        'first vault claim this month',
                        textAlign: TextAlign.center,
                        style: GameTheme.hint(color: GameTheme.mossLit),
                      ),
                    ],
                    if (GameLogic.checkInActive(state)) ...[
                      const SizedBox(height: 2),
                      Text(
                        GameLogic.checkInWelcomeLine(state),
                        textAlign: TextAlign.center,
                        style: GameTheme.hint(color: GameTheme.mossLit),
                      ),
                    ],
                    if (vaultReady) ...[
                      const SizedBox(height: 6),
                      GameButton(
                        label:
                            'CLAIM VAULT · +${OfflineProgressResult.groupedCount(vaultE)} essence · +1 Cinder',
                        onPressed: director.claimDailyVault,
                      ),
                    ],
                  ],
                ),
              ),
              if (GameLogic.endgameUnlocked(state)) ...[
                const SizedBox(height: 6),
                Text(
                  'Hub hunt · ${chase.title}',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GameTheme.hint(color: GameTheme.torchHot),
                ),
              ],
              const SizedBox(height: 2),
              Text(
                !GameLogic.endgameUnlocked(state)
                    ? 'KEY unlocks when every active hero is Lv${GameLogic.maxHeroLevel}, '
                          'with Gauntlet, Ranked GR, Farm Rift, Ashen, and Craft Trial.'
                    : 'Timed boss under par upgrades KEY. Vault: 1 clear or timed KEY+2. Keys keep going past +${Keystone.campaignCap}.',
                textAlign: TextAlign.center,
                style: GameTheme.hint(color: GameTheme.parchmentDim),
              ),
            ];
            if (!widget.foldEssays) return essays;
            return <Widget>[
              MenuChrome.fold(
                title: 'AFFIXES',
                subtitle: 'Week, challenges, and the vault',
                initiallyExpanded: false,
                children: essays,
              ),
            ];
          }(),
        ],
      ],
    );
  }
}

class _HardmodeStepper extends StatelessWidget {
  const _HardmodeStepper({
    required this.level,
    required this.maxLevel,
    required this.onChanged,
  });
  final int level;
  final int maxLevel;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: MenuChrome.cardBox(selected: level > 0),
      child: Row(
        children: [
          MenuChrome.stepperButton(
            label: 'KEY -',
            sign: '-',
            chunky: true,
            onPressed: level > 0 ? () => onChanged(level - 1) : null,
          ),
          Expanded(
            child: Column(
              children: [
                // A big "KEY +0" between chunky buttons (audit F035).
                Text(
                  'KEY +$level',
                  key: ChallengeToggles.valueKey,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GameTheme.button(
                    color: level > 0 ? GameTheme.torchHot : GameTheme.parchment,
                  ),
                ),
                if (level > 0) ...[
                  const SizedBox(height: 2),
                  Text(
                    level < maxLevel
                        ? 'Higher keys stay open'
                        : 'Clear this key to unlock +${level + 1}',
                    textAlign: TextAlign.center,
                    style: GameTheme.hint(color: GameTheme.parchmentDim),
                  ),
                ],
              ],
            ),
          ),
          MenuChrome.stepperButton(
            label: 'KEY +',
            sign: '+',
            chunky: true,
            onPressed: level < maxLevel ? () => onChanged(level + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _KeyAffixChip extends StatelessWidget {
  const _KeyAffixChip({
    required this.label,
    required this.blurb,
    required this.risk,
  });

  final String label;
  final String blurb;
  final String risk;

  Color get _riskColor => switch (risk) {
    'Soft' => GameTheme.mossLit,
    'Brutal' => GameTheme.bloodLit,
    _ => GameTheme.accentWarn,
  };

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context).width;
    final cap = screen - 48 < 160 ? 160.0 : screen - 48;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: cap),
      child: _chip(),
    );
  }

  Widget _chip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: GameTheme.panelInset,
        borderRadius: BorderRadius.circular(GameTheme.radiusSm),
        border: Border.all(color: _riskColor.withValues(alpha: 0.65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GameIcon.asset(
            switch (risk) {
              'Soft' => UiIcon.heart,
              'Brutal' => UiIcon.skull,
              _ => UiIcon.star,
            },
            size: 12,
            color: _riskColor,
          ),
          const SizedBox(width: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: _riskColor.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Text(risk, style: GameTheme.hint(color: _riskColor)),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '$label · $blurb',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GameTheme.hint(color: GameTheme.parchment),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChallengeChip extends StatelessWidget {
  const _ChallengeChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return WebClickScope(
      label: label,
      onPressed: onTap,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(4),
            child: Container(
              constraints: const BoxConstraints(minHeight: GameTheme.minTouch),
              alignment: Alignment.center,
              decoration: MenuChrome.listCard(selected: active),
              child: Text(
                label,
                style: GameTheme.readable(
                  color: active ? GameTheme.torchHot : GameTheme.parchmentDim,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
