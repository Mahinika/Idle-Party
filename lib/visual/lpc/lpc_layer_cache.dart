import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../models/hero.dart';
import '../body_family.dart';
import '../hero_anim_state.dart';
import 'lpc_gear_layers.dart';
import 'lpc_layer_bake.dart';
import 'lpc_layer_manifest.dart';

class _Baked {
  _Baked(this.signature, this.image, this.variants, this.manifest);

  final String signature;
  final ui.Image image;
  final List<String> variants;
  final LpcLayerManifest manifest;
}

/// Baked LPC fight sheets, one per hero, rebuilt when their gear changes.
///
/// [frame] is synchronous for the painter. It returns the last bake for the
/// hero (even while a newer gear set bakes) and starts a bake when the worn
/// layers differ. Each family (warrior, rogue, healer) has its own manifest.
/// Used by [LpcFightPainter] for warrior, rogue, and healer layer bakes.
abstract final class LpcLayerCache {
  static final Map<BodyFamily, LpcLayerManifest> _manifests = {};
  static final Map<BodyFamily, Future<LpcLayerManifest?>> _manifestLoads = {};
  static final Map<String, Uint8List> _partPixels = {};
  static final Map<String, _Baked> _baked = {};
  static final Map<String, String> _pending = {};

  /// Off: the painter keeps the tier composites (tests of that fallback).
  static bool enabled = true;

  /// Test hook: where asset bytes come from.
  @visibleForTesting
  static Future<ByteData> Function(String path) loadAsset = rootBundle.load;

  /// Test hook: run the bake inline instead of on an isolate.
  @visibleForTesting
  static bool bakeInline = false;

  static String signatureFor(PartyHero hero) =>
      '${BodyFamilyCatalog.familyFor(hero).name}:'
      '${LpcGearLayers.variantsFor(hero).join('+')}';

  /// The sheet and source rect for [stem] frame [frameIndex], or null when
  /// nothing is baked yet for this hero.
  static (ui.Image, ui.Rect)? frame(
    PartyHero hero,
    String stem,
    int frameIndex,
  ) {
    if (!enabled) return null;
    final sig = signatureFor(hero);
    final baked = _baked[hero.id];
    if (baked == null || baked.signature != sig) {
      unawaited(ensure(hero));
    }
    if (baked == null) return null;
    final idxs = _stemFrames(baked, stem);
    return _rect(baked, idxs[frameIndex.clamp(0, idxs.length - 1)]);
  }

  /// Like [frame], but picks the frame from the pose progress over the
  /// clip the worn gear plays (a bow's shot, a mace swing, a heal cast).
  static (ui.Image, ui.Rect)? frameForPose(
    PartyHero hero,
    String stem,
    HeroAnimPose pose,
  ) {
    if (!enabled) return null;
    final sig = signatureFor(hero);
    final baked = _baked[hero.id];
    if (baked == null || baked.signature != sig) {
      unawaited(ensure(hero));
    }
    if (baked == null) return null;
    final key =
        pose.kind == HeroAnimKind.cast &&
            stem == 'attack' &&
            baked.manifest.stems.containsKey('cast')
        ? 'cast'
        : stem;
    final idxs = _stemFrames(baked, key);
    final n = idxs.length;
    final int i;
    if (n <= 1) {
      i = 0;
    } else if (key == 'idle') {
      i = pose.frame.clamp(0, n - 1);
    } else {
      i = (pose.progress.clamp(0.0, 1.0) * n).floor().clamp(0, n - 1);
    }
    return _rect(baked, idxs[i]);
  }

  /// Output frames of the clip [stem] resolves to for this bake.
  static List<int> _stemFrames(_Baked baked, String stem) {
    final m = baked.manifest;
    final key = m.resolveStem(
      stem,
      baked.variants,
      armed: LpcGearLayers.armed(baked.variants),
    );
    return m.stems[key] ?? m.stems['idle']!;
  }

  static (ui.Image, ui.Rect) _rect(_Baked baked, int fi) {
    const s = LpcLayerBake.size;
    final col = fi % LpcLayerBake.columns;
    final row = fi ~/ LpcLayerBake.columns;
    return (
      baked.image,
      ui.Rect.fromLTWH(
        col * s.toDouble(),
        row * s.toDouble(),
        s.toDouble(),
        s.toDouble(),
      ),
    );
  }

  /// Bakes [hero]'s current look if it is not baked yet. Returns the sheet.
  static Future<ui.Image?> ensure(PartyHero hero) async {
    final family = BodyFamilyCatalog.familyFor(hero);
    if (!LpcGearLayers.supports(family)) return null;
    final variants = LpcGearLayers.variantsFor(hero);
    final sig = signatureFor(hero);
    final have = _baked[hero.id];
    if (have != null && have.signature == sig) return have.image;
    if (_pending[hero.id] == sig) return null;
    _pending[hero.id] = sig;
    try {
      final m = await _loadManifest(family);
      if (m == null) return null;
      final parts = <LpcPartPixels>[];
      for (final p in m.partsFor(variants)) {
        final path = LpcLayerManifest.pathIn(family, p);
        final px = _partPixels[path] ??= await _decode(path);
        parts.add(LpcPartPixels(p, px));
      }
      final job = LpcBakeJob(
        frames: m.frames,
        palette: m.palette,
        outline: m.outline,
        parts: parts,
      );
      final rgba = bakeInline
          ? LpcLayerBake.bake(job)
          : await compute(LpcLayerBake.bake, job);
      if (_pending[hero.id] != sig) return null; // a newer look won
      final image = await _fromPixels(
        rgba,
        LpcLayerBake.size * LpcLayerBake.columns,
        LpcLayerBake.size * LpcLayerBake.rowsFor(m.frameCount),
      );
      _baked.remove(hero.id)?.image.dispose();
      _baked[hero.id] = _Baked(sig, image, variants, m);
      return image;
    } catch (e) {
      debugPrint('[IP] LPC layer bake failed: $e');
      return null;
    } finally {
      if (_pending[hero.id] == sig) _pending.remove(hero.id);
    }
  }

  static Future<LpcLayerManifest?> _loadManifest(BodyFamily family) {
    final m = _manifests[family];
    if (m != null) return SynchronousFuture(m);
    return _manifestLoads[family] ??= () async {
      try {
        final bytes = await loadAsset(LpcLayerManifest.assetPathFor(family));
        final text = utf8.decode(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        );
        return _manifests[family] = LpcLayerManifest.parse(text);
      } catch (e) {
        debugPrint('[IP] LPC layer manifest missing (${family.name}): $e');
        _manifestLoads.remove(family);
        return null;
      }
    }();
  }

  static Future<Uint8List> _decode(String path) async {
    final data = await loadAsset(path);
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    final frame = await codec.getNextFrame();
    codec.dispose();
    final bytes = await frame.image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    frame.image.dispose();
    return bytes!.buffer.asUint8List();
  }

  static Future<ui.Image> _fromPixels(Uint8List rgba, int w, int h) {
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      w,
      h,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    return done.future;
  }

  /// Bakes waiting or finished, for tests and the debug overlay.
  static bool isBaked(PartyHero hero) =>
      _baked[hero.id]?.signature == signatureFor(hero);

  static void clear() {
    for (final b in _baked.values) {
      b.image.dispose();
    }
    _baked.clear();
    _pending.clear();
    _partPixels.clear();
  }

  @visibleForTesting
  static void resetForTest() {
    clear();
    _manifests.clear();
    _manifestLoads.clear();
    loadAsset = rootBundle.load;
    bakeInline = false;
    enabled = true;
  }
}
