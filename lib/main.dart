import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'core/app_analytics.dart';
import 'core/app_memory.dart';
import 'core/boot_clock.dart';
import 'core/cold_start_phase.dart';
import 'core/remote_tune_boot.dart';
import 'core/boot_funnel.dart';
import 'core/funnel_analytics.dart';
import 'core/equipment_factory.dart';
import 'core/gear/drop_tables.dart';
import 'core/game_director.dart';
import 'core/immersive_ui.dart';
import 'core/menu_router.dart';
import 'models/hero.dart';
import 'models/hero_spec.dart';
import 'ui/boot_intro_screen.dart';
import 'assets/custom_assets.dart';
import 'ui/decoded_image_cache.dart';
import 'ui/game_audio.dart';
import 'ui/loading_splash.dart';
import 'ui/theme.dart';
import 'ui/new_game_party_picker.dart';
import 'ui/play_update_required_screen.dart';
import 'ui/save_import_flow.dart';
import 'ui/shell/play_shell.dart';
import 'ui/shell/save_recovery_gate.dart';
import 'ui/start_menu_screen.dart';
import 'ui/web_click_bridge.dart';

Future<void> _bootFirebase() async {
  await Future.wait<void>([
    AppAnalytics.init().then((_) => BootClock.mark('firebase')),
    RemoteTuneBoot.refresh().then((_) => BootClock.mark('remoteTune')),
  ]);
}

Future<void> main() async {
  BootClock.mark('main');
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
  ]);
  AppMemory.configureImageCache();
  // Press Start 2P, VT323, and Cinzel are in assets/fonts/. No runtime fetch.
  GoogleFonts.config.allowRuntimeFetching = false;
  LicenseRegistry.addLicense(() async* {
    const licenses = <String, List<String>>{
      'assets/fonts/OFL-PressStart2P.txt': ['Press Start 2P'],
      'assets/fonts/OFL-VT323.txt': ['VT323'],
      'assets/fonts/OFL-Cinzel.txt': ['Cinzel'],
    };
    for (final entry in licenses.entries) {
      final license = await rootBundle.loadString(entry.key);
      yield LicenseEntryWithLineBreaks(entry.value, license);
    }
  });
  // Buffer Dart errors with no platform call. Crashlytics attaches after
  // the first frame and drains this queue.
  AppAnalytics.armEarlyErrorBuffer();
  BootClock.mark('runApp');
  runApp(const MyApp());
  // Expose the semantics DOM overlay on web so browser automation / a11y
  // tools can click buttons (CanvasKit has no real DOM widgets otherwise).
  // Must run after runApp — see flutter.dev accessibility-on-the-web.
  if (kIsWeb) {
    SemanticsBinding.instance.ensureSemantics();
    WebClickBridge.install();
  }
  // The native Firebase provider is removed. Do not start Firebase, the
  // consent WebView, or Play services on this first frame: that work runs
  // on the Android main thread and was freezing the Loading spinner.
  // GameHomePage starts it after the splash has been replaced.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    BootClock.mark('firstFrame');
    unawaited(lockImmersiveUi());
  });
}

