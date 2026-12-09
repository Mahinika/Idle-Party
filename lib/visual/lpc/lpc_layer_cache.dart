import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../models/hero.dart';
import 'lpc_gear_layers.dart';
import 'lpc_layer_bake.dart';
import 'lpc_layer_manifest.dart';

class _Baked {
  _Baked(this.signature, this.image, this.armed);

  final String signature;
  final ui.Image image;
  final bool armed;
}

/// Baked LPC fight sheets, one per hero, rebuilt when their gear changes.
///
/// [frame] is synchronous for the painter. It returns the last bake for the
/// hero (even while a newer gear set bakes) and starts a bake when the worn
/// layers differ. Debug-only through [LpcWarriorPainter] today.
abstract final class LpcLayerCache {
  static LpcLayerManifest? _manifest;
  static Future<LpcLayerManifest?>? _manifestLoad;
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
      LpcGearLayers.variantsFor(hero).join('+');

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
    final m = _manifest;
    if (baked == null || m == null) return null;
    final key = LpcGearLayers.manifestStem(stem, armed: baked.armed);
    final idxs = m.stems[key] ?? m.stems['idle']!;
    final fi = idxs[frameIndex.clamp(0, idxs.length - 1)];
    const s = LpcLayerBake.size;
    final col = fi % LpcLayerBake.columns;
    final row = fi ~/ LpcLayerBake.columns;
    return (
      baked.image,
      ui.Rect.fromLTWH(col * s.toDouble(), row * s.toDouble(), s.toDouble(), s.toDouble()),
    );
  }

  /// Bakes [hero]'s current look if it is not baked yet. Returns the sheet.
  static Future<ui.Image?> ensure(PartyHero hero) async {
    final variants = LpcGearLayers.variantsFor(hero);
    final sig = variants.join('+');
    final have = _baked[hero.id];
    if (have != null && have.signature == sig) return have.image;
    if (_pending[hero.id] == sig) return null;
    _pending[hero.id] = sig;
    try {
      final m = await _loadManifest();
      if (m == null) return null;
      final parts = <LpcPartPixels>[];
      for (final p in m.partsFor(variants)) {
        final px = _partPixels[p.id] ??= await _decode(LpcLayerManifest.pathOf(p));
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
      _baked[hero.id] = _Baked(sig, image, LpcGearLayers.armed(variants));
      return image;
    } catch (e) {
      debugPrint('[IP] LPC layer bake failed: $e');
      return null;
    } finally {
      if (_pending[hero.id] == sig) _pending.remove(hero.id);
    }
  }

  static Future<LpcLayerManifest?> _loadManifest() {
    final m = _manifest;
    if (m != null) return SynchronousFuture(m);
    return _manifestLoad ??= () async {
      try {
        final bytes = await loadAsset(LpcLayerManifest.assetPath);
        final text = utf8.decode(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        );
        return _manifest = LpcLayerManifest.parse(text);
      } catch (e) {
        debugPrint('[IP] LPC layer manifest missing: $e');
        _manifestLoad = null;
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
    ui.decodeImageFromPixels(rgba, w, h, ui.PixelFormat.rgba8888, done.complete);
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
    _manifest = null;
    _manifestLoad = null;
    loadAsset = rootBundle.load;
    bakeInline = false;
    enabled = true;
  }
}
