import 'dart:async';

import 'package:flutter/material.dart';

import '../core/game_logic.dart';
import '../core/gear/gear_upgrade_copy.dart';
import '../core/party_name_filter.dart';
import '../core/starter_gear.dart';
import '../models/hero.dart';
import '../core/party_fit.dart';
import '../models/hero_spec.dart';
import 'game_theme.dart';
import 'hero_doll_sprite.dart';
import 'hero_look_row.dart';
import 'kenney_button.dart';
import 'menu_chrome.dart';
import 'web_click_bridge.dart';

/// Pick exactly [GameLogic.starterPartySize] heroes: slot 1 tank, slot 2 healer,
/// slot 3 DPS (starter kits only). Each slot keeps its own [HeroRace] and
/// [HeroSex]. The editor switches between **CLASS** and **RACE**.
class NewGamePartyPicker extends StatefulWidget {
  /// Class filter tabs (wrap, polish7 P010).
  static const classTabsKey = ValueKey('party-picker-class-tabs');

  const NewGamePartyPicker({
    super.key,
    required this.onConfirm,
    required this.onBack,
    this.initialSpecs,
  });

  final Future<void> Function(
    List<HeroSpecId> specs,
    String partyName,
    List<HeroRace> races, {
    List<HeroSex>? sexes,
  })
  onConfirm;
  final VoidCallback onBack;
  final List<HeroSpecId>? initialSpecs;

  @override
  State<NewGamePartyPicker> createState() => _NewGamePartyPickerState();
}

enum _PartyEditTab { classTab, raceTab }

class _NewGamePartyPickerState extends State<NewGamePartyPicker> {
  late final List<HeroSpecId?> _slots;
  late final TextEditingController _nameCtrl;
  late HeroClassId _filter;
  int _activeSlot = 0;
  _PartyEditTab _tab = _PartyEditTab.classTab;
  bool _nameError = false;
  bool _starting = false;
  String? _pickHint;
  late final List<HeroRace> _looks;
  late final List<HeroSex> _sexes;

