import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../assets/custom_assets.dart';
import '../models/hero.dart';
import '../visual/body_family.dart';
import '../visual/rig/hero_rig_library.dart';
import '../visual/lpc/lpc_fight_painter.dart';
import '../visual/lpc/lpc_frame_catalog.dart';
import '../visual/lpc/lpc_gear_tier.dart';
import '../visual/lpc/lpc_gear_layers.dart';
import '../visual/lpc/lpc_layer_cache.dart';
import '../visual/lpc/lpc_warrior_flags.dart';
import '../visual/rig/hero_rig_painter.dart';
import '../visual/owned_gear_assets.dart';
import '../visual/character_visual_pose.dart';
import '../visual/hero_anim_state.dart';
import 'decoded_image_cache.dart';
import '../assets/kenney_assets.dart';
import 'kenney_sprite.dart';

/// GEAR / party HUD: owned body + same 128×128 gear overlays as dungeon.
///
/// Specs with [CustomAssets.hasUniqueHeroSprite] (Druid forms) draw
/// the form PNG only — no undertunic or gear overlays. Shadow uses the
/// priest paper doll with a purple cloth tint.
class HeroDollSprite extends StatefulWidget {
  const HeroDollSprite({
    super.key,
    required this.hero,
    this.partyIndex = 0,
    this.size = 32,
    this.walkFrame = 0,
    this.demonForm = false,
    this.forcePaperDoll = false,
    this.lpcPaperdoll = false,
  });

  final PartyHero hero;
  final int partyIndex;
  final double size;

  /// Demonology metamorphosis tint. Hub GEAR leaves this off.
  final bool demonForm;

  /// Draw the undertunic and worn gear even for a spec whose fight picture
  /// is a form (Druid, Shadow). Hub and dungeon leave this off.
  final bool forcePaperDoll;

  /// GEAR sheet dolls: same LPC stack as the live fight when the LPC flag is
  /// on. Town, roster, and fight HUD chips leave this off (cutout rig).
  final bool lpcPaperdoll;

  /// Reserved for future walk-frame previews (idle in GEAR for now).
  final int walkFrame;

  /// Dolls still decoding. The lookbook waits on this instead of a fixed delay.
  static int pendingLoads = 0;

  @override
  State<HeroDollSprite> createState() => _HeroDollSpriteState();
}