class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    this.director,
    this.autoStartLoop = true,
    this.showIntro = true,
  });

  final GameDirector? director;
  final bool autoStartLoop;

  /// Cold-start title card. Tests set this false to land on the hub immediately.
  final bool showIntro;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  late final GameDirector _director;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Stable for the app lifetime — never recreate on MaterialApp rebuilds.
    _director = widget.director ?? GameDirector.persistent();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(lockImmersiveUi());
    }
  }

  @override
  Widget build(BuildContext context) {
    final base = ThemeData.dark(useMaterial3: true);
    return MaterialApp(
      title: 'Idle Party',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        brightness: Brightness.dark,
        textTheme: GoogleFonts.vt323TextTheme(base.textTheme).apply(
          bodyColor: GameTheme.parchment,
          displayColor: GameTheme.torchHot,
          fontFamilyFallback: GameTheme.glyphFallback,
        ),
        colorScheme: const ColorScheme.dark(
          primary: GameTheme.torch,
          secondary: GameTheme.mossLit,
          surface: GameTheme.stone,
          onSurface: GameTheme.parchment,
          error: GameTheme.bloodLit,
        ),
        scaffoldBackgroundColor: GameTheme.ink,
      ),
      builder: (context, child) {
        final content = child ?? const SizedBox.shrink();
        return _LiveTextScale(
          director: _director,
          builder: (context, scaler) {
            final platform = MediaQuery.of(context);
            if (!kIsWeb) {
              return MediaQuery(
                data: platform.copyWith(textScaler: scaler),
                child: content,
              );
            }
            return LayoutBuilder(
              builder: (context, constraints) {
                // Samsung Galaxy A56: 1080×2340 @ DPR 3 → 360×780 CSS.
                // Always letterbox to that phone frame so web playtest matches the
                // APK — never stretch to a tall/wide Cursor browser panel.
                const phoneW = 360.0;
                const phoneH = 780.0;
                // Approx status bar + gesture home indicator (logical / CSS px).
                const padTop = 28.0;
                const padBottom = 20.0;
                final mq = platform.copyWith(textScaler: scaler);
                return ColoredBox(
                  color: const Color(0xFF05070A),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: SizedBox(
                        width: phoneW,
                        height: phoneH,
                        child: MediaQuery(
                          data: mq.copyWith(
                            size: const Size(phoneW, phoneH),
                            padding: const EdgeInsets.only(
                              top: padTop,
                              bottom: padBottom,
                            ),
                            viewPadding: const EdgeInsets.only(
                              top: padTop,
                              bottom: padBottom,
                            ),
                            viewInsets: EdgeInsets.zero,
                            devicePixelRatio: 3,
                          ),
                          child: content,
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
      home: GameHomePage(
        key: const ValueKey('game-home'),
        director: _director,
        autoStartLoop: widget.autoStartLoop,
        showIntro: widget.showIntro,
      ),
    );
  }
}

/// Rebuilds the app text scaler only when the saved slider changes.
///
/// [MaterialApp.builder] does not listen to [GameDirector]. The play
/// [AnimatedBuilder] sits under this [MediaQuery], so a slider move has to
/// update the scaler here or the percent and the menus disagree.
class _LiveTextScale extends StatefulWidget {
  const _LiveTextScale({required this.director, required this.builder});

  final GameDirector director;
  final Widget Function(BuildContext context, TextScaler scaler) builder;

  @override
  State<_LiveTextScale> createState() => _LiveTextScaleState();
}

class _LiveTextScaleState extends State<_LiveTextScale> {
  late double _gameScale;

  @override
  void initState() {
    super.initState();
    _gameScale = widget.director.state.uiTextScale;
    GameTheme.readableType = widget.director.state.metaDepth.roi2.readableType;
    widget.director.addListener(_onDirector);
  }

  @override
  void didUpdateWidget(_LiveTextScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.director != widget.director) {
      oldWidget.director.removeListener(_onDirector);
      widget.director.addListener(_onDirector);
      _gameScale = widget.director.state.uiTextScale;
      GameTheme.readableType =
          widget.director.state.metaDepth.roi2.readableType;
    }
  }

  @override
  void dispose() {
    widget.director.removeListener(_onDirector);
    super.dispose();
  }

  void _onDirector() {
    if (!mounted) return;
    final readable = widget.director.state.metaDepth.roi2.readableType;
    if (readable != GameTheme.readableType) {
      GameTheme.readableType = readable;
      // GameTheme.readable() / hint() read a static, so const subtrees
      // would keep the old size. Mark every element dirty once.
      void dirty(Element e) {
        e.markNeedsBuild();
        e.visitChildren(dirty);
      }

      (context as Element).visitChildren(dirty);
    }
    final next = widget.director.state.uiTextScale;
    if (next == _gameScale) return;
    setState(() => _gameScale = next);
  }

  @override
  Widget build(BuildContext context) {
    final scaler = GameTheme.composeTextScaler(
      platform: MediaQuery.textScalerOf(context),
      gameScale: _gameScale,
    );
    return widget.builder(context, scaler);
  }
}

enum _AppPhase {
  loading,
  playUpdateRequired,
  bootIntro,
  startMenu,
  pickSave,
  newGamePicker,
  saveRecovery,
  play,
}

class GameHomePage extends StatefulWidget {
  const GameHomePage({
    super.key,
    required this.director,
    required this.autoStartLoop,
    this.showIntro = true,
  });

  final GameDirector director;
  final bool autoStartLoop;
  final bool showIntro;

  @override
  State<GameHomePage> createState() => _GameHomePageState();
}

class _GameHomePageState extends State<GameHomePage>
    with WidgetsBindingObserver {
  GameDirector get _director => widget.director;

  /// One owner of "which menu is open", shared by hub and dungeon.
  final MenuRouter _router = MenuRouter();
  _AppPhase _phase = _AppPhase.loading;
  bool _playUpdateTapBusy = false;
  bool? _playGamesCloudFound;
  _AppPhase _menuBeforeNewGame = _AppPhase.startMenu;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router.dispose();
    _director.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        GameAudio.onAppPaused(release: true);
        unawaited(_director.setAppPaused(true));
        AppMemory.trimForBackground();
      case AppLifecycleState.inactive:
        // Shade swipe. Keep the sim so a brief pull does not stutter combat,
        // and still commit the wallet before a force-stop can land.
        GameAudio.onAppPaused();
        unawaited(_director.flushLifecycleWallet());
      case AppLifecycleState.resumed:
        GameAudio.onAppResumed();
        _director.setAppPaused(false);
        unawaited(_director.syncFriendReferral());
        if (_phase != _AppPhase.playUpdateRequired) return;
        unawaited(_recheckMandatoryPlayUpdate());
    }
  }

  Future<void> _bootstrap() async {
    unawaited(EquipmentFactory.loadAffixes());
    unawaited(DropTables.load());
    // Defer combat loop until after start menu so dungeon ticks cannot steal focus.
    // Save catch-up and the mandatory Play probe run together so cold start waits
    // for max(boot, probe), not the sum. The gate still blocks when probe says so.
    BootClock.mark('saveBootStart');
    BootClock.mark('playUpdateProbeStart');
    late bool blocked;
    await Future.wait<void>([
      _director.boot(deferCombatLoop: widget.showIntro).whenComplete(() {
        BootClock.mark('saveBootEnd');
      }),
      _director.checkMandatoryPlayUpdate().then((gate) {
        BootClock.mark('playUpdateProbeEnd');
        blocked = gate;
      }),
    ]);
    if (!mounted) return;
    if (blocked) {
      setState(() => _phase = _AppPhase.playUpdateRequired);
      // Still warm audio in the background behind the update gate.
      unawaited(_initAudioAfterFirstPaint());
      unawaited(_startPlatformAfterPaint());
      return;
    }

    // Paint hub/dungeon before SoLoud — AAudio open was ~250+ skipped frames.
    _enterAfterBootChecks();
    unawaited(_precacheScenes());
    unawaited(_initAudioAfterFirstPaint());
    unawaited(_startPlatformAfterPaint());
  }

  /// Firebase, the consent form, friend sync, and reminders.
  ///
  /// They bind Play services on the Android main thread. Starting them while
  /// the splash is still up hitches the spinner, then Android says the app
  /// is not responding.
  Future<void> _startPlatformAfterPaint() async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    unawaited(_precacheTownAssets());
    unawaited(_bootFirebase());
    _director.wakePlatformAfterSplash();
  }

  Future<void> _initAudioAfterFirstPaint() async {
    // Let the first Flutter frame complete before touching the audio engine.
    await Future<void>.delayed(Duration.zero);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await GameAudio.init();
    unawaited(GameAudio.warmRemainingAssets());
    GameAudio.hapticsEnabled = _director.state.hapticsEnabled;
    GameAudio.applyVolumes(
      sfx: _director.state.sfxVolume,
      ambience: _director.state.ambienceVolume,
      music: _director.state.musicVolume,
    );
    GameAudio.setMuted(_director.state.soundMuted);
    unawaited(
      GameAudio.setAmbience(
        _director.state.inDungeon ? AmbienceKind.dungeon : AmbienceKind.hub,
        bossFight: _director.bossEncounterNow,
        floor: _director.state.currentRoom.floorNumber,
        dungeonId: _director.state.dungeonId,
      ),
    );
    if (kIsWeb) {
      WebClickBridge.bindSpeedControls(
        getSpeed: () => _director.debugTimeScale,
        setSpeed: _director.setDebugTimeScale,
      );
    }
  }

  void _enterAfterBootChecks() {
    final decided = decideColdStartPhase(
      showIntro: widget.showIntro,
      saveRecoveryBlocked: _director.saveRecoveryBlocked,
      validSaveCount: _director.validSaveCount,
      hasExistingSave: _director.hasExistingSave,
    );
    setState(() {
      _phase = switch (decided) {
        ColdStartPhase.saveRecovery => _AppPhase.saveRecovery,
        ColdStartPhase.startMenu => _AppPhase.startMenu,
        ColdStartPhase.bootIntro => _AppPhase.bootIntro,
        ColdStartPhase.play => _AppPhase.play,
      };
    });
    if (_phase == _AppPhase.play) {
      _director.continueGame();
      _director.ensureCombatLoop();
    } else if (_phase == _AppPhase.bootIntro) {
      unawaited(BootFunnel.note(FunnelAnalytics.bootIntroShown));
    } else if (_phase == _AppPhase.startMenu) {
      unawaited(BootFunnel.note(FunnelAnalytics.startMenuShown));
      _refreshPlayGamesCloudPeek();
    }
  }

  void _refreshPlayGamesCloudPeek() {
    if (_director.hasAnySave) return;
    unawaited(
      _director.peekPlayGamesCloudBackup().then((found) {
        if (!mounted || _director.hasAnySave) return;
        setState(() => _playGamesCloudFound = found);
      }),
    );
  }

  Future<void> _recheckMandatoryPlayUpdate() async {
    final blocked = await _director.checkMandatoryPlayUpdate();
    if (!mounted) return;
    if (blocked) {
      setState(() {
        _phase = _AppPhase.playUpdateRequired;
        _playUpdateTapBusy = false;
      });
      return;
    }
    _enterAfterBootChecks();
  }

  Future<void> _startMandatoryPlayUpdate() async {
    if (_playUpdateTapBusy) return;
    setState(() => _playUpdateTapBusy = true);
    await _director.startMandatoryPlayUpdate();
    if (!mounted) return;
    setState(() => _playUpdateTapBusy = false);
    await _recheckMandatoryPlayUpdate();
  }

  /// Warms the two painted scenes the player hits first, while the intro or
  /// start menu is still on screen. Decode sizes must match
  /// [CaveAtmosphere.fullBleedScene] or the warm-up lands in a different
  /// cache entry and buys nothing.
  /// Warms owned town PNGs after the first paint so ENTER town does not decode
  /// the set on the critical path, including nameplates, pennants, and lanterns
  /// (see [CustomAssets.townAssetPaths]).
  Future<void> _precacheTownAssets() async {
    BootClock.mark('townArtWarmupStart');
    try {
      await Future.wait<void>([
        for (final path in CustomAssets.townAssetPaths)
          DecodedImageCache.load(path),
      ]);
    } finally {
      BootClock.mark('townArtWarmupEnd');
    }
  }

  Future<void> _precacheScenes() async {
    for (final asset in <String>[
      CustomAssets.hubScene,
      CustomAssets.dungeonBackdropFor(_director.state.dungeonId),
    ]) {
      if (!mounted) return;
      await precacheImage(
        ResizeImage(
          AssetImage(asset),
          width: 960,
          height: 960,
          allowUpscaling: false,
        ),
        context,
      );
    }
  }

  void _continueGame() {
    if (_phase != _AppPhase.startMenu && _phase != _AppPhase.pickSave) return;
    if (_director.saveRecoveryBlocked) {
      setState(() => _phase = _AppPhase.saveRecovery);
      return;
    }
    _director.continueGame();
    setState(() => _phase = _AppPhase.play);
    _director.ensureCombatLoop();
  }

  void _openSavePicker() {
    if (_phase != _AppPhase.startMenu) return;
    setState(() => _phase = _AppPhase.pickSave);
  }

  void _openNewGamePicker() {
    if (_phase != _AppPhase.startMenu && _phase != _AppPhase.pickSave) return;
    if (_deviceBackupPending) {
      unawaited(
        _offerDeviceBackup().then((startNew) {
          if (startNew && mounted) _openNewGamePicker();
        }),
      );
      return;
    }
    final empty = _director.saveSlots.indexWhere((slot) => !slot.occupied);
    if (empty < 0) return;
    _director.armNewGameSlot(empty);
    _menuBeforeNewGame = _phase;
    unawaited(BootFunnel.note(FunnelAnalytics.newGameShown));
    setState(() => _phase = _AppPhase.newGamePicker);
  }

  /// No save yet: default party, straight into Sandy. Class and race wait.
  Future<void> _playDefaultParty() async {
    if (_phase != _AppPhase.startMenu) return;
    if (_deviceBackupPending && !await _offerDeviceBackup()) return;
    if (!mounted || _phase != _AppPhase.startMenu) return;
    final empty = _director.saveSlots.indexWhere((slot) => !slot.occupied);
    if (empty < 0) {
      _savesFull();
      return;
    }
    _director.armNewGameSlot(empty);
    final saved = await _director.startNewGame(
      HeroSpecs.starterUnlocked,
      partyName: 'The Party',
    );
    if (!mounted || !saved || _phase != _AppPhase.startMenu) return;
    unawaited(BootFunnel.note(FunnelAnalytics.newGameConfirmed));
    _director.clearPendingStartMenu();
    _director.enterDungeon();
    setState(() => _phase = _AppPhase.play);
    _director.ensureCombatLoop();
  }

  bool get _deviceBackupPending =>
      !_director.hasAnySave && _director.deviceBackupSlots.isNotEmpty;

  /// Android restored the backup files on this phone, not the saves. Ask
  /// before a new game's first save replaces them. True means start new.
  Future<bool> _offerDeviceBackup() async {
    final found = _director.deviceBackupSlots;
    final lines = [
      for (final slot in found)
        [
          slot.label,
          slot.partyName ?? 'The Party',
          if (slot.detail != null) slot.detail!,
        ].join(' · '),
    ].join('\n');
    WebClickBridge.pushLayer();
    bool? restore;
    try {
      restore = await showDialog<bool>(
        context: context,
        barrierColor: MenuChrome.scrim,
        builder: (ctx) => MenuChrome.dialog(
          title: 'Restore device backup?',
          content: Text(
            'This phone has a backup of your saves:\n$lines',
            style: GameTheme.readable(color: GameTheme.parchment),
          ),
          actions: [
            MenuChrome.dialogCancel(
              label: 'START NEW',
              onPressed: () => Navigator.pop(ctx, false),
            ),
            GameButton(
              label: 'RESTORE',
              expanded: false,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      );
    } finally {
      WebClickBridge.popLayer();
    }
    if (!mounted || restore == null) return false;
    if (!restore) {
      _director.declineDeviceBackup();
      return true;
    }
    final ok = await _director.restoreDeviceBackup();
    if (!mounted) return false;
    if (!ok) {
      _director.showToast('Could not restore the device backup', life: 2.4);
      setState(() {});
      return false;
    }
    _continueGame();
    return false;
  }

  String? _continueSummary() {
    final slots = _director.saveSlots;
    SaveSlotSummary? slot;
    final active = _director.activeSaveSlot;
    if (active >= 0 && active < slots.length) {
      final current = slots[active];
      if (current.occupied && !current.corrupt) slot = current;
    }
    if (slot == null) {
      for (final candidate in slots) {
        if (candidate.occupied && !candidate.corrupt) {
          slot = candidate;
          break;
        }
      }
    }
    final name = slot?.partyName;
    if (name == null || name.isEmpty) return null;
    final zone = slot?.zoneName;
    if (zone == null || zone.isEmpty) return name;
    return '$name · $zone';
  }

  void _savesFull() {
    showDialog<void>(
      context: context,
      barrierColor: MenuChrome.scrim,
      builder: (ctx) => MenuChrome.dialog(
        title: 'Saves full',
        content: Text(
          'All five saves are in use. Continue, then erase one.',
          style: GameTheme.readable(color: GameTheme.parchment),
        ),
        actions: [
          GameButton(
            label: 'OK',
            expanded: false,
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
  }

  Future<void> _openSlot(int index) async {
    if (_phase != _AppPhase.pickSave) return;
    if (index < 0 || index >= _director.saveSlots.length) return;
    final slot = _director.saveSlots[index];
    if (!slot.occupied || slot.corrupt) {
      if (slot.corrupt) return;
      _director.armNewGameSlot(index);
      _openNewGamePicker();
      return;
    }
    final ok = await _director.openSaveSlot(index);
    if (!ok || !mounted) {
      if (mounted && _director.saveRecoveryBlocked) {
        setState(() => _phase = _AppPhase.saveRecovery);
      }
      return;
    }
    _continueGame();
  }

  Future<void> _restorePrevious() async {
    final ok = await _director.restorePreviousSave();
    if (!mounted) return;
    // A restore toasts on its own.
    if (!ok) _director.showToast('No previous save', life: 2.2);
    if (ok) setState(() {});
  }

  Future<void> _eraseSlot(int index) async {
    if (_phase != _AppPhase.pickSave) return;
    if (index < 0 || index >= _director.saveSlots.length) return;
    final slot = _director.saveSlots[index];
    if (!slot.occupied) return;
    WebClickBridge.pushLayer();
    bool? ok;
    try {
      final who = slot.partyName ?? slot.label;
      ok = await showDialog<bool>(
        context: context,
        barrierColor: MenuChrome.scrim,
        builder: (ctx) => MenuChrome.dialog(
          title: 'Erase ${slot.label}?',
          content: Text(
            '$who will be deleted. Your other saves stay.',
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
              label: 'ERASE',
              expanded: false,
              style: GameButtonStyle.red,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      );
    } finally {
      WebClickBridge.popLayer();
    }
    if (ok != true || !mounted) return;
    await _director.eraseSaveSlot(index);
    if (mounted) setState(() {});
  }

  Future<void> _restoreSave() async {
    if (_phase != _AppPhase.startMenu) return;
    final slot = _director.preferredImportSlot;
    final replaces = _director.saveSlots[slot].occupied;
    if (!mounted) return;
    final label = 'SAVE ${slot + 1}';
    final ok = await SaveImportFlow.fromClipboard(
      context: context,
      director: _director,
      message: replaces
          ? 'This replaces $label. This cannot be undone.'
          : 'This fills $label from the clipboard.',
      onConfirmed: () => _director.armImportSlot(slot),
    );
    if (!ok || !mounted) return;
    _continueGame();
  }

  Future<void> _restoreCloud() async {
    if (_phase != _AppPhase.startMenu || _director.hasAnySave) return;
    WebClickBridge.pushLayer();
    bool? ok;
    try {
      ok = await showDialog<bool>(
        context: context,
        barrierColor: MenuChrome.scrim,
        builder: (ctx) => MenuChrome.dialog(
          title: 'Restore cloud save?',
          content: Text(
            'This fills the empty phone with the Play Games backup on this Google account.',
            style: GameTheme.readable(color: GameTheme.parchment),
          ),
          actions: [
            MenuChrome.dialogCancel(
              label: 'CANCEL',
              onPressed: () => Navigator.pop(ctx, false),
            ),
            GameButton(
              label: 'RESTORE',
              expanded: false,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      );
    } finally {
      WebClickBridge.popLayer();
    }
    if (ok != true || !mounted) return;
    final restored = await _director.restoreCloudOnTitle();
    if (!restored || !mounted) return;
    _continueGame();
  }

  Future<void> _confirmNewGame(
    List<HeroSpecId> specs,
    String partyName,
    List<HeroRace> races, {
    List<HeroSex>? sexes,
  }) async {
    final epoch = _director.newGameEpoch;
    final saved = await _director.startNewGame(
      specs,
      partyName: partyName,
      partyRaces: races,
      partySexes: sexes,
    );
    if (!mounted || !saved || _phase != _AppPhase.newGamePicker) return;
    if (_director.newGameEpoch != epoch) return;
    unawaited(BootFunnel.note(FunnelAnalytics.newGameConfirmed));
    _director.clearPendingStartMenu();
    setState(() => _phase = _AppPhase.play);
    _director.ensureCombatLoop();
  }

  @override
  Widget build(BuildContext context) {
    // Intro is outside the director AnimatedBuilder so toast/combat notifies
    // cannot rebuild or accidentally dismiss the title card.
    if (_phase == _AppPhase.loading) {
      // System splash already showed the icon. Stay on the same ink so
      // Flutter does not add a second studio card or a dwell timer.
      return const LoadingSplash(branded: false);
    }

    if (_phase == _AppPhase.playUpdateRequired) {
      return PlayUpdateRequiredScreen(
        key: const ValueKey('play-update-required'),
        updating: _playUpdateTapBusy,
        onUpdate: () => unawaited(_startMandatoryPlayUpdate()),
      );
    }

    if (_phase == _AppPhase.bootIntro) {
      return Scaffold(
        body: BootIntroScreen(
          key: const ValueKey('boot-intro'),
          showStory:
              !_director.hasAnySave &&
              !_director.state.seenTips.contains(BootIntroScreen.storyTipId),
          playCinematic:
              CustomAssets.introVideoBundled &&
              !_director.state.seenTips.contains(
                BootIntroScreen.cinematicTipId,
              ),
          muted: GameAudio.muted,
          onCinematicConsumed: () =>
              _director.dismissTip(BootIntroScreen.cinematicTipId),
          onFinished: () {
            _director.dismissTip(BootIntroScreen.storyTipId);
            if (!mounted) return;
            unawaited(BootFunnel.note(FunnelAnalytics.startMenuShown));
            setState(() => _phase = _AppPhase.startMenu);
          },
        ),
      );
    }

    if (_phase == _AppPhase.startMenu) {
      return Scaffold(
        body: StartMenuScreen(
          key: const ValueKey('start-menu'),
          canContinue: _director.hasAnySave,
          saveSummary: _continueSummary(),
          canStartNewGame: _director.saveSlots.any((slot) => !slot.occupied),
          onContinue: _openSavePicker,
          onNewGame: _openNewGamePicker,
          onPlay: _director.hasAnySave ? null : _playDefaultParty,
          onSavesFull: _savesFull,
          onRestore: () => unawaited(_restoreSave()),
          onRestoreCloud: _director.hasAnySave
              ? null
              : () => unawaited(_restoreCloud()),
          playGamesCloudFound: _playGamesCloudFound,
          onSettings: () {
            if (_director.hasExistingSave) {
              _continueGame();
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                _router.open(MenuRoute.more, more: MoreSection.settings);
              });
              return;
            }
            showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                backgroundColor: GameTheme.ink,
                title: Text('Settings', style: GameTheme.title()),
                content: Text(
                  'Start or continue a save, then open MENU → SETTINGS for sound, zoom, and save tools.\n\n'
                  'Privacy options are on PRIVACY below.',
                  style: GameTheme.readable(color: GameTheme.parchment),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      'OK',
                      style: GameTheme.readable(color: GameTheme.torchHot),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    }

    if (_phase == _AppPhase.pickSave) {
      return Scaffold(
        body: SaveSlotPicker(
          key: const ValueKey('save-picker'),
          slots: _director.saveSlots,
          activeSlot: _director.activeSaveSlot,
          onOpenSlot: (index) => unawaited(_openSlot(index)),
          onEraseSlot: (index) => unawaited(_eraseSlot(index)),
          onRestorePrevious: () => unawaited(_restorePrevious()),
          onBack: () => setState(() => _phase = _AppPhase.startMenu),
        ),
      );
    }

    if (_phase == _AppPhase.newGamePicker) {
      return NewGamePartyPicker(
        key: const ValueKey('new-game-picker'),
        onBack: () {
          _director.cancelRecoveryNewGame();
          setState(() => _phase = _menuBeforeNewGame);
        },
        onConfirm: _confirmNewGame,
      );
    }

    if (_phase == _AppPhase.saveRecovery) {
      return AnimatedBuilder(
        animation: _director,
        builder: (context, _) => Scaffold(
          body: SaveRecoveryGate(
            message: _director.saveRecoveryMessage,
            onRetry: () async {
              final ok = await _director.retrySaveRecovery();
              if (!mounted) return ok;
              if (ok && _director.hasExistingSave) {
                setState(() => _phase = _AppPhase.play);
                _director.ensureCombatLoop();
              } else if (ok) {
                setState(() {
                  _phase = widget.showIntro
                      ? _AppPhase.startMenu
                      : _AppPhase.play;
                });
              }
              return ok;
            },
            onExport: _director.saveRecoveryAmbiguous
                ? () async {
                    final text = await _director.exportRecoveryRecords();
                    await Clipboard.setData(ClipboardData(text: text));
                    _director.showToast(
                      'Recovery records copied. Nothing was deleted.',
                      life: 2.8,
                    );
                  }
                : null,
            safeSlots: _director.safeRecoverySlots,
            onOpenSlot: (slot) async {
              final opened = await _director.openSafeRecoverySlot(slot);
              if (!mounted || opened == RecoverySlotOpen.refused) return;
              if (opened == RecoverySlotOpen.needsNewGame) {
                _director.takePendingRecoveryNewGame();
                _menuBeforeNewGame = _AppPhase.saveRecovery;
                setState(() => _phase = _AppPhase.newGamePicker);
                return;
              }
              setState(() => _phase = _AppPhase.play);
              _director.ensureCombatLoop();
            },
          ),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _director,
      builder: (context, _) {
        if (_director.pendingRecoveryNewGame && _phase == _AppPhase.play) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || !_director.takePendingRecoveryNewGame()) return;
            _menuBeforeNewGame = _AppPhase.play;
            setState(() => _phase = _AppPhase.newGamePicker);
          });
        } else if (_director.pendingStartMenu && _phase == _AppPhase.play) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            if (!_director.pendingStartMenu) return;
            _director.clearPendingStartMenu();
            setState(() => _phase = _AppPhase.startMenu);
          });
        }

        return Scaffold(
          // Shells apply SafeArea around chrome so dungeon art can full-bleed.
          body: PlayShell(director: _director, router: _router),
        );
      },
    );
  }
}
