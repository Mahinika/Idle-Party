import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/film_capture_delegate.dart';
import '../../core/ad_rewarded.dart';
import '../../core/build_stamp.dart';
import '../../core/community_links.dart';
import '../../core/meta_systems.dart';
import '../../core/game_audio.dart';
import '../../core/game_director.dart';
import '../../visual/lpc/lpc_warrior_flags.dart';
import '../../core/game_logic.dart';
import '../../core/remote_tune.dart';
import '../../core/tutorial_progress.dart';
import '../../core/local_reminders.dart';
import '../../core/game_state.dart';
import '../../core/season_pass_premium.dart';
import '../../core/nav_copy.dart';
import '../../models/dungeon_zoom.dart';
import '../game_icon.dart';
import '../game_theme.dart';
import 'tutorial_overlay.dart';
import '../kenney_button.dart';
import '../menu_chrome.dart';
import '../meta/play_games_section.dart';
import '../meta/save_transfer.dart';
import '../shell/shell_layout.dart';
import '../redeem_coupon_dialog.dart';
import 'bag_cleanup_filters.dart';
import 'dev_gear_dual_pipeline.dart';
import 'dev_gear_lookbook.dart';
import 'lpc_credits_screen.dart';
import 'whats_new_overlay.dart';

class SettingsOverlay extends StatefulWidget {
  const SettingsOverlay({
    super.key,
    required this.director,
    required this.onClose,
  });
  final GameDirector director;
  final VoidCallback onClose;

  /// S / M / L / XL. The ends are the slider's min and max.
  static const List<(String, double)> textPresets = <(String, double)>[
    ('S', kUiTextScaleMin),
    ('M', 1.0),
    ('L', 1.20),
    ('XL', kUiTextScaleMax),
  ];

  /// ACCOUNT session-log hint. God Hand waits until first-hour chrome lifts.
  static String sessionLogHint({required bool plain}) => plain
      ? 'Optional session log on this device only — chase and wipes. '
            'Never uploaded. Copy to clipboard for your own notes.'
      : 'Optional session log on this device only — chase, wipes, God Hand. '
            'Never uploaded. Copy to clipboard for your own notes.';

  @override
  State<SettingsOverlay> createState() => _SettingsOverlayState();
}

enum _SettingsPage { sound, display, bag, account }