class _HeroDollSpriteState extends State<HeroDollSprite>
    with WidgetsBindingObserver {
  ui.Image? _body;
  Map<String, ui.Image> _overlays = const {};
  String? _fallbackPath;
  String? _formPath;
  int _loadGen = 0;
  int _artEpoch = 0;
  bool _reloadQueued = false;
  bool _lpcDollReady = false;

  bool _wantsLpcDoll(PartyHero hero) =>
      widget.lpcPaperdoll &&
      LpcWarriorPaperdollFlags.enabled &&
      LpcFrameCatalog.drawsHeroInFight(hero);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _artEpoch = DecodedImageCache.epoch;
    _reload();
    LpcWarriorPaperdollFlags.listenable.addListener(_onLpcFlagChanged);
  }

  void _onLpcFlagChanged() {
    if (!mounted) return;
    _reload();
  }

  @override
  void dispose() {
    LpcWarriorPaperdollFlags.listenable.removeListener(_onLpcFlagChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _reloadIfDisposed();
    }
  }

  bool get _dollArtDisposed =>
      _artEpoch != DecodedImageCache.epoch ||
      DecodedImageCache.isDisposed(_body) ||
      DecodedImageCache.anyDisposed(_overlays.values);

  void _reloadIfDisposed({bool fromBuild = false}) {
    if (!_dollArtDisposed || _reloadQueued) return;
    _reloadQueued = true;
    void go() {
      _reloadQueued = false;
      if (!mounted || !_dollArtDisposed) return;
      HeroRigPainter.evictDisposedImages();
      _reload();
    }

    if (fromBuild) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) go();
      });
    } else {
      go();
    }
  }

  @override
  void didUpdateWidget(covariant HeroDollSprite oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hero.id != widget.hero.id ||
        oldWidget.hero.specId != widget.hero.specId ||
        oldWidget.hero.gearAffinity != widget.hero.gearAffinity ||
        oldWidget.hero.race != widget.hero.race ||
        oldWidget.hero.sex != widget.hero.sex ||
        oldWidget.forcePaperDoll != widget.forcePaperDoll ||
        oldWidget.lpcPaperdoll != widget.lpcPaperdoll ||
        !_sameEquipKeys(oldWidget.hero, widget.hero)) {
      _reload();
    }
  }

  static bool _sameEquipKeys(PartyHero a, PartyHero b) {
    if (a.equipped.length != b.equipped.length) return false;
    for (final e in a.equipped.entries) {
      final other = b.equipped[e.key];
      if (other == null) return false;
      if (other.id != e.value.id ||
          other.visualSetId != e.value.visualSetId ||
          other.armorType != e.value.armorType ||
          other.rarity != e.value.rarity) {
        return false;
      }
    }
    return true;
  }

  Future<void> _reload() async {
    HeroDollSprite.pendingLoads++;
    try {
      await _reloadBody();
    } finally {
      HeroDollSprite.pendingLoads--;
    }
  }

  Future<void> _reloadBody() async {
    final gen = ++_loadGen;
    final useForm =
        !widget.forcePaperDoll &&
        CustomAssets.hasUniqueHeroSprite(widget.hero.specId);
    if (useForm) {
      final formPath = CustomAssets.heroForSpec(widget.hero.specId);
      ui.Image? form;
      try {
        form = await DecodedImageCache.load(formPath, targetWidth: 96);
      } catch (e, st) {
        if (kDebugMode) debugPrint('HeroDollSprite form load failed: $e\n$st');
      }
      if (!mounted || gen != _loadGen) return;
      setState(() {
        _formPath = formPath;
        _body = form;
        _overlays = const {};
        _fallbackPath = null;
        _lpcDollReady = false;
        _artEpoch = DecodedImageCache.epoch;
      });
      return;
    }

    final family = BodyFamilyCatalog.familyFor(widget.hero);
    final wantsLpc = _wantsLpcDoll(widget.hero);
    final bodyPath = BodyFamilyCatalog.assetFor(widget.hero, HeroAnimKind.idle);
    _fallbackPath = KenneyAssets.heroSpriteForSpec(widget.hero.specId);
    // Owned bodies/overlays are 128×128. Upscaling to 256 then painting with
    // FilterQuality.none made GEAR dolls softer than the dungeon.
    const decodeW = 128;

    ui.Image? body;
    final overlays = <String, ui.Image>{};
    var lpcDollReady = false;
    try {
      if (!wantsLpc) {
        body = await DecodedImageCache.load(bodyPath, targetWidth: decodeW);
      }
      await HeroRigLibrary.load(family);
      final pose = CharacterVisualPose.resolve(
        hero: widget.hero,
        anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
        partyIndex: widget.partyIndex,
        owned: true,
      );
      final paths = <String>{
        if (wantsLpc && LpcFrameCatalog.hasTierFrames(family))
          ...LpcFrameCatalog.pathsForIdleTier(
            LpcGearTierResolver.forHero(widget.hero),
            family: family,
          )
        else if (!wantsLpc) ...[
          if (pose.bodyTintAsset != null) pose.bodyTintAsset!,
          for (final layer in pose.layers)
            if (layer.ownedAsset != null) layer.ownedAsset!,
        ],
      };
      for (final path in paths) {
        try {
          overlays[path] = await DecodedImageCache.load(
            path,
            targetWidth: decodeW,
          );
        } catch (e, st) {
          final idle = OwnedGearAssets.idleFallback(path);
          final native = OwnedGearAssets.nativeCutFallback(
            idle == path ? path : idle,
          );
          final fallback = idle != path ? idle : native;
          if (fallback != null && fallback != path) {
            try {
              overlays[path] = await DecodedImageCache.load(
                fallback,
                targetWidth: decodeW,
              );
            } catch (e2, st2) {
              if (kDebugMode) {
                debugPrint(
                  'HeroDollSprite overlay load failed ($path): $e2\n$st2',
                );
              }
            }
          } else {
            if (kDebugMode) debugPrint('HeroDollSprite overlay load failed ($path): $e\n$st');
          }
        }
      }
    } catch (e, st) {
      if (kDebugMode) debugPrint('HeroDollSprite body/overlays load failed: $e\n$st');
    }

    if (!mounted || gen != _loadGen) return;
    if (wantsLpc) {
      if (LpcGearLayers.supports(family)) {
        await LpcLayerCache.ensure(widget.hero);
        lpcDollReady =
            LpcLayerCache.frame(widget.hero, 'idle', 0) != null ||
            LpcLayerCache.frameForPose(
                  widget.hero,
                  'idle',
                  const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
                ) !=
                null;
      }
      if (LpcFrameCatalog.hasTierFrames(family)) {
        final tier = LpcGearTierResolver.forHero(widget.hero);
        final idlePath = LpcFrameCatalog.framePath(
          tier: tier,
          stem: 'idle',
          frameIndex: 0,
          family: family,
        );
        body = overlays[idlePath];
        lpcDollReady = body != null;
      }
    } else {
      // Stay on the class picture until the skeleton is cut. Painting the
      // body early showed the still doll for several seconds.
      try {
        await HeroRigPainter.warmHero(widget.hero);
      } catch (e, st) {
        if (kDebugMode) debugPrint('HeroDollSprite rig warm failed: $e\n$st');
      }
    }
    if (!mounted || gen != _loadGen) return;
    setState(() {
      _formPath = null;
      _body = body;
      _overlays = overlays;
      _lpcDollReady = lpcDollReady;
      _artEpoch = DecodedImageCache.epoch;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_dollArtDisposed) {
      _reloadIfDisposed(fromBuild: true);
    }
    final alive = widget.hero.currentHp > 0;
    final body = _dollArtDisposed ? null : _body;
    final formPath = _formPath;

    Widget child;
    if (formPath != null) {
      // Unique form PNG — prefer decoded image; KenneySprite as soft fallback.
      if (body != null) {
        child = CustomPaint(
          size: Size.square(widget.size),
          painter: _FormDollPainter(image: body),
        );
      } else {
        child = KenneySprite(asset: formPath, size: widget.size);
      }
    } else if (body != null || _lpcDollReady) {
      child = CustomPaint(
        size: Size.square(widget.size),
        painter: _OwnedDollPainter(
          body: body,
          overlays: _overlays,
          hero: widget.hero,
          partyIndex: widget.partyIndex,
          lpcPaperdoll: widget.lpcPaperdoll,
        ),
      );
    } else {
      final asset =
          _fallbackPath ?? KenneyAssets.heroSpriteForSpec(widget.hero.specId);
      final tint = KenneyAssets.heroTintForSpec(widget.hero.specId);
      child = KenneySprite(asset: asset, size: widget.size);
      if (tint != null) {
        child = ColorFiltered(
          colorFilter: ColorFilter.mode(tint, BlendMode.modulate),
          child: child,
        );
      }
    }

    if (widget.demonForm) {
      child = ColorFiltered(
        colorFilter: const ColorFilter.mode(
          Color(0xFF8040C0),
          BlendMode.modulate,
        ),
        child: child,
      );
    }

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Opacity(opacity: alive ? 1 : 0.35, child: child),
    );
  }
}

