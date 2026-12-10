import 'dart:async' show unawaited;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/ad_boost.dart';
import '../core/boss_preview.dart';
import '../core/debug_play_log.dart';
import '../core/game_director.dart';
import 'dungeon_bar_layout.dart';
import 'floater_banner_stack.dart';
import 'floater_paint.dart';
import 'shell/shell_common.dart';
import 'ability_vfx_paint.dart';
import 'spell_shape_paint.dart';
import '../core/film_capture_gate.dart';
import '../core/film_runtime.dart';
import 'dungeon_camera.dart';
import '../core/game_logic.dart';
import '../core/hero_identity.dart';
import '../core/meta_systems.dart';
import '../models/class_ability.dart';
import '../models/dungeon_mode.dart';
import '../models/dungeon_room.dart';
import '../models/dungeon_zoom.dart';
import '../models/enemy.dart';
import '../models/hero.dart';
import '../models/hero_spec.dart';
import '../models/loot.dart';
import '../models/vfx_quality.dart';
import '../spatial/floor_blueprint.dart';
import '../spatial/floor_theme.dart';
import '../spatial/loot_glow_hold.dart';
import '../spatial/spatial_combat.dart';
import '../spatial/tile_map.dart';
import '../visual/body_family.dart';
import '../visual/character_visual_painter.dart';
import '../visual/character_visual_pose.dart';
import '../visual/hero_anim_controller.dart';
import '../visual/owned_gear_assets.dart';
import '../visual/rig/hero_rig_library.dart';
import '../visual/rig/hero_rig_painter.dart';
import '../visual/hero_anim_state.dart';
import '../visual/lpc/lpc_fight_body_art.dart';
import '../visual/lpc/lpc_mage_cast_grip.dart';
import '../visual/lpc/lpc_fight_painter.dart';
import '../visual/lpc/lpc_frame_catalog.dart';
import '../visual/lpc/lpc_warrior_flags.dart';
import '../assets/custom_assets.dart';
import '../assets/kenney_assets.dart';
import 'decoded_image_cache.dart';
import 'dungeon_art_warmup.dart';
import 'dungeon_environment.dart';
import 'fight_presentation.dart';
import 'game_theme.dart';
import 'kenney_sprite.dart';
import 'shell/offline_banner.dart';
import 'shell/wipe_overlay.dart';
import 'web_click_bridge.dart';

part 'dungeon_tile_painter.dart';
part 'dungeon_paint_projectiles.dart';
part 'dungeon_paint_actors.dart';
part 'dungeon_paint_floaters.dart';
part 'dungeon_paint_spell_fx.dart';
part 'dungeon_paint_loot_linger.dart';
part 'dungeon_floor_layer.dart';
part 'dungeon_ambient_particles.dart';

/// Top-down tile dungeon — painted, not 100+ Image widgets.
class SpatialDungeonView extends StatefulWidget {
  const SpatialDungeonView({
    super.key,
    required this.director,
    this.cameraTopInset = 0,
    this.cameraBottomInset = 0,
  });

  final GameDirector director;

  /// Pixels of HUD covering the top and bottom of the full-bleed map.
  /// The camera keeps bodies in the clear band between them.
  final double cameraTopInset;
  final double cameraBottomInset;

  /// Map TalkBack. The first floor does not teach the fist.
  static String mapSemanticsLabel({required bool plain}) => plain
      ? 'Dungeon map — tap to pin a target while the party fights; '
            'pinch with two fingers to zoom'
      : 'Dungeon map — tap to pin target while fighting; '
            'long-press for God Hand; pinch with two fingers to zoom; '
            'fist button also works';

  @override
  State<SpatialDungeonView> createState() => _SpatialDungeonViewState();
}