class _SettingsOverlayState extends State<SettingsOverlay>
    with SingleTickerProviderStateMixin {
  GameDirector get director => widget.director;
  GameState get state => director.state;
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: _SettingsPage.values.length, vsync: this)
      ..addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (!_tabs.indexIsChanging && mounted) setState(() {});
  }

  @override
  void dispose() {
    _tabs
      ..removeListener(_onTabChanged)
      ..dispose();
    super.dispose();
  }

  bool _showSkipTutorial(GameState state) {
    if (!RemoteTune.tutorialEnabled) return false;
    return state.tutorialProgress.status == TutorialStatus.active;
  }

  bool _showGuideSettings(GameState state) {
    return _showSkipTutorial(state) || state.tutorialProgress.started;
  }

  Future<void> _confirmSkipTutorial() async {
    final progress = director.state.tutorialProgress;
    if (progress.status == TutorialStatus.skipped ||
        progress.status == TutorialStatus.completed) {
      director.showToast('Tutorial already finished', life: 2);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => MenuChrome.dialog(
        title: 'Skip tutorial?',
        content: Text(
          'Cards and rings stop. SETTINGS can restart the guide later.',
          style: GameTheme.readable(color: GameTheme.parchmentDim),
        ),
        actions: [
          MenuChrome.dialogCancel(
            label: 'CANCEL',
            onPressed: () => Navigator.pop(ctx, false),
          ),
          GameButton(
            label: 'SKIP',
            style: GameButtonStyle.red,
            expanded: false,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      director.skipTutorialFromSettings();
      widget.onClose();
    }
  }

  Future<void> _confirmRestartTutorial() async {
    final ok = await showDialog<bool>(
      context: context,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => MenuChrome.dialog(
        title: 'Restart tutorial?',
        content: Text(
          'The guide picks up at the next undone step. Tutorial gold does not pay again.',
          style: GameTheme.readable(color: GameTheme.parchmentDim),
        ),
        actions: [
          MenuChrome.dialogCancel(
            label: 'CANCEL',
            onPressed: () => Navigator.pop(ctx, false),
          ),
          GameButton(
            label: 'RESTART',
            expanded: false,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      director.restartTutorialFromSettings();
      widget.onClose();
    }
  }

  Future<void> _confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => MenuChrome.dialog(
        title: 'RESET SAVE?',
        content: Text(
          'Export this save first (ACCOUNT below) if you want a backup. '
          'This save slot will be wiped. Your other saves stay.',
          style: GameTheme.readable(color: GameTheme.parchmentDim),
        ),
        actions: [
          MenuChrome.dialogCancel(
            label: 'CANCEL',
            onPressed: () => Navigator.pop(ctx, false),
          ),
          GameButton(
            label: 'RESET',
            style: GameButtonStyle.red,
            expanded: false,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await director.reset();
    }
  }

  Future<void> _confirmRestorePrevious() async {
    final ok = await showDialog<bool>(
      context: context,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => MenuChrome.dialog(
        title: 'Restore previous?',
        content: Text(
          'This save goes back to its last backup. Progress since then is '
          'kept as the backup, so RESTORE PREVIOUS again undoes this. '
          'Paid unlocks stay.',
          style: GameTheme.readable(color: GameTheme.parchmentDim),
        ),
        actions: [
          MenuChrome.dialogCancel(
            label: 'CANCEL',
            onPressed: () => Navigator.pop(ctx, false),
          ),
          GameButton(
            label: 'RESTORE',
            style: GameButtonStyle.red,
            expanded: false,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final restored = await director.restorePreviousSave();
    if (restored || !mounted) return;
    director.showToast(
      director.saveRecoveryBlocked
          ? 'Saving is paused. Retry recovery before restoring.'
          : 'No previous save',
      life: 2.2,
    );
  }

  void _resetDisplayDefaults() {
    director.resetDisplayDefaults();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MenuChrome.tabRail(
          controller: _tabs,
          scrollable: false,
          onTap: (_) => setState(() {}),
          tabs: const [
            Tab(text: 'SOUND'),
            Tab(text: 'DISPLAY'),
            Tab(text: 'BAG'),
            Tab(text: 'ACCOUNT'),
          ],
        ),
        if (BuildStamp.shortSha.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 4),
            child: Text(
              BuildStamp.versionLabel(MetaSystems.currentVersion),
              textAlign: TextAlign.center,
              style: GameTheme.readable(color: GameTheme.parchmentDim),
            ),
          ),
        ],
        Expanded(
          child: TabBarView(
            controller: _tabs,
            physics: const ClampingScrollPhysics(),
            children: [
              _scrollPage(_SettingsPage.sound, _soundPage()),
              _scrollPage(_SettingsPage.display, _displayPage()),
              _scrollPage(_SettingsPage.bag, _bagPage()),
              _scrollPage(_SettingsPage.account, _accountPage(context)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _scrollPage(_SettingsPage page, Widget child) {
    return SingleChildScrollView(
      key: PageStorageKey<String>('settings-${page.name}'),
      padding: ShellLayout.listPadding.copyWith(
        bottom: ShellLayout.listPadding.bottom + GameTheme.primaryTouch,
      ),
      child: child,
    );
  }

  Widget _soundPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Tab + one line; the long rules fold (audit F084).
        Text(
          'Music, ambience, combat sound, and vibration.',
          style: GameTheme.readable(color: GameTheme.parchmentDim),
        ),
        MenuChrome.fold(
          title: 'How sound works',
          children: [
            Text(
              NavCopy.playerText(
                'Mute turns everything off. Music stays on in the hub and in a cave. '
                'It rises for a boss and marks a cleared floor. '
                'Ambience is the soft bed underneath. SFX is combat and UI.',
                state.homeLayout,
              ),
              style: GameTheme.hint(color: GameTheme.parchmentDim),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _SettingsToggle(
          label: 'Mute all sound',
          value: state.soundMuted,
          onChanged: director.setSoundMuted,
        ),
        const SizedBox(height: 10),
        Opacity(
          opacity: state.soundMuted ? 0.45 : 1,
          child: IgnorePointer(
            ignoring: state.soundMuted,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _VolumeSlider(
                  label: 'Music',
                  value: state.musicVolume,
                  onChanged: director.setMusicVolume,
                ),
                const SizedBox(height: 8),
                _VolumeSlider(
                  label: 'Ambience',
                  value: state.ambienceVolume,
                  onChanged: director.setAmbienceVolume,
                ),
                const SizedBox(height: 8),
                _VolumeSlider(
                  label: 'SFX',
                  value: state.sfxVolume,
                  onChanged: director.setSfxVolume,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        _SettingsToggle(
          label: 'Haptics (vibration)',
          value: state.hapticsEnabled,
          onChanged: director.setHapticsEnabled,
        ),
        const SizedBox(height: 8),
        GameButton(
          label: 'TEST SOUND',
          tip: 'Sample sound at the current SFX level.',
          style: GameButtonStyle.grey,
          dense: true,
          onPressed: GameAudio.hit,
        ),
        const SizedBox(height: 8),
        _SettingsToggle(
          label: 'Screen shake',
          value: state.screenShake,
          onChanged: director.setScreenShake,
        ),
      ],
    );
  }

  Widget _displayPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // One short line; the rule folds (polish7 P038).
        Text(
          'Text size and the cave view.',
          style: GameTheme.hint(color: GameTheme.parchmentDim),
        ),
        MenuChrome.fold(
          title: 'How text size works',
          children: [
            Text(
              'Text size is this slider times the phone’s own text size, '
              'then capped at the slider’s maximum. Dungeon view is the cave '
              'camera, not this text size.',
              style: GameTheme.hint(color: GameTheme.parchmentDim),
            ),
          ],
        ),
        const SizedBox(height: 8),
        MenuChrome.sectionLabel('DISPLAY'),
        const SizedBox(height: 6),
        Text(
          'UI text scale',
          style: GameTheme.section(color: GameTheme.parchmentDim),
        ),
        // One control for one setting: the slider (polish7 P039).
        const SizedBox(height: 6),
        Builder(
          builder: (context) {
            final wide = MediaQuery.sizeOf(context).width >= 400;
            final osScale = MediaQuery.textScalerOf(context).scale(1);
            final largeType = osScale > 1.2;
            final shown = state.uiTextScale.clamp(
              kUiTextScaleMin,
              kUiTextScaleMax,
            );
            final percent = '${(shown * 100).round()}%';
            final slider = MenuChrome.slider(
              label: 'UI text scale',
              value: shown,
              min: kUiTextScaleMin,
              max: kUiTextScaleMax,
              divisions: 13,
              onChanged: director.previewUiTextScale,
              onChangeEnd: director.setUiTextScale,
              semanticsValue: '${(shown * 100).round()} percent',
            );
            if (wide || !largeType) {
              return Row(
                children: [
                  Expanded(child: slider),
                  SizedBox(
                    width:
                        40 *
                            MediaQuery.textScalerOf(
                              context,
                            ).scale(1).clamp(1.0, 2.0) +
                        12,
                    child: Text(
                      percent,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      softWrap: false,
                      style: GameTheme.readable(color: GameTheme.parchmentDim),
                    ),
                  ),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                slider,
                const SizedBox(height: 4),
                Text(
                  percent,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  softWrap: false,
                  style: GameTheme.hint(color: GameTheme.parchmentDim),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        _SettingsToggle(
          label: 'Readable text',
          value: state.metaDepth.roi2.readableType,
          onChanged: director.setReadableType,
        ),
        Text(
          'Menu body and hint text one step larger. Titles, buttons and '
          'combat numbers keep their size.',
          style: GameTheme.hint(color: GameTheme.parchmentDim),
        ),
        const SizedBox(height: 10),
        _SettingsCycle(
          label: DungeonZoom.labelForCols(state.viewCols),
          hint: DungeonZoom.pinchHint,
          onCycle: director.cycleDungeonZoom,
        ),
        const SizedBox(height: 8),
        _SettingsToggle(
          label: 'Keep screen on in dungeon',
          value: state.keepScreenAwake,
          onChanged: director.setKeepScreenAwake,
        ),
        const SizedBox(height: 12),
        MenuChrome.sectionLabel('COMBAT LOOK'),
        const SizedBox(height: 6),
        _SettingsCycle(
          label: state.vfxQuality.settingsLabel,
          hint: state.vfxQuality.settingsHint,
          onCycle: director.cycleVfxQuality,
        ),
        const SizedBox(height: 8),
        _SettingsToggle(
          label: 'Battery saver',
          value: state.metaDepth.roi2.batterySaver,
          onChanged: director.setBatterySaver,
        ),
        Text(
          'No drifting snow, embers or dust over the cave. Fights play the same.',
          style: GameTheme.hint(color: GameTheme.parchmentDim),
        ),
        const SizedBox(height: 8),
        _SettingsCycle(
          label: state.combatNumbersDensity.settingsLabel,
          hint: state.combatNumbersDensity.settingsHint,
          onCycle: director.cycleCombatNumbersDensity,
        ),
        const SizedBox(height: 8),
        _SettingsCycle(
          label: SeasonPassPremium.combatPaceLabel(
            SeasonPassPremium.clampCombatPace(state.metaDepth, state.combatPace),
          ),
          hint:
              'How fast the cave plays. Gold while you are away does not change.',
          onCycle: director.cycleCombatPace,
        ),
        const SizedBox(height: 8),
        _SettingsToggle(
          label: 'Fight the last cave while away',
          value: state.autoCaveOnLeave,
          onChanged: director.setAutoCaveOnLeave,
        ),
        Text(
          NavCopy.playerText(
            'On: closing the app at the hub sends the party into the last cave. '
            'Off: the hub pays gold only.',
            state.homeLayout,
          ),
          style: GameTheme.hint(color: GameTheme.parchmentDim),
        ),
        const SizedBox(height: 8),
        _SettingsToggle(
          label: 'Colorblind-friendly combat numbers',
          value: state.colorblindMode,
          onChanged: director.setColorblindMode,
        ),
        Text(
          'Combat floaters and bark colors shift. Map wash may also shift '
          'slightly so green caves stay apart from red. Chamber dots already '
          'use shape (square / diamond / circle).',
          style: GameTheme.hint(color: GameTheme.parchmentDim),
        ),
        const SizedBox(height: 8),
        _SettingsToggle(
          label: 'Hide heal numbers',
          value: state.hideHealFloaters,
          onChanged: director.setHideHealFloaters,
        ),
        const SizedBox(height: 8),
        _SettingsToggle(
          label: 'Compact combat numbers (K/M)',
          value: state.compactCombatNumbers,
          onChanged: director.setCompactCombatNumbers,
        ),
        const SizedBox(height: 8),
        _SettingsToggle(
          label: 'Always show enemy HP bars',
          value: state.alwaysShowEnemyHp,
          onChanged: director.setAlwaysShowEnemyHp,
        ),
        const SizedBox(height: 8),
        GameButton(
          label: 'RESET DISPLAY DEFAULTS',
          tip:
              'Text 100% · Zoom Normal · Full VFX · combat numbers Fewer · '
              'colorblind off · heal numbers on · battery saver off · '
              'readable text off. '
              'Also resets SOUND: Music Low · sound on · haptics on',
          style: GameButtonStyle.grey,
          onPressed: _resetDisplayDefaults,
        ),
      ],
    );
  }

  Widget _bagPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The filters carry their own one-line intro (polish7 P038).
        BagCleanupFilters(director: director),
      ],
    );
  }

  Widget _accountPage(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Save, Play Games, privacy, community, updates, and device data.',
          style: GameTheme.hint(color: GameTheme.parchmentDim),
        ),
        if (LocalReminders.showSettingsToggle(state)) ...[
          const SizedBox(height: 16),
          MenuChrome.sectionLabelScoped('REMINDERS', scope: MenuScope.account),
          const SizedBox(height: 4),
          Text(
            'A quiet chest line while hub gold fills, plus at most a couple of pings a day. '
            'Never during a fight.',
            style: GameTheme.hint(color: GameTheme.parchmentDim),
          ),
          const SizedBox(height: 8),
          _SettingsToggle(
            label: 'Away reminders',
            value: state.metaDepth.notifyOptIn,
            onChanged: (v) => director.setNotifyOptIn(v),
          ),
        ],
        const SizedBox(height: 16),
        PlayGamesSection(director: director),
        if (AdRewarded.realAdsAvailable) ...[
          const SizedBox(height: 16),
          MenuChrome.sectionLabelScoped('ADS', scope: MenuScope.account),
          const SizedBox(height: 6),
          GameButton(
            label: 'AD PRIVACY',
            tip: 'Change or withdraw ad consent (EU / EEA)',
            style: GameButtonStyle.grey,
            onPressed: () => AdRewarded.showPrivacyOptions(),
          ),
        ],
        SaveTransferSection(director: director),
        const SizedBox(height: 12),
        GameButton(
          label: 'RESTORE PREVIOUS',
          tip: 'Put back the last backup of this save',
          style: GameButtonStyle.grey,
          onPressed: _confirmRestorePrevious,
        ),
        const SizedBox(height: 8),
        GameButton(
          label: 'SAVES',
          tip: 'Open the title screen to continue, start, or switch saves',
          style: GameButtonStyle.grey,
          onPressed: () {
            widget.onClose();
            director.requestStartMenu();
          },
        ),
        const SizedBox(height: 12),
        GameButton(
          label: 'REDEEM CODE',
          tip: 'Also in SHOP → EXTRA',
          style: GameButtonStyle.grey,
          onPressed: () => showRedeemCouponDialog(context, director),
        ),
        const SizedBox(height: 16),
        MenuChrome.sectionLabelScoped('COMMUNITY', scope: MenuScope.account),
        const SizedBox(height: 6),
        GameButton(
          label: 'JOIN DISCORD',
          tip: 'Opens Discord so you can join the Idle Party server',
          style: GameButtonStyle.grey,
          onPressed: () async {
            final ok = await CommunityLinks.openDiscord();
            if (!ok && mounted) {
              director.showToast('Could not open Discord link', life: 2.2);
            }
          },
        ),
        const SizedBox(height: 8),
        GameButton(
          label: 'RATE ON PLAY',
          tip: 'Opens Google Play — no reward for rating',
          style: GameButtonStyle.grey,
          onPressed: () => director.requestPlayReview(source: 'settings'),
        ),
        if (director.showPlayUpdateNotice) ...[
          const SizedBox(height: 8),
          GameButton(
            label: 'GET UPDATE',
            tip: 'A newer Idle Party is ready on Google Play',
            style: GameButtonStyle.grey,
            onPressed: director.openPlayUpdate,
          ),
        ],
        const SizedBox(height: 8),
        GameButton(
          label: 'PATCH NOTES',
          style: GameButtonStyle.grey,
          onPressed: () => WhatsNewOverlay.show(context, director),
        ),
        if (_showGuideSettings(state)) ...[
          const SizedBox(height: 16),
          MenuChrome.sectionLabelScoped('GUIDE', scope: MenuScope.account),
          const SizedBox(height: 6),
          if (_showSkipTutorial(state))
            GameButton(
              label: 'SKIP TUTORIAL',
              tip: 'Hide cards and rings. You can restart later.',
              style: GameButtonStyle.grey,
              onPressed: _confirmSkipTutorial,
            ),
          if (_showSkipTutorial(state)) const SizedBox(height: 8),
          GameButton(
            label: 'RESTART TUTORIAL',
            tip: 'Show the guide again from the next undone step. No repeat gold.',
            style: GameButtonStyle.grey,
            onPressed: _confirmRestartTutorial,
          ),
        ],
        const SizedBox(height: 8),
        GameButton(
          label: 'CREDITS',
          tip: 'Authors and licences for shipped warrior LPC art',
          primary: true,
          style: GameButtonStyle.grey,
          onPressed: () => LpcCreditsScreen.open(context),
        ),
        // Opt-in local log: kept, but last on ACCOUNT so the page leads
        // with save, Play Games and community (polish7 P042).
        const SizedBox(height: 16),
        MenuChrome.sectionLabelScoped(
          'PLAY NOTES (local)',
          scope: MenuScope.account,
        ),
        const SizedBox(height: 4),
        Text(
          SettingsOverlay.sessionLogHint(
            plain: GameLogic.plainPlayerChrome(state),
          ),
          style: GameTheme.hint(color: GameTheme.parchmentDim),
        ),
        const SizedBox(height: 8),
        _SettingsToggle(
          label: 'Session log',
          value: state.sessionTelemetryOptIn,
          onChanged: director.setSessionTelemetryOptIn,
        ),
        if (state.sessionTelemetryOptIn) ...[
          const SizedBox(height: 8),
          GameButton(
            label: 'COPY LOG',
            style: GameButtonStyle.grey,
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: director.sessionTelemetryExport()),
              );
              director.showToast('Session log copied', life: 1.8);
            },
          ),
          const SizedBox(height: 6),
          GameButton(
            label: 'CLEAR LOG',
            style: GameButtonStyle.grey,
            onPressed: director.clearSessionTelemetry,
          ),
        ],
        if (BuildStamp.shortSha.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            BuildStamp.versionLabel(MetaSystems.currentVersion),
            textAlign: TextAlign.center,
            style: GameTheme.hint(color: GameTheme.parchmentDim),
          ),
        ],
        if (kDebugMode || BuildStamp.gitSha.isNotEmpty) ...[
          const SizedBox(height: 8),
          _SettingsToggle(
            label: 'FULL FIGHT PANEL',
            value: state.homePanelFull,
            onChanged: director.setHomePanelFull,
          ),
        ],
        if (FilmCaptureDelegate.settingsSection(director)
            case final capture?) ...[
          const SizedBox(height: 8),
          capture,
        ],
        if (kDebugMode) ...[
          const SizedBox(height: 8),
          _SettingsToggle(
            label: 'DEV: LPC WARRIOR PAPERDOLL',
            value: LpcWarriorPaperdollFlags.enabled,
            onChanged: director.debugSetLpcWarriorPaperdoll,
          ),
          const SizedBox(height: 8),
          ListenableBuilder(
            listenable: TutorialGate.forceOff,
            builder: (context, _) => GameButton(
              label: TutorialGate.forceOff.value
                  ? 'DEV: TUTORIAL OFF'
                  : 'DEV: TUTORIAL ON',
              style: GameButtonStyle.grey,
              onPressed: () {
                TutorialGate.forceOff.value = !TutorialGate.forceOff.value;
              },
            ),
          ),
          const SizedBox(height: 8),
          GameButton(
            label: 'DEV: FAKE PLAY UPDATE',
            style: GameButtonStyle.grey,
            onPressed: director.debugForcePlayUpdateNotice,
          ),
          const SizedBox(height: 8),
          GameButton(
            label: 'DEV: RETURN PING 12s',
            style: GameButtonStyle.grey,
            onPressed: () => director.debugScheduleReturnPing(),
          ),
          const SizedBox(height: 8),
          GameButton(
            label: 'DEV: GEAR LOOKBOOK',
            style: GameButtonStyle.grey,
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const DevGearLookbook(),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          GameButton(
            label: 'DEV: GEAR PIPELINE COMPARE',
            style: GameButtonStyle.grey,
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DevGearDualPipelineScreen(director: director),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          GameButton(
            label: director.debugTimeScale >= 9.5
                ? 'DEV: SPEED 10x (tap → 1x)'
                : 'DEV: SPEED 1x (tap → 10x)',
            style: GameButtonStyle.grey,
            onPressed: director.cycleDebugTimeScale,
          ),
          const SizedBox(height: 8),
          GameButton(
            label: director.debugHoldCombat ? 'DEV: RESUME' : 'DEV: HOLD',
            style: GameButtonStyle.grey,
            onPressed: state.inDungeon
                ? () {
                    director.toggleDebugHoldCombat();
                    widget.onClose();
                  }
                : null,
          ),
          const SizedBox(height: 8),
          GameButton(
            label: 'DEV: HOLD NEXT',
            style: GameButtonStyle.grey,
            onPressed: state.inDungeon
                ? () {
                    director.debugHoldNextFloor();
                    widget.onClose();
                  }
                : null,
          ),
          const SizedBox(height: 8),
          GameButton(
            label: 'DEV: DOWN PARTY',
            style: GameButtonStyle.grey,
            onPressed: state.inDungeon
                ? () {
                    widget.onClose();
                    director.debugDownParty();
                  }
                : null,
          ),
          const SizedBox(height: 8),
          GameButton(
            label: 'DEV: ENTER GAUNTLET (Lv${GameLogic.maxHeroLevel})',
            style: GameButtonStyle.grey,
            onPressed: state.inDungeon
                ? null
                : () {
                    widget.onClose();
                    director.devEnterGauntlet();
                  },
          ),
        ],
        const SizedBox(height: 24),
        MenuChrome.sectionLabelScoped('DANGER', scope: MenuScope.account),
        const SizedBox(height: 6),
        Text(
          'Deletes this save on device — separate from Play Games cloud.',
          style: GameTheme.hint(color: GameTheme.parchmentDim),
        ),
        const SizedBox(height: 8),
        GameButton(
          label: 'RESET GAME',
          style: GameButtonStyle.red,
          onPressed: _confirmReset,
        ),
      ],
    );
  }
}

class _VolumeSlider extends StatelessWidget {
  const _VolumeSlider({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final pct = (value.clamp(0.0, 1.0) * 100).round();
    final valueLabel = pct <= 0 ? 'Off' : '$pct%';
    return Semantics(
      slider: true,
      label: '$label volume',
      value: valueLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: GameTheme.readable())),
              Text(
                valueLabel,
                style: GameTheme.section(color: GameTheme.parchmentDim),
              ),
            ],
          ),
          const SizedBox(height: 4),
          MenuChrome.slider(
            label: '$label volume',
            value: value.clamp(0.0, 1.0),
            min: 0,
            max: 1,
            divisions: 20,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _SettingsToggle extends StatelessWidget {
  const _SettingsToggle({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      button: true,
      label: label,
      onTap: () => onChanged(!value),
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(GameTheme.radiusSm),
        child: Container(
          constraints: const BoxConstraints(minHeight: GameTheme.minTouch),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: MenuChrome.cardBox(),
          child: Row(
            children: [
              Expanded(child: Text(label, style: GameTheme.readable())),
              ExcludeSemantics(child: MenuChrome.toggleMark(value: value)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsCycle extends StatelessWidget {
  const _SettingsCycle({
    required this.label,
    required this.hint,
    required this.onCycle,
  });

  final String label;
  final String hint;
  final VoidCallback onCycle;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$label. $hint. Tap to cycle',
      onTap: onCycle,
      child: InkWell(
        onTap: onCycle,
        borderRadius: BorderRadius.circular(GameTheme.radiusSm),
        child: Container(
          constraints: const BoxConstraints(minHeight: GameTheme.primaryTouch),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: MenuChrome.cardBox(),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: GameTheme.readable()),
                    const SizedBox(height: 2),
                    Text(
                      hint,
                      style: GameTheme.hint(color: GameTheme.parchmentDim),
                    ),
                  ],
                ),
              ),
              // A chevron, not the word "TAP" (polish7 P039).
              const GameIcon.glyph(
                UiGlyph.next,
                size: 14,
                color: GameTheme.parchmentDim,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