class _FormDollPainter extends CustomPainter {
  const _FormDollPainter({required this.image});

  final ui.Image image;

  @override
  void paint(Canvas canvas, Size size) {
    final dst = Rect.fromLTWH(0, 0, size.width, size.height);
    final src = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    canvas.drawImageRect(
      image,
      src,
      dst,
      Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(covariant _FormDollPainter oldDelegate) =>
      !identical(image, oldDelegate.image);
}

class _OwnedDollPainter extends CustomPainter {
  _OwnedDollPainter({
    required this.body,
    required this.overlays,
    required this.hero,
    required this.partyIndex,
    required this.lpcPaperdoll,
  }) : super(repaint: HeroRigPainter.frameTick);

  final ui.Image? body;
  final Map<String, ui.Image> overlays;
  final PartyHero hero;
  final int partyIndex;
  final bool lpcPaperdoll;

  @override
  void paint(Canvas canvas, Size size) {
    final pose = CharacterVisualPose.resolve(
      hero: hero,
      anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
      partyIndex: partyIndex,
      owned: true,
    );
    final images = Map<String, ui.Image>.of(overlays);
    final wantsLpc = lpcPaperdoll &&
        LpcWarriorPaperdollFlags.enabled &&
        LpcFrameCatalog.drawsHeroInFight(hero);
    if (!wantsLpc && body != null) {
      final idle = pose.bodyIdleAsset;
      if (idle != null) images[idle] = body!;
    }
    final center = Offset(size.width / 2, size.height / 2);
    final span = size.shortestSide;
    if (wantsLpc &&
        LpcFightPainter.paint(
          canvas,
          center,
          span,
          pose: pose,
          images: images,
          hero: hero,
        )) {
      return;
    }
    if (body == null) return;
    HeroRigPainter.paintOwned(
      canvas,
      center,
      span,
      body: body!,
      images: images,
      pose: pose,
      heroId: hero.id,
    );
  }

  @override
  bool shouldRepaint(covariant _OwnedDollPainter oldDelegate) =>
      !identical(body, oldDelegate.body) ||
      !identical(overlays, oldDelegate.overlays) ||
      hero.id != oldDelegate.hero.id ||
      hero.equipped != oldDelegate.hero.equipped ||
      partyIndex != oldDelegate.partyIndex ||
      lpcPaperdoll != oldDelegate.lpcPaperdoll;
}
