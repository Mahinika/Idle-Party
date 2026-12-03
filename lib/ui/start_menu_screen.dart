import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/ad_rewarded.dart';
import '../core/build_stamp.dart';
import '../core/community_links.dart';
import '../core/game_storage.dart';
import '../core/meta_systems.dart';
import '../core/story_lore.dart';
import 'cave_atmosphere.dart';
import '../assets/custom_assets.dart';
import 'game_icon.dart';
import 'game_theme.dart';
import 'kenney_button.dart';
import 'menu_chrome.dart';
import 'web_click_bridge.dart';

/// Cold-start menu: brand scene + Continue / New Game.
class StartMenuScreen extends StatefulWidget {
  static const wordmarkKey = ValueKey('start-wordmark');
  static const saveSummaryKey = ValueKey('start-save-summary');

  const StartMenuScreen({
    super.key,
    required this.canContinue,
    required this.onContinue,
    required this.onNewGame,
    required this.onRestore,
    this.onRestoreCloud,
    this.onPlay,
    this.saveSummary,
    this.onSettings,
    this.canStartNewGame = true,
    this.onSavesFull,
    this.playGamesCloudFound,
  });

  final bool canContinue;
  final VoidCallback onContinue;
  final VoidCallback onNewGame;
  final VoidCallback onRestore;

  /// No local file yet. Pulls the Play Games snapshot and does not upload.
  final VoidCallback? onRestoreCloud;

  /// First launch, no save: one tap starts the default party in the cave.
  /// The future finishes after the initial save. [onNewGame] stays as CUSTOMIZE.
  final Future<void> Function()? onPlay;
  final VoidCallback? onSettings;

  /// Party name + zone when a save exists, e.g. "The Ember Guard · Sandy Caverns".
  final String? saveSummary;

  /// False when all five files are in use.
  final bool canStartNewGame;
  final VoidCallback? onSavesFull;

  /// Signed-in Play Games profile has a progress snapshot.
  final bool? playGamesCloudFound;

  @override
  State<StartMenuScreen> createState() => _StartMenuScreenState();
}