class _SpatialDungeonViewState extends State<SpatialDungeonView>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final Map<int, Offset> _pinchPointers = {};
  double? _pinchBaseDist;
  double? _pinchBaseCols;
  final ValueNotifier<double?> _pinchCols = ValueNotifier<double?>(null);
  List<ui.Image> _floorReady = const [];
  List<ui.Image> _wallReady = const [];
  ui.Image? _stairs;
  ui.Image? _stairsBoss;
  ui.Image? _doorClosed;
  ui.Image? _doorOpen;
  ui.Image? _zoneStairs;
  ui.Image? _zoneStairsBoss;
  ui.Image? _zoneDoorClosed;
  ui.Image? _zoneDoorOpen;
  Map<MapPropKind, ui.Image?> _propImages = const {};
  ui.Image? _hero0;
  ui.Image? _hero1;
  ui.Image? _hero2;
  ui.Image? _hero3;
  final Map<HeroClassId, ui.Image?> _heroesByClass = {};
  final Map<HeroSpecId, ui.Image?> _heroesBySpec = {};
  final Map<String, ui.Image> _bodyByPath = <String, ui.Image>{};
  ui.Image? _chest;
  ui.Image? _coin;
  ui.Image? _sword;
  ui.Image? _vial;
  final Map<String, ui.Image> _lootByPath = <String, ui.Image>{};
  final Map<String, ui.Image> _petsByPath = <String, ui.Image>{};
  List<ui.Image?> _enemySprites = const [];
  String? _loadedDungeonId;
  bool _sharedLoaded = false;

  /// Last floor rebuild we painted. A new epoch snaps the camera and fades in.
  /// God Hand and flask heals replace the world object without a new epoch.
  int? _floorEpoch;
  double? _easeCamX;
  double? _easeCamY;

  /// Unsmoothed origin from the previous sample, so a walk is copied and a
  /// retarget still glides. Sim-step counter for the same sample.
  double? _aimCamX;
  double? _aimCamY;
  int? _easeVisualFrame;
  late final AnimationController _floorFade;

  /// 1 = the new floor is still dark. Read by the map overlay.
  double _floorCover = 0;

  /// Latest map camera. Taps read this so the gesture tree is not rebuilt
  /// on every fight frame.
  double _liveCamX = 0;
  double _liveCamY = 0;
  double _liveTile = 1;

  /// Held until the fade controller actually starts, so a tick cannot clear it.
  bool _armFade = false;

  /// Columns locked for the current fight so a death does not step the zoom.
  double? _fightCols;

  /// Last frame's in-card aim. One death just outside the card keeps it.
  bool _goalWasClear = false;

  bool _fightReadReset = false;

  /// Zone floor/enemy decode finished (partial OK — never block forever).
  bool _zoneArtReady = false;
  int _loadGen = 0;
  int _lpcArtGen = 0;
  int _artEpoch = 0;
  bool _artReloadQueued = false;

  bool get _tilesReady =>
      _floorReady.isNotEmpty &&
      _wallReady.isNotEmpty &&
      (_zoneStairs ?? _stairs) != null &&
      (_zoneStairsBoss ?? _stairsBoss) != null &&
      (_zoneDoorClosed ?? _doorClosed) != null &&
      (_zoneDoorOpen ?? _doorOpen) != null;

  bool get _canPaintFloor =>
      _zoneArtReady && _tilesReady && _sword != null && _vial != null;

  void _syncTilesReady() {
    if (_canPaintFloor) {
      _artEpoch = DecodedImageCache.epoch;
    }
    widget.director.setDungeonTilesReady(_canPaintFloor);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _artEpoch = DecodedImageCache.epoch;
    _floorFade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    )..value = 1;
    widget.director.setDungeonTilesReady(false);
    _loadImages(widget.director.state.dungeonId);
    LpcWarriorPaperdollFlags.listenable.addListener(_onLpcFlagChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && LpcWarriorPaperdollFlags.fightEnabled) {
        unawaited(_mergeLpcFramesIfNeeded());
      }
    });
  }

  void _onLpcFlagChanged() {
    if (!mounted) return;
    if (LpcWarriorPaperdollFlags.fightEnabled) {
      unawaited(_mergeLpcFramesIfNeeded());
    } else {
      setState(() {});
    }
  }

  /// Loads LPC composite PNGs into [_bodyByPath] when the flag turns on after
  /// the dungeon already cached rig-only paths.
  Future<void> _mergeLpcFramesIfNeeded() async {
    if (!LpcWarriorPaperdollFlags.fightEnabled) return;
    final heroes = widget.director.state.heroes;
    if (!LpcFightBodyArt.partyNeedsLpc(heroes)) return;

    final gen = ++_lpcArtGen;
    final missing = LpcFightBodyArt.pathsMissingFrom(
      _bodyByPath,
      heroes,
      idleOnly: true,
    );
    if (missing.isNotEmpty) {
      Future<ui.Image?> loadSoft(String path, {int targetWidth = 128}) async {
        try {
          return await DecodedImageCache.load(path, targetWidth: targetWidth);
        } catch (e, st) {
          if (kDebugMode) {
            debugPrint('LPC frame load failed ($path): $e\n$st');
          }
          return null;
        }
      }

      final merged = Map<String, ui.Image>.from(_bodyByPath);
      final added = await LpcFightBodyArt.loadMissingInto(
        merged,
        heroes,
        load: loadSoft,
        idleOnly: true,
      );
      if (!mounted || gen != _lpcArtGen) return;
      if (added > 0) {
        setState(() {
          _bodyByPath
            ..clear()
            ..addAll(merged);
        });
      }
    }
    await LpcFightBodyArt.warmLayerBakesForParty(heroes);
    if (mounted && gen == _lpcArtGen) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _reloadDisposedArt();
    }
  }

  @override
  void didUpdateWidget(covariant SpatialDungeonView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final id = widget.director.state.dungeonId;
    if (id != _loadedDungeonId) {
      widget.director.setDungeonTilesReady(false);
      _loadImages(id);
    }
  }

  @override
  void dispose() {
    LpcWarriorPaperdollFlags.listenable.removeListener(_onLpcFlagChanged);
    WidgetsBinding.instance.removeObserver(this);
    _floorFade.dispose();
    _pinchCols.dispose();
    // The tree is already locked while this view unmounts. A notify here
    // throws setState-during-build on every leave.
    widget.director.setDungeonTilesReady(false, notify: false);
    super.dispose();
  }

  Iterable<ui.Image?> get _heldArtImages sync* {
    yield* _floorReady;
    yield* _wallReady;
    yield _stairs;
    yield _stairsBoss;
    yield _doorClosed;
    yield _doorOpen;
    yield _zoneStairs;
    yield _zoneStairsBoss;
    yield _zoneDoorClosed;
    yield _zoneDoorOpen;
    yield _hero0;
    yield _hero1;
    yield _hero2;
    yield _hero3;
    yield* _heroesByClass.values;
    yield* _heroesBySpec.values;
    yield* _bodyByPath.values;
    yield _chest;
    yield _coin;
    yield _sword;
    yield _vial;
    yield* _lootByPath.values;
    yield* _petsByPath.values;
    yield* _propImages.values;
    yield* _enemySprites;
  }

  bool get _heldArtDisposed =>
      _artEpoch != DecodedImageCache.epoch ||
      DecodedImageCache.anyDisposed(_heldArtImages);

  void _dropHeldArt() {
    _floorReady = const [];
    _wallReady = const [];
    _stairs = null;
    _stairsBoss = null;
    _doorClosed = null;
    _doorOpen = null;
    _zoneStairs = null;
    _zoneStairsBoss = null;
    _zoneDoorClosed = null;
    _zoneDoorOpen = null;
    _hero0 = null;
    _hero1 = null;
    _hero2 = null;
    _hero3 = null;
    _heroesByClass.clear();
    _heroesBySpec.clear();
    _bodyByPath.clear();
    _chest = null;
    _coin = null;
    _sword = null;
    _vial = null;
    _lootByPath.clear();
    _petsByPath.clear();
    _propImages = const {};
    _enemySprites = const [];
    _sharedLoaded = false;
    _zoneArtReady = false;
    _loadedDungeonId = null;
  }

  void _reloadDisposedArt({bool fromBuild = false}) {
    if (!_heldArtDisposed || _artReloadQueued) return;
    _artReloadQueued = true;
    void go() {
      _artReloadQueued = false;
      if (!mounted || !_heldArtDisposed) return;
      setState(_dropHeldArt);
      widget.director.setDungeonTilesReady(false);
      HeroRigPainter.evictDisposedImages();
      unawaited(HeroRigPainter.warmParty(widget.director.state.heroes));
      _loadImages(widget.director.state.dungeonId);
    }

    if (fromBuild) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) go();
      });
    } else {
      go();
    }
  }

  bool get _pinching => _pinchPointers.length >= 2;

  double? _pinchSpan() {
    if (_pinchPointers.length < 2) return null;
    final pts = _pinchPointers.values.take(2).toList();
    return (pts[0] - pts[1]).distance;
  }

  void _pinchDown(PointerDownEvent event) {
    _pinchPointers[event.pointer] = event.localPosition;
    if (_pinchPointers.length == 2) {
      _pinchBaseDist = _pinchSpan();
      _pinchBaseCols = _pinchCols.value ?? widget.director.state.viewCols;
    }
  }

  void _pinchMove(PointerMoveEvent event) {
    if (!_pinchPointers.containsKey(event.pointer)) return;
    _pinchPointers[event.pointer] = event.localPosition;
    final dist = _pinchSpan();
    final baseDist = _pinchBaseDist;
    final baseCols = _pinchBaseCols;
    if (dist == null || baseDist == null || baseCols == null) return;
    if (baseDist < 24) {
      if (dist < 24) return;
      _pinchBaseDist = dist;
      _pinchBaseCols = _pinchCols.value ?? widget.director.state.viewCols;
      return;
    }
    // Fingers apart → bigger sprites → fewer tiles on screen.
    final next = DungeonZoom.clampCols(baseCols / (dist / baseDist));
    if (_pinchCols.value != null && (next - _pinchCols.value!).abs() < 0.04) {
      return;
    }
    _pinchCols.value = next;
  }

  void _pinchUp(PointerEvent event) {
    final wasPinch = _pinchPointers.length >= 2;
    _pinchPointers.remove(event.pointer);
    if (!wasPinch || _pinchPointers.length >= 2) return;
    final cols = _pinchCols.value;
    _pinchBaseDist = null;
    _pinchBaseCols = null;
    if (cols != null) widget.director.setDungeonViewCols(cols);
    _pinchCols.value = null;
  }

  Future<void> _applyHeroes(int gen, Future<List<ui.Image>> pending) async {
    final heroes = await pending;
    if (!mounted || gen != _loadGen || _sharedLoaded) return;
    _hero0 = heroes[0];
    _hero1 = heroes[1];
    _hero2 = heroes[2];
    _hero3 = heroes[3];
    _heroesByClass
      ..clear()
      ..[HeroClassId.warrior] = heroes[0]
      ..[HeroClassId.priest] = heroes[1]
      ..[HeroClassId.mage] = heroes[2]
      ..[HeroClassId.rogue] = heroes[3]
      ..[HeroClassId.paladin] = heroes[4]
      ..[HeroClassId.hunter] = heroes[5]
      ..[HeroClassId.deathKnight] = heroes[6]
      ..[HeroClassId.shaman] = heroes[7]
      ..[HeroClassId.warlock] = heroes[8]
      ..[HeroClassId.druid] = heroes[9];
    _sharedLoaded = true;
    setState(() {});
  }

  Future<void> _loadImages(String dungeonId) async {
    final gen = ++_loadGen;
    // Cut skeletons while floors decode. The fight paints the rig as soon as
    // the body atlas exists, so this does not hold the owned pictures back.
    unawaited(HeroRigPainter.warmParty(widget.director.state.heroes));
    // Keep painting prior tiles while a zone switch loads — never blank mid-fight.
    Future<ui.Image> load(
      String asset, {
      int? targetWidth,
      int? targetHeight,
    }) => DecodedImageCache.load(
      asset,
      targetWidth: targetWidth,
      targetHeight: targetHeight,
    );

    Future<ui.Image?> loadSoft(
      String asset, {
      int? targetWidth,
      int? targetHeight,
    }) async {
      try {
        return await load(
          asset,
          targetWidth: targetWidth,
          targetHeight: targetHeight,
        );
      } catch (e, st) {
        if (kDebugMode) {
          debugPrint('DecodedImageCache soft load failed ($asset): $e\n$st');
        }
        return null;
      }
    }

    final floorPaths = KenneyAssets.floorVariantsForDungeon(dungeonId);
    final wallPaths = KenneyAssets.wallVariantsForDungeon(dungeonId);
    // Heroes, vignettes and signature pieces can use any kind, not just clutter.
    final propKinds = MapPropKind.values.toSet();

    // Stairs, doors, and pickup icons first. Hero portraits decode beside
    // that, so the floor is not stuck on "Loading floor…" while they land.
    if (!_sharedLoaded) {
      final heroFuture = Future.wait([
        for (final asset in DungeonArtWarmup.heroes())
          load(asset.path, targetWidth: asset.width),
      ]);
      if (floorPaths.isNotEmpty) {
        unawaited(loadSoft(floorPaths.first, targetWidth: 64));
      }
      if (wallPaths.isNotEmpty) {
        unawaited(loadSoft(wallPaths.first, targetWidth: 64));
      }
      final gate = await Future.wait([
        for (final asset in DungeonArtWarmup.paintGate())
          load(asset.path, targetWidth: asset.width),
      ]);
      if (!mounted || gen != _loadGen) return;

      _stairs = gate[0];
      _stairsBoss = gate[1];
      _doorClosed = gate[2];
      _doorOpen = gate[3];
      _chest = gate[4];
      _coin = gate[5];
      _sword = gate[6];
      _vial = gate[7];
      unawaited(_applyHeroes(gen, heroFuture));
    }

    // Zone floors/walls ASAP — paint after the first pair so enter never sticks
    // on Loading floor… while the rest of the catalog decodes.
    final floorVariants = <ui.Image>[];
    final wallVariants = <ui.Image>[];
    var paintedEarly = false;
    for (var i = 0; i < floorPaths.length || i < wallPaths.length; i++) {
      if (i < floorPaths.length) {
        final img = await loadSoft(floorPaths[i], targetWidth: 64);
        if (img != null) floorVariants.add(img);
      }
      if (i < wallPaths.length) {
        final img = await loadSoft(wallPaths[i], targetWidth: 64);
        if (img != null) wallVariants.add(img);
      }
      if (!paintedEarly &&
          floorVariants.isNotEmpty &&
          wallVariants.isNotEmpty &&
          _stairs != null &&
          _sword != null) {
        if (!mounted || gen != _loadGen) return;
        paintedEarly = true;
        setState(() {
          _loadedDungeonId = dungeonId;
          _floorReady = List<ui.Image>.from(floorVariants);
          _wallReady = List<ui.Image>.from(wallVariants);
          _zoneArtReady = true;
        });
        _syncTilesReady();
      }
    }
    if (!mounted || gen != _loadGen) return;

    final canPaint =
        floorVariants.isNotEmpty &&
        wallVariants.isNotEmpty &&
        _stairs != null &&
        _stairsBoss != null &&
        _doorClosed != null &&
        _doorOpen != null &&
        _sword != null &&
        _vial != null;
    setState(() {
      _loadedDungeonId = dungeonId;
      _floorReady = floorVariants;
      _wallReady = wallVariants;
      _zoneArtReady = canPaint || paintedEarly;
    });
    _syncTilesReady();

    // Deferred shared catalog (loot icons, pets, paper-doll overlays).
    if (_lootByPath.isEmpty || _bodyByPath.isEmpty) {
      unawaited(_loadDeferredSharedArt(gen, load: load, loadSoft: loadSoft));
    }

    final catalog = KenneyAssets.enemySpriteCatalog;
    final zoneEnemyAssets = KenneyAssets.enemySpritesForDungeon(dungeonId);
    final customDungeon = CustomAssets.usesCustomDungeonArt(dungeonId);
    final structuralPaths = customDungeon
        ? <String>[
            KenneyAssets.exitSpriteFor(boss: false, dungeonId: dungeonId),
            KenneyAssets.exitSpriteFor(boss: true, dungeonId: dungeonId),
            KenneyAssets.gateSprite(open: false, dungeonId: dungeonId),
            KenneyAssets.gateSprite(open: true, dungeonId: dungeonId),
          ]
        : const <String>[];

    ui.Image? zoneStairs;
    ui.Image? zoneStairsBoss;
    ui.Image? zoneDoorClosed;
    ui.Image? zoneDoorOpen;
    if (customDungeon && structuralPaths.length == 4) {
      zoneStairs = await loadSoft(structuralPaths[0], targetWidth: 64);
      zoneStairsBoss = await loadSoft(structuralPaths[1], targetWidth: 64);
      zoneDoorClosed = await loadSoft(structuralPaths[2], targetWidth: 64);
      zoneDoorOpen = await loadSoft(structuralPaths[3], targetWidth: 64);
    }
    if (!mounted || gen != _loadGen) return;
    if (zoneStairs != null ||
        zoneStairsBoss != null ||
        zoneDoorClosed != null ||
        zoneDoorOpen != null) {
      setState(() {
        _zoneStairs = zoneStairs;
        _zoneStairsBoss = zoneStairsBoss;
        _zoneDoorClosed = zoneDoorClosed;
        _zoneDoorOpen = zoneDoorOpen;
      });
    }

    final propKindList = propKinds.toList();
    final propImages = <MapPropKind, ui.Image?>{};
    for (final kind in propKindList) {
      propImages[kind] = await loadSoft(
        KenneyAssets.propAsset(kind, dungeonId: dungeonId),
        targetWidth: 64,
      );
    }

    final enemySprites = List<ui.Image?>.filled(catalog.length, null);
    for (final asset in zoneEnemyAssets) {
      enemySprites[KenneyAssets.enemySpriteCatalogIndex(asset)] =
          await loadSoft(asset, targetWidth: 128);
    }
    if (!mounted || gen != _loadGen) return;

    setState(() {
      _propImages = propImages;
      _enemySprites = enemySprites;
      if (!_zoneArtReady &&
          _floorReady.isNotEmpty &&
          _wallReady.isNotEmpty &&
          _stairs != null) {
        _zoneArtReady = true;
      }
    });
  }

  /// Decodes [jobs] a few at a time so the fight can paint between them.
  Future<List<T>> _loadInSlices<T>(
    int gen,
    List<Future<T> Function()> jobs, {
    int size = 4,
  }) async {
    final out = <T>[];
    for (var i = 0; i < jobs.length; i += size) {
      if (!mounted || gen != _loadGen) return out;
      final end = math.min(i + size, jobs.length);
      out.addAll(await Future.wait([for (var j = i; j < end; j++) jobs[j]()]));
      if (end < jobs.length) {
        await Future<void>.delayed(const Duration(milliseconds: 8));
      }
    }
    return out;
  }

  Future<void> _loadDeferredSharedArt(
    int gen, {
    required Future<ui.Image> Function(
      String asset, {
      int? targetWidth,
      int? targetHeight,
    })
    load,
    required Future<ui.Image?> Function(
      String asset, {
      int? targetWidth,
      int? targetHeight,
    })
    loadSoft,
  }) async {
    final lootPaths = <String>{
      KenneyAssets.chestClosed,
      KenneyAssets.coinGold,
      KenneyAssets.sword,
      KenneyAssets.swordAlt,
      KenneyAssets.axe,
      KenneyAssets.dagger,
      KenneyAssets.hammer,
      KenneyAssets.staff,
      KenneyAssets.staffBlue,
      KenneyAssets.spear,
      KenneyAssets.bow,
      KenneyAssets.crossbow,
      KenneyAssets.gun,
      KenneyAssets.wand,
      KenneyAssets.fist,
      KenneyAssets.thrown,
      KenneyAssets.shield,
      KenneyAssets.shieldRound,
      KenneyAssets.book,
      KenneyAssets.helmet,
      KenneyAssets.chestArmor,
      KenneyAssets.cloak,
      KenneyAssets.boots,
      KenneyAssets.gloves,
      KenneyAssets.shoulders,
      KenneyAssets.belt,
      CustomAssets.iconRing,
      CustomAssets.iconNeck,
      CustomAssets.iconWrist,
      CustomAssets.iconLegs,
      CustomAssets.iconTrinket,
      CustomAssets.iconTome,
      KenneyAssets.ring,
      KenneyAssets.potionRed,
      KenneyAssets.potionGreen,
      KenneyAssets.potionBlue,
      KenneyAssets.vialBlue,
      KenneyAssets.iconBow,
    }.toList();

    final petPaths = [
      ...CustomAssets.petPortraitPaths,
      ...CustomAssets.combatPetPortraitPaths,
    ];
    final uniqueHeroPaths = CustomAssets.uniqueHeroSpecPaths;

    // A few pictures at a time. Decoding the whole catalog at once stalled
    // the first seconds of a dungeon.
    final shared = await _loadInSlices(gen, [
      ...lootPaths.map(
        (a) =>
            () => load(a, targetWidth: 64),
      ),
      ...petPaths.map(
        (a) =>
            () => load(a, targetWidth: 96),
      ),
      ...uniqueHeroPaths.map(
        (a) =>
            () => load(a, targetWidth: 128),
      ),
    ]);
    final sharedCount =
        lootPaths.length + petPaths.length + uniqueHeroPaths.length;
    if (!mounted || gen != _loadGen || shared.length != sharedCount) {
      return;
    }

    var i = 0;
    _lootByPath
      ..clear()
      ..addEntries([for (final path in lootPaths) MapEntry(path, shared[i++])]);
    _petsByPath
      ..clear()
      ..addEntries([for (final path in petPaths) MapEntry(path, shared[i++])]);
    _heroesBySpec
      ..clear()
      ..addEntries([
        for (final spec in CustomAssets.uniqueHeroSpecs)
          MapEntry(spec, shared[i++]),
      ]);

    // Doll overlays only — BAG `*_icon` crops are never painted in a dungeon.
    final bodyPaths = [
      ...BodyFamilyCatalog.allAssetPaths,
      ...OwnedGearAssets.dollOverlayPaths,
      if (LpcWarriorPaperdollFlags.fightEnabled)
        ...LpcFrameCatalog.pathsForParty(widget.director.state.heroes),
    ];
    final bodyImages = await _loadInSlices(
      gen,
      bodyPaths
          .map(
            (path) =>
                () => loadSoft(path, targetWidth: 128),
          )
          .toList(),
    );
    if (bodyImages.length != bodyPaths.length) return;
    final bodyEntries = <MapEntry<String, ui.Image>>[
      for (var i = 0; i < bodyPaths.length; i++)
        if (bodyImages[i] != null) MapEntry(bodyPaths[i], bodyImages[i]!),
    ];
    await HeroRigLibrary.loadEnabled();
    if (!mounted || gen != _loadGen) return;
    if (bodyEntries.isNotEmpty) {
      setState(() {
        _bodyByPath
          ..clear()
          ..addEntries(bodyEntries);
      });
    } else if (mounted) {
      setState(() {});
    }
    if (LpcWarriorPaperdollFlags.fightEnabled) {
      unawaited(
        LpcFightBodyArt.warmLayerBakesForParty(widget.director.state.heroes),
      );
    }
  }

  void _pinPartyCenter() {
    if (widget.director.awaitingWipeChoice) return;
    if (widget.director.state.isPartyDefeated) {
      widget.director.reviveParty();
      return;
    }
    final world = widget.director.spatial;
    final fighting = world?.enemies.any((e) => e.isAlive) ?? false;
    if (!fighting || world == null) return;
    final alive = world.heroes.where((h) => h.hp > 0).toList();
    if (alive.isEmpty) return;
    var cx = 0.0;
    var cy = 0.0;
    for (final h in alive) {
      cx += h.x;
      cy += h.y;
    }
    widget.director.setHudFocusAtWorld(cx / alive.length, cy / alive.length);
  }

  Offset? _worldAt(Offset local) {
    final tile = _liveTile;
    if (!tile.isFinite || tile <= 0) return null;
    return Offset(_liveCamX + local.dx / tile, _liveCamY + local.dy / tile);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.director.state;
    final farm = state.dungeonMode == DungeonMode.farm;
    final dailyEcho = MetaSystems.isActiveDailyRun(state);

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                fit: StackFit.expand,
                children: [
                  // Pinch and taps stay outside the fight clock. Only the paint
                  // follows combatFrame (~60 Hz). Wipe chrome stays on the
                  // shell notify (see GameDirector._shellNotifyEvery).
                  WebClickScope(
                    label: 'Dungeon map',
                    onPressed: _pinPartyCenter,
                    child: Semantics(
                      button: true,
                      label: SpatialDungeonView.mapSemanticsLabel(
                        plain: GameLogic.plainPlayerChrome(
                          widget.director.state,
                        ),
                      ),
                      onTap: _pinPartyCenter,
                      onLongPress: widget.director.godHandAtFocus,
                      child: Listener(
                        behavior: HitTestBehavior.deferToChild,
                        onPointerDown: _pinchDown,
                        onPointerMove: _pinchMove,
                        onPointerUp: _pinchUp,
                        onPointerCancel: _pinchUp,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (details) {
                            if (_pinching) return;
                            if (widget.director.awaitingWipeChoice) return;
                            if (widget.director.state.isPartyDefeated) {
                              widget.director.reviveParty();
                              return;
                            }
                            final at = _worldAt(details.localPosition);
                            if (at == null) return;
                            final fighting =
                                widget.director.spatial?.enemies.any(
                                  (e) => e.isAlive,
                                ) ??
                                false;
                            if (fighting) {
                              widget.director.setHudFocusAtWorld(at.dx, at.dy);
                            }
                          },
                          onLongPressStart: (details) {
                            if (_pinching) return;
                            if (widget.director.awaitingWipeChoice) return;
                            if (widget.director.state.isPartyDefeated) return;
                            final at = _worldAt(details.localPosition);
                            if (at == null) return;
                            widget.director.godHandAtWorld(at.dx, at.dy);
                          },
                          child: ListenableBuilder(
                            listenable: Listenable.merge([
                              widget.director.combatFrame,
                              HeroRigPainter.frameTick,
                              _pinchCols,
                              _floorFade,
                            ]),
                            builder: (context, _) {
                              final world = widget.director.spatial;
                              final room = widget.director.state.currentRoom;
                              final epoch = widget.director.floorEpoch;
                              final newFloor = epoch != _floorEpoch;
                              if (newFloor) {
                                _fightCols = null;
                                _goalWasClear = false;
                              }
                              final inFight =
                                  world?.enemies.any(
                                    (e) => e.hp > 0 && !e.dormant,
                                  ) ??
                                  false;
                              if (!_fightReadReset) {
                                _fightReadReset = true;
                                FightReadPace.reset();
                              }
                              FightReadPace.pace = widget
                                  .director
                                  .state
                                  .combatPace
                                  .clamp(1, 2)
                                  .toInt();
                              final target = _TileCamera.forWorld(
                                world,
                                constraints,
                                targetCols:
                                    _pinchCols.value ??
                                    widget.director.state.viewCols,
                                pinHeroIndex: widget.director.cameraHeroIndex,
                                cameraTopInset: widget.cameraTopInset,
                                cameraBottomInset: widget.cameraBottomInset,
                                lockCols: _pinchCols.value != null,
                                heldFightCols: inFight ? _fightCols : null,
                                goalWasClear: _goalWasClear,
                              );
                              _goalWasClear = target.goalClear;
                              if (inFight) {
                                _fightCols ??= target.visibleCols;
                              } else {
                                _fightCols = null;
                              }
                              if (newFloor) {
                                _floorEpoch = epoch;
                                final minimal =
                                    widget.director.state.vfxQuality ==
                                    VfxQuality.minimal;
                                if (minimal) {
                                  _floorCover = 0;
                                  _armFade = false;
                                } else {
                                  _floorCover = 1;
                                  _armFade = true;
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    if (!mounted) return;
                                    _armFade = false;
                                    _floorFade.forward(from: 0);
                                  });
                                }
                              } else if (_armFade) {
                                _floorCover = 1;
                              } else {
                                _floorCover = (1 - _floorFade.value).clamp(
                                  0.0,
                                  1.0,
                                );
                              }
                              final presentationCalm = fightPresentationCalm(
                                context,
                              );
                              final frame = widget.director.visualFrame;
                              final advanced = _easeVisualFrame == null
                                  ? 0
                                  : frame - _easeVisualFrame!;
                              final simDt = advanced <= 0
                                  ? 0.0
                                  : advanced.clamp(0, 20) *
                                        dungeonCamSimStep *
                                        AdBoost.combatDtMul(
                                          widget.director.state.metaDepth,
                                        );
                              final eased = dungeonCamEase(
                                prevX: _easeCamX,
                                prevY: _easeCamY,
                                prevTargetX: _aimCamX,
                                prevTargetY: _aimCamY,
                                targetX: target.camX,
                                targetY: target.camY,
                                newWorld: newFloor,
                                dt: simDt,
                              );
                              if (_easeCamX == null || newFloor || simDt > 0) {
                                _easeCamX = eased.x;
                                _easeCamY = eased.y;
                                _aimCamX = target.camX;
                                _aimCamY = target.camY;
                                _easeVisualFrame = frame;
                              }
                              // One punch, after the ease. forWorld leaves shake at 0 so a
                              // 2× sample cannot stack a second copy.
                              final shaken = dungeonCamShake(
                                x: eased.x,
                                y: eased.y,
                                shakeAmp: widget.director.combatShake > 0.02
                                    ? widget.director.combatShake * 0.38
                                    : 0,
                                visualFrame: widget.director.visualFrame,
                              );
                              _liveCamX = shaken.x;
                              _liveCamY = shaken.y;
                              _liveTile = target.tileSize;
                              final glowOriginX = -shaken.x * target.tileSize;
                              final glowOriginY = -shaken.y * target.tileSize;
                              final glowTile = target.tileSize;
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (!mounted) return;
                                final box =
                                    context.findRenderObject() as RenderBox?;
                                if (box == null ||
                                    !box.attached ||
                                    !box.hasSize) {
                                  return;
                                }
                                final top = box.localToGlobal(Offset.zero);
                                LootGlowHold.noteViewport(
                                  globalX: top.dx,
                                  globalY: top.dy,
                                  originX: glowOriginX,
                                  originY: glowOriginY,
                                  tile: glowTile,
                                );
                              });
                              final camera = _TileCamera(
                                camX: shaken.x,
                                camY: shaken.y,
                                tileSize: target.tileSize,
                                visibleCols: target.visibleCols,
                                visibleRows: target.visibleRows,
                              );
                              _TileRoomPainter paintLayer(
                                SpatialWorld ready,
                                _DungeonPaintLayer layer,
                              ) => _TileRoomPainter(
                                world: ready,
                                party: widget.director.state.heroes,
                                floorVariants: _floorReady,
                                wallVariants: _wallReady,
                                stairs: _zoneStairs ?? _stairs!,
                                stairsBoss: _zoneStairsBoss ?? _stairsBoss!,
                                doorClosed: _zoneDoorClosed ?? _doorClosed!,
                                doorOpen: _zoneDoorOpen ?? _doorOpen!,
                                propImages: _propImages,
                                roomType: room.type,
                                dungeonId: widget.director.state.dungeonId,
                                layoutSeed: ready.map.layoutSeed,
                                clearedChambers: ready.clearedChambers,
                                heroes: <ui.Image?>[
                                  _hero0,
                                  _hero1,
                                  _hero2,
                                  _hero3,
                                ],
                                heroesByClass: _heroesByClass,
                                heroesBySpec: _heroesBySpec,
                                bodyByPath: _bodyByPath,
                                enemies: _enemySprites,
                                chest: _chest!,
                                coin: _coin!,
                                sword: _sword!,
                                vial: _vial!,
                                lootByPath: _lootByPath,
                                petsByPath: _petsByPath,
                                camera: camera,
                                vfxQuality: widget.director.state.vfxQuality,
                                visualFrame: widget.director.visualFrame,
                                combatPaintEpoch:
                                    widget.director.combatFrame.value,
                                floorEpoch: epoch,
                                layer: layer,
                                presentationCalm: presentationCalm,
                                batterySaver: widget
                                    .director
                                    .state
                                    .metaDepth
                                    .roi2
                                    .batterySaver,
                                cameraBottomInset: widget.cameraBottomInset,
                                bossPreview: BossPreview.show(
                                  widget.director.state,
                                ),
                              );
                              final mapSize = Size(
                                constraints.maxWidth,
                                constraints.maxHeight,
                              );
                              if (_heldArtDisposed) {
                                _reloadDisposedArt(fromBuild: true);
                              }
                              final ready = world;
                              final canPaint =
                                  !_heldArtDisposed && _canPaintFloor;
                              return Stack(
                                fit: StackFit.expand,
                                children: [
                                  ready == null || !canPaint
                                      ? ColoredBox(
                                          color: Color(
                                            ZoneFloorStyle.byId(
                                              state.dungeonId,
                                            ).accentArgb,
                                          ),
                                          child: Center(
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                KenneySprite(
                                                  asset: KenneyAssets.torch,
                                                  size: 28,
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  GameLogic.dungeonNames[state
                                                          .dungeonId] ??
                                                      state.dungeonId,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  textAlign: TextAlign.center,
                                                  style: GameTheme.combat(
                                                    color: GameTheme.parchment,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  'Loading floor…',
                                                  style: GameTheme.readable(
                                                    color: GameTheme.torchHot,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        )
                                      : RepaintBoundary(
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              CustomPaint(
                                                size: mapSize,
                                                painter: paintLayer(
                                                  ready,
                                                  _DungeonPaintLayer.floor,
                                                ),
                                              ),
                                              CustomPaint(
                                                size: mapSize,
                                                painter: paintLayer(
                                                  ready,
                                                  _DungeonPaintLayer.live,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                  if (_floorCover > 0.01)
                                    Positioned.fill(
                                      child: IgnorePointer(
                                        child: ColoredBox(
                                          color: GameTheme.stoneDeep.withValues(
                                            alpha: _floorCover,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Floor payoff is the bottom loot log. Tips and KEY still
                  // use PlayShell FeedbackToast.
                  DungeonOfflineChrome(director: widget.director),
                  if (widget.director.awaitingWipeChoice)
                    DungeonWipePanel(
                      director: widget.director,
                      farm: farm,
                      dailyEcho: dailyEcho,
                    ),
                ],
              );
            },
          ),

          if (!widget.director.awaitingWipeChoice && state.isPartyDefeated)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Material(
                color: GameTheme.blood.withValues(alpha: 0.85),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Text(
                    state.inGauntlet || state.inAnyRiftMode
                        ? 'WIPED — End Run returns to hub'
                        : 'WIPED — use the Retry / Hub panel',
                    textAlign: TextAlign.center,
                    style: GameTheme.readable(color: GameTheme.torchHot),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class DungeonModeChip extends StatelessWidget {
  const DungeonModeChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.onLongPress,
    this.dense = false,
    this.prominent = false,
    this.tip,
    this.interactive = true,
    this.expand = false,
    this.maxLabelWidth,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool dense;

  /// Fight-speed chip. Stays a fixed size so the top strip cannot shrink it away.
  final bool prominent;
  final String? tip;
  final bool interactive;

  /// Fill the parent slot. The hit target stays 44dp; a long label ellipsizes
  /// and never shrinks the slot or the type size.
  final bool expand;

  /// When set, long labels ellipsis instead of stretching the top HUD.
  final double? maxLabelWidth;

  @override
  Widget build(BuildContext context) {
    final semanticsLabel = tip == null ? '$label dungeon mode' : '$label. $tip';
    final action = interactive ? onTap : null;
    final labelText = Text(
      label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: GameTheme.combat(
        comfort: true,
        color: selected ? GameTheme.torchHot : GameTheme.parchmentDim,
      ),
    );
    final child = Container(
      width: expand ? double.infinity : null,
      height: expand ? GameTheme.minTouch : null,
      constraints: BoxConstraints(
        minHeight: GameTheme.minTouch,
        minWidth: expand ? 0 : (prominent ? 76 : 0),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: prominent ? 8 : (dense ? 7 : 8),
        vertical: expand ? 0 : (dense ? 4 : 0),
      ),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected
            ? (prominent
                  ? GameTheme.buttonBrownTop
                  : GameTheme.buttonBrownBottom)
            : GameTheme.hudPartyRowIdle,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(
          color: selected ? GameTheme.torchHot : GameTheme.rarityCommon,
          width: prominent && selected ? 2 : 1,
        ),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: expand
              ? double.infinity
              : (maxLabelWidth ?? double.infinity),
        ),
        child: labelText,
      ),
    );
    if (!interactive) {
      return Semantics(label: semanticsLabel, child: child);
    }
    return WebClickScope(
      label: semanticsLabel,
      onPressed: action,
      child: Semantics(
        button: true,
        selected: selected,
        inMutuallyExclusiveGroup: true,
        label: semanticsLabel,
        onTap: action,
        onLongPress: onLongPress,
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(3),
          child: InkWell(
            onTap: action,
            onLongPress: onLongPress,
            borderRadius: BorderRadius.circular(3),
            child: child,
          ),
        ),
      ),
    );
  }
}

class GodHandRing extends StatelessWidget {
  const GodHandRing({
    super.key,
    required this.cooldown,
    required this.maxCooldown,
    this.onTap,
    this.urgent = false,
    this.readyLabel,
    this.coolingLabel,
    this.dense = false,
  });
  final double cooldown;

  /// Full CD length (matches [GameState.godHandCooldownSeconds]).
  final double maxCooldown;
  final VoidCallback? onTap;

  /// Brighter ring after repeated wipes on the same floor (nudge, not redesign).
  final bool urgent;

  /// Override ready / cooling semantics (first-hour plain English).
  final String? readyLabel;
  final String? coolingLabel;

  /// Phone top HUD: slightly smaller so FARM + gold + floor fit without overflow.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final ready = cooldown <= 0;
    final cdMax = maxCooldown > 0.05 ? maxCooldown : 1.1;
    final t = ready ? 1.0 : (1.0 - (cooldown / cdMax).clamp(0.0, 1.0));
    final color = ready
        ? (urgent ? GameTheme.accentWarn : GameTheme.torchHot)
        : GameTheme.parchmentDim;
    final label = ready
        ? (readyLabel ??
              (urgent
                  ? 'God Hand ready — long-press or fist to steer + smash'
                  : 'God Hand ready'))
        : (coolingLabel ?? 'Cooling ${formatCombatSeconds(cooldown)}');
    final action = onTap != null && ready ? onTap : null;
    final box = GameTheme.minTouch;
    final ring = dense ? 26.0 : 28.0;
    final fist = dense ? 16.0 : 18.0;
    return WebClickScope(
      label: label,
      onPressed: action,
      child: Material(
        color: Colors.transparent,
        child: Tooltip(
          message: label,
          excludeFromSemantics: true,
          child: InkWell(
            onTap: action,
            borderRadius: BorderRadius.circular(14),
            child: Semantics(
              button: true,
              enabled: action != null,
              label: label,
              onTap: action,
              excludeSemantics: true,
              child: SizedBox(
                width: box,
                height: box,
                child: Center(
                  child: SizedBox(
                    width: ring,
                    height: ring,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        CustomPaint(
                          painter: _GodHandRingPainter(
                            progress: t,
                            color: color,
                            ready: ready,
                          ),
                          child: Center(
                            child: ready
                                ? KenneySprite(
                                    asset: KenneyAssets.fist,
                                    size: fist,
                                    color: color,
                                  )
                                : Text(
                                    formatCombatSeconds(cooldown),
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.ellipsis,
                                    style: GameTheme.hint(color: color),
                                  ),
                          ),
                        ),
                        if (urgent && ready)
                          Positioned(
                            right: -6,
                            top: -4,
                            child: Text(
                              '!',
                              style: GameTheme.combat(
                                color: GameTheme.accentWarn,
                              ),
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

class _GodHandRingPainter extends CustomPainter {
  _GodHandRingPainter({
    required this.progress,
    required this.color,
    required this.ready,
  });

  final double progress;
  final Color color;
  final bool ready;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2 - 1.5;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = GameTheme.ink.withValues(alpha: 0.65)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = GameTheme.border.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    final sweep = 2 * math.pi * progress;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = ready ? 2.8 : 2.2
        ..strokeCap = StrokeCap.square,
    );
    if (ready) {
      canvas.drawCircle(
        c,
        r + 1.5,
        Paint()
          ..color = GameTheme.torch.withValues(alpha: 0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GodHandRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.ready != ready;
}

String _lastCamLog = '';

class _TileCamera {
  const _TileCamera({
    required this.camX,
    required this.camY,
    required this.tileSize,
    required this.visibleCols,
    required this.visibleRows,
    this.goalClear = false,
  });

  final double camX;
  final double camY;
  final double tileSize;
  final double visibleCols;
  final double visibleRows;
  final bool goalClear;

  factory _TileCamera.forWorld(
    SpatialWorld? world,
    BoxConstraints constraints, {
    double targetCols = 20,
    double shake = 0,
    int visualFrame = 0,
    int? pinHeroIndex,
    double cameraTopInset = 0,
    double cameraBottomInset = 0,
    bool lockCols = false,
    double? heldFightCols,
    bool goalWasClear = false,
  }) {
    if (world == null) {
      return const _TileCamera(
        camX: 0,
        camY: 0,
        tileSize: 1,
        visibleCols: 1,
        visibleRows: 1,
      );
    }
    final heroRows = world.heroes.where((h) => !h.isPet).map((h) {
      final shown = h.picturePoint();
      return (x: shown.x, y: shown.y, alive: h.isAlive, index: h.assetIndex);
    });
    final awakeEnemies = world.enemies
        .where((e) => e.hp > 0 && !e.dormant)
        .map((e) => (x: e.x, y: e.y, alive: true));
    final inFight = awakeEnemies.isNotEmpty;
    final party = dungeonPartyFocus(
      heroes: heroRows,
      mapCenterX: world.cols / 2,
      mapCenterY: world.rows / 2,
      pinIndex: pinHeroIndex,
    );
    ({double x, double y})? awakePack;
    var awakeD = double.infinity;
    for (final e in awakeEnemies) {
      final dx = e.x - party.x;
      final dy = e.y - party.y;
      final d = dx * dx + dy * dy;
      if (d < awakeD) {
        awakeD = d;
        awakePack = (x: e.x, y: e.y);
      }
    }
    final exit = world.map.exitPoint;
    final living = world.enemies.where((e) => e.hp > 0).toList();
    ({double x, double y})? farPack;
    var farD = double.infinity;
    for (final e in living) {
      final dx = e.x - party.x;
      final dy = e.y - party.y;
      final d = dx * dx + dy * dy;
      if (d < farD) {
        farD = d;
        farPack = (x: e.x, y: e.y);
      }
    }
    ({double x, double y})? chest;
    for (final p in world.map.props) {
      if (p.kind == MapPropKind.chest && (p.hero || p.happening)) {
        chest = (x: p.x + 0.5, y: p.y + 0.5);
        break;
      }
    }
    chest ??= () {
      for (final p in world.map.props) {
        if (p.kind == MapPropKind.chest) {
          return (x: p.x + 0.5, y: p.y + 0.5);
        }
      }
      return null;
    }();
    // A chest floor has no pack. The party card used to hide that chest
    // and leave the opening on an empty hall. A sleeping pack is not drawn,
    // so it must not zoom the phone out onto an empty hall.
    final visibleGoal = awakePack ?? chest;
    final approach = farPack ?? chest;
    var cols = math.min(targetCols, world.cols.toDouble());
    if (filmCaptureActive) {
      final delta = FilmRuntime.zoomColsDelta.clamp(0.0, cols / 2);
      if (delta > 0) {
        cols = (cols - delta).clamp(cols / 2, cols);
      }
    }
    // A fight keeps the columns it opened on. A death or a chest must not
    // step the zoom by two while bodies are still on screen.
    if (!lockCols && heldFightCols != null && heldFightCols > 1) {
      cols = math.min(world.cols.toDouble(), heldFightCols);
    } else if (!lockCols &&
        !world.awaitingExit &&
        visibleGoal != null &&
        constraints.maxWidth > 1 &&
        constraints.maxHeight > 1) {
      final readableMax = math.min(28.0, constraints.maxWidth / 14);
      final widened = math.min(
        world.cols.toDouble(),
        dungeonFitCols(
          partyX: party.x,
          partyY: party.y,
          goalX: visibleGoal.x,
          goalY: visibleGoal.y,
          viewWidth: constraints.maxWidth,
          viewHeight: constraints.maxHeight,
          targetCols: cols,
          topInsetPx: cameraTopInset,
          bottomInsetPx: cameraBottomInset,
          maxCols: math.max(cols, readableMax),
        ),
      );
      final tryTile = constraints.maxWidth / widened;
      if (tryTile > 0) {
        final tryRows = constraints.maxHeight / tryTile;
        final top = cameraTopInset <= 0 ? 5.0 : cameraTopInset / tryTile + 1.2;
        final bottom = cameraBottomInset <= 0
            ? 6.0
            : cameraBottomInset / tryTile + 1.2;
        final fits =
            (party.y - visibleGoal.y).abs() + top + bottom <= tryRows &&
            (party.x - visibleGoal.x).abs() + 4 <= widened;
        if (fits) cols = widened;
      }
    }
    final tileSize = constraints.maxWidth / cols;
    final visibleRows = constraints.maxHeight / tileSize;
    final topTiles = tileSize <= 0 ? 0.0 : cameraTopInset / tileSize;
    final bottomTiles = tileSize <= 0 ? 0.0 : cameraBottomInset / tileSize;
    final marginTop = math.max(4.5, topTiles + 0.9);
    final marginBottom = math.max(4.5, bottomTiles + 0.9);
    final clear =
        visibleGoal != null &&
        dungeonGoalHoldsClear(
          wasClear: goalWasClear,
          partyX: party.x,
          partyY: party.y,
          packX: visibleGoal.x,
          packY: visibleGoal.y,
          visibleCols: cols,
          visibleRows: visibleRows,
          cardRows: marginBottom,
          topMargin: marginTop,
        );
    final closedGates = world.map.gates
        .where((g) => !world.openGateIds.contains(g.id))
        .map((g) => (x: g.x + 0.5, y: g.y + 0.5));
    // A far pack does not steal the frame. The closed gate stays with the
    // party. An in-frame fight does not lock onto the nearest body.
    final gateFocus = !world.awaitingExit && approach != null && !clear
        ? dungeonGateFocus(
            partyX: party.x,
            partyY: party.y,
            packX: approach.x,
            packY: approach.y,
            closedGates: closedGates,
            visibleCols: cols,
            visibleRows: visibleRows,
            bottomInset: marginBottom,
            onlyWhenApart: false,
          )
        : null;
    var focusX = party.x;
    var focusY = party.y;
    if (filmCaptureActive && FilmRuntime.lockOnBoss) {
      for (final e in world.enemies) {
        if (e.hp > 0 && !e.dormant && e.role == EnemyRole.boss) {
          focusX = e.x;
          focusY = e.y;
          break;
        }
      }
    }
    final raw = filmCaptureActive && FilmRuntime.lockOnBoss
        ? (x: focusX, y: focusY)
        : dungeonLiveFocus(
      awaitingExit: world.awaitingExit,
      inFight: inFight,
      goalInClearView: clear,
      partyX: party.x,
      partyY: party.y,
      goalX: visibleGoal?.x,
      goalY: visibleGoal?.y,
      exitX: exit.$1 + 0.5,
      exitY: exit.$2 + 0.5,
      gateFocus: gateFocus,
      heroes: heroRows,
      awakeEnemies: awakeEnemies,
      mapCenterX: world.cols / 2,
      mapCenterY: world.rows / 2,
      pinIndex: pinHeroIndex,
      visibleCols: cols,
      visibleRows: visibleRows,
      marginTop: marginTop,
      marginBottom: marginBottom,
      nearbyTiles: math.min(cols, visibleRows) * 0.45,
      maxShiftX: cols * 0.18,
      maxShiftY: visibleRows * 0.14,
    );
    final focus = world.awaitingExit
        ? raw
        : dungeonIncludeParty(
            focusX: raw.x,
            focusY: raw.y,
            heroes: heroRows.where((h) => h.alive).map((h) => (x: h.x, y: h.y)),
            visibleCols: cols,
            visibleRows: visibleRows,
            marginTop: marginTop,
            marginBottom: marginBottom,
          );
    if (kDebugMode && approach != null) {
      final gateWon = gateFocus != null;
      final key =
          '${party.y.toStringAsFixed(0)}>${approach.x.toStringAsFixed(0)},${approach.y.toStringAsFixed(0)}:$clear:$gateWon';
      if (key != _lastCamLog) {
        _lastCamLog = key;
        DebugPlayLog.event(
          'cam',
          'rows=${visibleRows.toStringAsFixed(1)} '
              'cols=${cols.toStringAsFixed(1)} clear=$clear '
              'party=${party.x.toStringAsFixed(1)},${party.y.toStringAsFixed(1)} '
              'goal=${approach.x.toStringAsFixed(1)},${approach.y.toStringAsFixed(1)} '
              'gate=$gateWon',
        );
      }
    }
    final origin = dungeonCamOrigin(
      focusX: focus.x,
      focusY: focus.y,
      visibleCols: cols,
      visibleRows: visibleRows,
      shakeAmp: shake > 0.02 ? shake * 0.38 : 0,
      visualFrame: visualFrame,
    );
    final camX = origin.camX;
    final camY = origin.camY;
    return _TileCamera(
      camX: camX,
      camY: camY,
      tileSize: tileSize,
      visibleCols: cols,
      visibleRows: visibleRows,
      goalClear: clear,
    );
  }
}