  @override
  void initState() {
    super.initState();
    final seed = widget.initialSpecs ?? HeroSpecs.starterUnlocked;
    _slots = List<HeroSpecId?>.filled(GameLogic.starterPartySize, null);
    _looks = List<HeroRace>.filled(GameLogic.starterPartySize, HeroRace.human);
    _sexes = List<HeroSex>.filled(GameLogic.starterPartySize, HeroSex.male);
    for (var i = 0; i < _slots.length && i < seed.length; i++) {
      _slots[i] = seed[i];
      _sexes[i] = HeroSex.defaultFor(HeroSpecs.def(seed[i]).gearAffinity);
    }
    _filter = _classForSlot(0);
    _nameCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  static const List<PartyRoleBucket> _slotRoles = [
    PartyRoleBucket.tank,
    PartyRoleBucket.healer,
    PartyRoleBucket.dps,
  ];

  PartyRoleBucket _roleForSlot(int index) =>
      _slotRoles[index.clamp(0, _slotRoles.length - 1)];

  HeroClassId _classForSlot(int index) {
    final spec = _slots[index];
    if (spec != null) return HeroSpecs.def(spec).classId;
    final role = _roleForSlot(index);
    for (final id in HeroSpecs.starterUnlocked) {
      if (HeroSpecs.partyRole(id) == role) return HeroSpecs.def(id).classId;
    }
    return HeroSpecs.def(HeroSpecs.starterUnlocked.first).classId;
  }

  void _selectSlot(int index) {
    setState(() {
      _activeSlot = index;
      _filter = _classForSlot(index);
      _pickHint = null;
    });
  }

  Future<void> _tryStart({bool skipRaceDialog = false}) async {
    if (!_ready || _starting) return;
    final name = PartyNameFilter.sanitize(_nameCtrl.text);
    if (name == null) {
      setState(() => _nameError = true);
      return;
    }
    final hasNonHuman = _looks.any((r) => r != HeroRace.human);
    if (hasNonHuman && !skipRaceDialog) {
      final ok = await showDialog<bool>(
        context: context,
        barrierColor: MenuChrome.scrim,
        builder: (ctx) => MenuChrome.dialog(
          title: 'Lock race?',
          content: Text(
            '${HeroRace.pickerSummary} '
            'You can still change specialization later.',
            style: GameTheme.readable(color: GameTheme.parchmentDim),
          ),
          actions: [
            MenuChrome.dialogCancel(
              label: 'BACK',
              onPressed: () => Navigator.pop(ctx, false),
            ),
            GameButton(
              label: 'START',
              style: GameButtonStyle.go,
              expanded: false,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _starting = true);
    try {
      await widget.onConfirm(
        [for (final s in _slots) s!],
        name,
        List.of(_looks),
        sexes: List.of(_sexes),
      );
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  bool get _ready =>
      _slots.every((s) => s != null) &&
      _slots.map((s) => s!).toSet().length == _slots.length;

  String? get _startBlockReason {
    final empty = _slots.where((s) => s == null).length;
    if (empty > 0) {
      return empty == 1
          ? 'Pick a specialization for the last slot — each hero needs a different one'
          : 'Pick a specialization for $empty slots — each hero needs a different one';
    }
    return null;
  }

  int? _nextEmptySlot({int? after}) {
    if (_slots.every((s) => s != null)) return null;
    final start = after == null ? 0 : (after + 1) % _slots.length;
    for (var i = 0; i < _slots.length; i++) {
      final idx = (start + i) % _slots.length;
      if (_slots[idx] == null) return idx;
    }
    return null;
  }

  String? get _softWarn {
    final chosen = [
      for (final s in _slots)
        if (s != null) HeroSpecs.def(s),
    ];
    if (chosen.length < GameLogic.starterPartySize) return null;
    final hasTank = chosen.any((d) => d.isTank);
    final hasHeal = chosen.any((d) => d.isHealer);
    if (!hasTank && !hasHeal) {
      return 'No Tank or Healer — the cave will hit much harder';
    }
    if (!hasTank) return 'No Tank — enemies hit the whole party more';
    if (!hasHeal) return 'No Healer — buy flasks when someone is low';
    return null;
  }

  String get _activeKitLabel {
    final spec = _slots[_activeSlot];
    if (spec == null) return 'Slot ${_activeSlot + 1}';
    return HeroSpecs.def(spec).shortLabel;
  }

  void _pick(HeroSpecId id) {
    if (!HeroSpecs.starterUnlocked.contains(id)) return;
    if (HeroSpecs.partyRole(id) != _roleForSlot(_activeSlot)) {
      setState(() {
        _pickHint =
            'That hero is ${_roleForSlot(_activeSlot).name.toUpperCase()} — pick another role in its slot';
      });
      return;
    }
    setState(() {
      _pickHint = null;
      _slots[_activeSlot] = id;
      _sexes[_activeSlot] = HeroSex.defaultFor(HeroSpecs.def(id).gearAffinity);
      final next = _nextEmptySlot(after: _activeSlot);
      if (next != null) {
        _activeSlot = next;
        _filter = _classForSlot(next);
      } else {
        _filter = HeroSpecs.def(id).classId;
      }
    });
  }

  PartyHero _previewHero(HeroSpecId specId, HeroRace race, {int? slot}) {
    final def = HeroSpecs.def(specId);
    final index = slot ?? _activeSlot;
    return PartyHero.starting(
      name: def.defaultName,
      specId: specId,
      race: race,
      sex: _sexes[index],
      id: 'new_party_${index}_${specId.name}_${_sexes[index].name}',
      // Same stack as after START — bare undertunic alone looks like a stick.
      equipped: StarterGear.forSpec(specId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final starterSpecs = [
      for (final id in HeroSpecs.forClass(_filter))
        if (HeroSpecs.starterUnlocked.contains(id) &&
            HeroSpecs.partyRole(id) == _roleForSlot(_activeSlot))
          id,
    ];
    final warn = _softWarn;
    final blockReason = _startBlockReason;
    final starterClasses = <HeroClassId>[
      for (final id in HeroSpecs.starterUnlocked) HeroSpecs.def(id).classId,
    ];
    final seenClass = <HeroClassId>{};
    final classTabs = <HeroClassId>[
      for (final c in starterClasses)
        if (seenClass.add(c)) c,
    ];
    final statusLine = _pickHint ?? warn;

    return Scaffold(
      backgroundColor: GameTheme.ink,
      body: MenuChrome.playSafeArea(
        top: true,
        bottom: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'NEW PARTY',
                textAlign: TextAlign.center,
                style: GameTheme.title(),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _nameCtrl,
                maxLength: PartyNameFilter.maxLen,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                autocorrect: false,
                enableSuggestions: false,
                style: GameTheme.readable(color: GameTheme.parchment),
                cursorColor: GameTheme.torchHot,
                onChanged: (_) {
                  if (_nameError) setState(() => _nameError = false);
                },
                decoration: InputDecoration(
                  counterText: '',
                  labelText: 'Party name',
                  hintText: 'The Ember Guard',
                  helperText: '',
                  helperStyle: GameTheme.hint(color: GameTheme.parchmentDim),
                  labelStyle: GameTheme.section(color: GameTheme.parchmentDim),
                  hintStyle: GameTheme.readable(color: GameTheme.parchmentDim),
                  filled: true,
                  fillColor: GameTheme.panelInset,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(GameTheme.radiusSm),
                    borderSide: BorderSide(color: GameTheme.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(GameTheme.radiusSm),
                    borderSide: BorderSide(color: GameTheme.torchHot),
                  ),
                ),
              ),
              if (_nameError) ...[
                const SizedBox(height: 4),
                Text(
                  'Choose another party name',
                  textAlign: TextAlign.center,
                  style: GameTheme.hint(color: GameTheme.bloodLit),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < _slots.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _SlotCard(
                        index: i,
                        specId: _slots[i],
                        look: _looks[i],
                        selected: _activeSlot == i,
                        hero: _previewHero(
                          _slots[i] ?? HeroSpecId.protection,
                          _looks[i],
                          slot: i,
                        ),
                        dimmed: _slots[i] == null,
                        onTap: () => _selectSlot(i),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              MenuChrome.segmented(
                dense: true,
                labels: const ['CLASS', 'RACE'],
                selectedIndex: _tab == _PartyEditTab.classTab ? 0 : 1,
                onSelect: (i) => setState(() {
                  _tab = i == 0
                      ? _PartyEditTab.classTab
                      : _PartyEditTab.raceTab;
                  _pickHint = null;
                }),
              ),
              const SizedBox(height: 6),
              Text(
                _tab == _PartyEditTab.classTab
                    ? switch (_roleForSlot(_activeSlot)) {
                        PartyRoleBucket.tank => 'Pick your tank',
                        PartyRoleBucket.healer => 'Pick your healer',
                        PartyRoleBucket.dps => 'Pick your damage dealer',
                      }
                    : 'Race for $_activeKitLabel · ${_looks[_activeSlot].label}',
                textAlign: TextAlign.center,
                style: GameTheme.hint(color: GameTheme.parchmentDim),
              ),
              if (statusLine != null) ...[
                const SizedBox(height: 4),
                Text(
                  statusLine,
                  textAlign: TextAlign.center,
                  style: GameTheme.hint(color: GameTheme.torchHot),
                ),
              ],
              const SizedBox(height: 8),
              Expanded(
                child: DecoratedBox(
                  decoration: MenuChrome.panel(opaque: true),
                  child: _tab == _PartyEditTab.raceTab
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                          child: RepaintBoundary(
                            key: const Key('party-picker-race-panel'),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    for (final sex in HeroSex.values)
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                          ),
                                          child: GameButton(
                                            label: sex.name.toUpperCase(),
                                            dense: true,
                                            style: _sexes[_activeSlot] == sex
                                                ? GameButtonStyle.brown
                                                : GameButtonStyle.grey,
                                            onPressed: () => setState(
                                              () => _sexes[_activeSlot] = sex,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Expanded(
                                  child: HeroLookRow(
                                    value: _looks[_activeSlot],
                                    compact: true,
                                    title: 'RACE',
                                    columns: 4,
                                    hint: HeroRace.pickerSummary,
                                    dollFor: (race) => _previewHero(
                                      _slots[_activeSlot] ??
                                          HeroSpecs.starterUnlocked.first,
                                      race,
                                    ),
                                    onChanged: (race) => setState(
                                      () => _looks[_activeSlot] = race,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      // Class chips scroll with the spec list, so a short
                      // phone at 1.45 cannot overflow the panel (1.16 O4).
                      : ListView(
                          padding: const EdgeInsets.all(8),
                          children: [
                            Wrap(
                              key: NewGamePartyPicker.classTabsKey,
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final classId in classTabs)
                                  Padding(
                                    padding: EdgeInsets.zero,
                                    child: GameButton(
                                      label: HeroSpecs.classLabel(
                                        classId,
                                      ).toUpperCase(),
                                      expanded: false,
                                      dense: true,
                                      style: _filter == classId
                                          ? GameButtonStyle.brown
                                          : GameButtonStyle.grey,
                                      onPressed: () =>
                                          setState(() => _filter = classId),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            for (final specId in starterSpecs)
                              _SpecPickRow(
                                def: HeroSpecs.def(specId),
                                versus: HeroSpecs.def(
                                  _slots[_activeSlot] ?? HeroSpecId.protection,
                                ),
                                taken: _slots.contains(specId),
                                preview: _previewHero(
                                  specId,
                                  _looks[_activeSlot],
                                ),
                                onTap: () => _pick(specId),
                              ),
                            const SizedBox(height: 6),
                            Text(
                              'More specializations unlock as you grow.',
                              textAlign: TextAlign.center,
                              style: GameTheme.hint(
                                color: GameTheme.parchmentDim,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 8),
              if (!_ready && blockReason != null) ...[
                Text(
                  blockReason,
                  textAlign: TextAlign.center,
                  style: GameTheme.hint(color: GameTheme.parchmentDim),
                ),
                const SizedBox(height: 6),
              ],
              Row(
                children: [
                  Expanded(
                    child: GameButton(
                      label: 'BACK',
                      style: GameButtonStyle.grey,
                      onPressed: widget.onBack,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GameButton(
                      label: 'START',
                      style: GameButtonStyle.go,
                      onPressed: (_ready && !_starting)
                          ? () {
                              unawaited(_tryStart());
                            }
                          : null,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlotCard extends StatelessWidget {
  const _SlotCard({
    required this.index,
    required this.specId,
    required this.look,
    required this.selected,
    required this.onTap,
    required this.hero,
    this.dimmed = false,
  });

  final int index;
  final HeroSpecId? specId;
  final HeroRace look;
  final bool selected;
  final VoidCallback onTap;
  final PartyHero? hero;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final def = specId == null ? null : HeroSpecs.def(specId!);
    final role = switch (index) {
      0 => 'TANK',
      1 => 'HEALER',
      _ => 'DPS',
    };
    final slotLabel = def == null
        ? '$role slot ${index + 1}, empty'
        : '${PartyHero.shownNameFor(hero?.name ?? def.defaultName)}, '
              '${def.displaySpecName}, ${look.shortLabel}';
    final semantics = selected ? '$slotLabel, selected' : slotLabel;
    return WebClickScope(
      label: semantics,
      onPressed: onTap,
      child: Semantics(
        button: true,
        selected: selected,
        label: semantics,
        onTap: onTap,
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(GameTheme.radiusSm),
            child: DecoratedBox(
              decoration: MenuChrome.cardBox(selected: selected),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                child: Column(
                  children: [
                    Opacity(
                      opacity: dimmed ? 0.38 : 1,
                      child: HeroDollSprite(
                        hero:
                            hero ??
                            PartyHero.starting(
                              name: 'Open',
                              specId: HeroSpecId.protection,
                              race: HeroRace.human,
                            ),
                        partyIndex: index,
                        size: 48,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      def?.displayClassName ?? role,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GameTheme.readable(color: GameTheme.parchment),
                    ),
                    Text(
                      def?.displaySpecName ?? 'Pick spec',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GameTheme.hint(color: GameTheme.parchmentDim),
                    ),
                    Text(
                      def == null
                          ? 'Open'
                          : PartyHero.shownNameFor(
                              hero?.name ?? def.defaultName,
                            ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GameTheme.hint(color: GameTheme.parchmentDim),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      look.shortLabel,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GameTheme.hint(
                        color: look == HeroRace.human
                            ? GameTheme.parchmentDim
                            : GameTheme.mossLit,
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
}

class _SpecPickRow extends StatelessWidget {
  const _SpecPickRow({
    required this.def,
    required this.versus,
    required this.taken,
    required this.onTap,
    required this.preview,
  });

  final HeroSpecDef def;
  final HeroSpecDef versus;
  final bool taken;
  final VoidCallback onTap;
  final PartyHero preview;

  @override
  Widget build(BuildContext context) {
    final semantics = taken
        ? '${def.displaySpecName}, already picked'
        : 'Pick ${def.displaySpecName}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: WebClickScope(
        label: semantics,
        onPressed: onTap,
        child: Semantics(
          button: true,
          enabled: !taken,
          label: semantics,
          onTap: taken ? null : onTap,
          excludeSemantics: true,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: taken ? null : onTap,
              borderRadius: BorderRadius.circular(GameTheme.radiusSm),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: GameTheme.minTouch,
                ),
                child: DecoratedBox(
                  decoration: MenuChrome.listCard(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        HeroDollSprite(hero: preview, partyIndex: 0, size: 40),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                def.displayClassName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GameTheme.readable(
                                  color: GameTheme.parchment,
                                ),
                              ),
                              Text(
                                def.displaySpecName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GameTheme.hint(
                                  color: GameTheme.parchmentDim,
                                ),
                              ),
                              // D2: what it brings, before the armor jargon.
                              Text(
                                PartyFit.bringsLine(def.id),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GameTheme.hint(
                                  color: GameTheme.parchment,
                                ),
                              ),
                              Text(
                                def.kitDetailLine,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GameTheme.hint(
                                  color: GameTheme.parchmentDim,
                                ),
                              ),
                              Text(
                                def.versusLine(versus),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GameTheme.hint(
                                  color: GameTheme.torchHot,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          taken ? 'SET' : 'PICK',
                          style: GameTheme.section(
                            color: taken
                                ? GameTheme.mossLit
                                : GameTheme.torchHot,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