class _StartMenuScreenState extends State<StartMenuScreen>
    with TickerProviderStateMixin {
  late final AnimationController _enter;
  late final AnimationController _glow;
  late final AnimationController _exit;
  bool _finishing = false;
  bool _inputUnlocked = false;
  bool _showRestore = false;

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..forward();
    _glow = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _exit = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _inputUnlocked = true;
  }

  @override
  void dispose() {
    _enter.dispose();
    _glow.dispose();
    _exit.dispose();
    super.dispose();
  }

  Future<void> _pressPlay() async {
    if (!_inputUnlocked || _finishing || !mounted) return;
    setState(() => _finishing = true);
    try {
      await widget.onPlay?.call();
    } finally {
      if (mounted) setState(() => _finishing = false);
    }
  }

  Future<void> _choose(VoidCallback action, {bool instant = false}) async {
    if (!_inputUnlocked || _finishing || !mounted) return;
    _finishing = true;
    if (!instant) await _exit.forward();
    if (mounted) action();
  }

  void _pressNewGame() {
    if (!_inputUnlocked || _finishing) return;
    if (!widget.canStartNewGame) {
      widget.onSavesFull?.call();
      return;
    }
    _choose(widget.onNewGame);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _exit,
      builder: (context, child) {
        final fadeOut = 1.0 - Curves.easeIn.transform(_exit.value);
        return Opacity(opacity: fadeOut, child: child);
      },
      child: AnimatedBuilder(
        animation: Listenable.merge([_enter, _glow]),
        builder: (context, _) {
          final enter = Curves.easeOutCubic.transform(_enter.value);
          final glow = 0.55 + _glow.value * 0.45;
          final titleOpacity = enter.clamp(0.0, 1.0);
          final copyOpacity = ((enter - 0.2) / 0.55).clamp(0.0, 1.0);
          final ctaOpacity = ((enter - 0.4) / 0.5).clamp(0.0, 1.0);

          return Stack(
            fit: StackFit.expand,
            children: [
              CaveAtmosphere.fullBleedScene(
                CustomAssets.introScene,
                alignment: const Alignment(0, -0.05),
              ),
              CaveAtmosphere.readabilityScrim(top: 0.7, bottom: 0.55),
              CaveAtmosphere.torchBloom(
                intensity: glow,
                alignment: const Alignment(0, 0.82),
                sizeFactor: 0.35,
              ),
              MenuChrome.playSafeArea(
                top: true,
                bottom: true,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final tight = constraints.maxHeight < 580;

                    return Padding(
                      padding: EdgeInsets.fromLTRB(
                        24,
                        tight ? 18 : 28,
                        24,
                        tight ? 18 : 28,
                      ),
                      child: Column(
                        children: [
                          const Spacer(flex: 1),
                          Opacity(
                            opacity: titleOpacity,
                            child: Semantics(
                              header: true,
                              label: 'Idle Party',
                              // A crest and a real wordmark, not a small
                              // label over body text (polish7 P006).
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const GameIcon.asset(
                                    UiIcon.shieldRound,
                                    size: GameTheme.iconShowcase + 8,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'IDLE PARTY',
                                    key: StartMenuScreen.wordmarkKey,
                                    textAlign: TextAlign.center,
                                    style:
                                        GameTheme.title(
                                          color: GameTheme.torchHot,
                                        ).copyWith(
                                          fontSize: GameTheme.typeTitle + 6,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(height: tight ? 6 : 8),
                          Opacity(
                            opacity: copyOpacity,
                            child: Text(
                              StoryLore.introTagline,
                              textAlign: TextAlign.center,
                              style: GameTheme.readable(
                                color: GameTheme.parchment,
                              ),
                            ),
                          ),
                          // One line of copy under the wordmark; the long
                          // AFK line waits for a returning-free first visit.
                          if (!tight && !widget.canContinue) ...[
                            const SizedBox(height: 6),
                            Opacity(
                              opacity: copyOpacity,
                              child: Text(
                                StoryLore.introSubline,
                                textAlign: TextAlign.center,
                                style: GameTheme.section(
                                  color: GameTheme.parchmentDim,
                                ),
                              ),
                            ),
                          ],
                          if (!widget.canContinue &&
                              widget.playGamesCloudFound == true) ...[
                            const SizedBox(height: 6),
                            Opacity(
                              opacity: copyOpacity,
                              child: Text(
                                'Play Games backup found on this account.',
                                textAlign: TextAlign.center,
                                style: GameTheme.section(
                                  color: GameTheme.mossLit,
                                ),
                              ),
                            ),
                          ],
                          const Spacer(flex: 1),
                          Opacity(
                            opacity: ctaOpacity,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (widget.canContinue) ...[
                                  GameButton(
                                    label: 'CONTINUE',
                                    style: GameButtonStyle.go,
                                    primary: true,
                                    onPressed: _inputUnlocked
                                        ? () => _choose(widget.onContinue)
                                        : null,
                                  ),
                                  if (widget.saveSummary != null &&
                                      widget.saveSummary!.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    // On a dark plate, not straight on the
                                    // art (polish7 P007).
                                    Container(
                                      key: StartMenuScreen.saveSummaryKey,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: GameTheme.ink.withValues(
                                          alpha: 0.78,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          GameTheme.radiusSm,
                                        ),
                                      ),
                                      child: Text(
                                        widget.saveSummary!,
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: GameTheme.section(
                                          color: GameTheme.torchHot,
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  GameButton(
                                    label: 'NEW GAME',
                                    style: GameButtonStyle.grey,
                                    onPressed: _inputUnlocked
                                        ? _pressNewGame
                                        : null,
                                  ),
                                ] else if (widget.onPlay != null) ...[
                                  GameButton(
                                    label: 'PLAY',
                                    style: GameButtonStyle.go,
                                    primary: true,
                                    onPressed: _inputUnlocked && !_finishing
                                        ? () {
                                            unawaited(_pressPlay());
                                          }
                                        : null,
                                  ),
                                  if (_showRestore) ...[
                                    const SizedBox(height: 8),
                                    GameButton(
                                      label: 'CHOOSE PARTY',
                                      style: GameButtonStyle.grey,
                                      tip: 'Pick class, race, and a party name',
                                      onPressed: _inputUnlocked
                                          ? _pressNewGame
                                          : null,
                                    ),
                                  ],
                                  const SizedBox(height: 6),
                                  // On a dark plate, not on the campfire
                                  // art (1.16 O2).
                                  Center(
                                    child: _ArtPlate(
                                      child: MenuChrome.textLink(
                                        label: _showRestore
                                            ? 'Hide save options'
                                            : 'Have a save?',
                                        onPressed: _inputUnlocked
                                            ? () => setState(
                                                () => _showRestore =
                                                    !_showRestore,
                                              )
                                            : null,
                                      ),
                                    ),
                                  ),
                                ] else
                                  GameButton(
                                    label: 'NEW GAME',
                                    style: GameButtonStyle.go,
                                    primary: true,
                                    onPressed: _inputUnlocked
                                        ? _pressNewGame
                                        : null,
                                  ),
                                if (widget.onPlay == null || _showRestore) ...[
                                  const SizedBox(height: 8),
                                  GameButton(
                                    label: 'RESTORE SAVE',
                                    style: GameButtonStyle.grey,
                                    tip: 'Paste a save from the clipboard',
                                    onPressed: _inputUnlocked
                                        ? widget.onRestore
                                        : null,
                                  ),
                                  if (widget.onRestoreCloud != null) ...[
                                    const SizedBox(height: 8),
                                    GameButton(
                                      label: 'RESTORE CLOUD',
                                      style: GameButtonStyle.grey,
                                      tip:
                                          'Play Games backup on this Google account',
                                      onPressed: _inputUnlocked
                                          ? widget.onRestoreCloud
                                          : null,
                                    ),
                                  ],
                                  const SizedBox(height: 4),
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 4,
                                    children: [
                                      if (widget.onSettings != null)
                                        MenuChrome.textLink(
                                          label: 'SETTINGS',
                                          onPressed: _inputUnlocked
                                              ? widget.onSettings
                                              : null,
                                        ),
                                      MenuChrome.textLink(
                                        label: 'PRIVACY',
                                        onPressed: _inputUnlocked
                                            ? AdRewarded.showPrivacyOptions
                                            : null,
                                      ),
                                      MenuChrome.textLink(
                                        label: 'DISCORD',
                                        onPressed: _inputUnlocked
                                            ? () => CommunityLinks.openDiscord()
                                            : null,
                                      ),
                                    ],
                                  ),
                                ],
                                const SizedBox(height: 6),
                                Center(
                                  child: _ArtPlate(
                                    child: Text(
                                      kReleaseMode
                                          ? MetaSystems.currentVersion
                                          : BuildStamp.versionLabel(
                                              MetaSystems.currentVersion,
                                            ),
                                      textAlign: TextAlign.center,
                                      style: GameTheme.hint(
                                        color: GameTheme.parchmentDim,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Shown after CONTINUE: pick one of the five save files.
class SaveSlotPicker extends StatelessWidget {
  const SaveSlotPicker({
    super.key,
    required this.slots,
    required this.activeSlot,
    required this.onOpenSlot,
    required this.onEraseSlot,
    required this.onBack,
    this.onRestorePrevious,
  });

  final List<SaveSlotSummary> slots;
  final int activeSlot;
  final ValueChanged<int> onOpenSlot;
  final ValueChanged<int> onEraseSlot;
  final VoidCallback onBack;
  final VoidCallback? onRestorePrevious;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: MenuChrome.panel(
        borderRadius: BorderRadius.zero,
        opaque: true,
      ),
      child: MenuChrome.playSafeArea(
        top: true,
        bottom: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('CHOOSE SAVE', style: GameTheme.title()),
              const SizedBox(height: 4),
              Text(
                'Five files on this phone. Tap one to play.',
                style: GameTheme.hint(color: GameTheme.parchmentDim),
              ),
              const SizedBox(height: 8),
              Container(
                height: 1,
                color: GameTheme.borderLit.withValues(alpha: 0.22),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (var i = 0; i < slots.length; i++) ...[
                        if (i > 0) const SizedBox(height: 6),
                        _SaveSlotRow(
                          slot: slots[i],
                          selected:
                              slots[i].index == activeSlot && slots[i].occupied,
                          enabled: true,
                          onOpen: () => onOpenSlot(slots[i].index),
                          onErase: slots[i].occupied
                              ? () => onEraseSlot(slots[i].index)
                              : null,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (onRestorePrevious != null) ...[
                GameButton(
                  label: 'RESTORE PREVIOUS',
                  style: GameButtonStyle.grey,
                  dense: true,
                  onPressed: onRestorePrevious,
                ),
                const SizedBox(height: 8),
              ],
              GameButton(
                label: 'BACK',
                style: GameButtonStyle.grey,
                dense: true,
                onPressed: onBack,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SaveSlotRow extends StatelessWidget {
  const _SaveSlotRow({
    required this.slot,
    required this.selected,
    required this.enabled,
    required this.onOpen,
    required this.onErase,
  });

  final SaveSlotSummary slot;
  final bool selected;
  final bool enabled;
  final VoidCallback onOpen;
  final VoidCallback? onErase;

  @override
  Widget build(BuildContext context) {
    final open = enabled && !slot.corrupt ? onOpen : null;
    final headline = slot.corrupt
        ? 'Could not read this save'
        : (slot.partyName ?? 'Empty');

    return DecoratedBox(
      decoration: MenuChrome.listCard(
        selected: selected,
        inset: !slot.occupied,
        borderColor: slot.corrupt ? GameTheme.buttonRedTop : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: WebClickScope(
              label: slot.label,
              onPressed: open,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: open,
                  borderRadius: BorderRadius.circular(GameTheme.radiusSm),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: GameTheme.minTouch,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  slot.label,
                                  style: GameTheme.hint(
                                    color: GameTheme.torchHot,
                                  ),
                                ),
                                Text(
                                  headline,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GameTheme.readable(
                                    color: slot.occupied
                                        ? GameTheme.parchment
                                        : GameTheme.parchmentDim,
                                  ),
                                ),
                                if (slot.detail != null)
                                  Text(
                                    slot.detail!,
                                    // Wraps at 1.45 beside PLAY (polish7 P009).
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: GameTheme.hint(
                                      color: GameTheme.parchmentDim,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          // The row is the button: say what a tap does
                          // (polish7 P009).
                          if (open != null) ...[
                            const SizedBox(width: 6),
                            Text(
                              slot.occupied ? 'PLAY' : 'NEW GAME',
                              key: ValueKey('save-slot-go-${slot.index}'),
                              style: GameTheme.hint(
                                color: slot.occupied
                                    ? GameTheme.torchHot
                                    : GameTheme.parchmentDim,
                              ),
                            ),
                            const SizedBox(width: 2),
                            GameIcon.glyph(UiGlyph.next, size: 12),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (onErase != null)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              // Erase is the rare, dangerous action: a quiet face, not a
              // red block as big as the save (polish7 P009). Still asks first.
              child: GameButton(
                label: 'ERASE',
                tip: 'Erase save ${slot.index + 1}',
                style: GameButtonStyle.ghost,
                dense: true,
                expanded: false,
                onPressed: enabled ? onErase : null,
              ),
            ),
        ],
      ),
    );
  }
}

/// Small dark plate so a link or label reads over the cave art.
class _ArtPlate extends StatelessWidget {
  const _ArtPlate({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: GameTheme.ink.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(GameTheme.radiusSm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: child,
      ),
    );
  }
}
