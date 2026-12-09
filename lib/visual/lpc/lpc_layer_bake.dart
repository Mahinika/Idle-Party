import 'dart:typed_data';

import 'lpc_layer_manifest.dart';

/// RGBA bytes of one part strip (cells of `part.w` × `part.h`, side by side).
class LpcPartPixels {
  const LpcPartPixels(this.part, this.rgba);

  final LpcLayerPart part;
  final Uint8List rgba;
}

/// Everything one bake needs; plain data so it can cross to an isolate.
class LpcBakeJob {
  const LpcBakeJob({
    required this.frames,
    required this.palette,
    required this.outline,
    required this.parts,
  });

  final List<LpcLayerFrame> frames;
  final List<int> palette;
  final int outline;
  final List<LpcPartPixels> parts;
}

/// Stacks the worn LPC parts and finishes each frame like the prototype:
/// lean, warm outline + rim light + foot falloff, palette snap, shift, then
/// flash / ghost / spark. Mirrors `compose()` in tool/lpc_layers/export.py
/// pixel for pixel; `test/visual/lpc_layer_bake_test.dart` checks that.
///
/// [bake] returns RGBA for a sheet of 128×128 cells, [columns] per row,
/// frame `i` at column `i % columns`, row `i ~/ columns`. A grid keeps the
/// texture well under phone GPU size limits (53 frames → 1024×896).
abstract final class LpcLayerBake {
  static const size = 128;
  static const columns = 8;

  static int rowsFor(int frames) => (frames + columns - 1) ~/ columns;

  static Uint8List bake(LpcBakeJob job) {
    final n = job.frames.length;
    final stride = size * columns * 4;
    final out = Uint8List(stride * size * rowsFor(n));
    final nearest = <int, int>{};
    for (var fi = 0; fi < n; fi++) {
      final frame = bakeFrame(job, fi, nearest);
      final ox = (fi % columns) * size * 4;
      final oy = (fi ~/ columns) * size;
      for (var y = 0; y < size; y++) {
        final row = (oy + y) * stride + ox;
        out.setRange(row, row + size * 4, frame, y * size * 4);
      }
    }
    return out;
  }

  /// One 128×128 RGBA frame.
  static Uint8List bakeFrame(
    LpcBakeJob job,
    int fi, [
    Map<int, int>? nearestCache,
  ]) {
    final spec = job.frames[fi];
    final stack = <(int, int, int, LpcPartPixels)>[];
    for (final pp in job.parts) {
      final p = pp.part;
      if (fi >= p.present.length || !p.present[fi]) continue;
      final z = spec.raiseShield && p.kind == 'shield' && p.z > 50
          ? p.z + 200
          : p.z;
      final tail = spec.weaponTail && p.kind == 'weapon' ? 1 : 0;
      stack.add((z, tail, p.order, pp));
    }
    stack.sort((a, b) {
      if (a.$1 != b.$1) return a.$1.compareTo(b.$1);
      if (a.$2 != b.$2) return a.$2.compareTo(b.$2);
      return a.$3.compareTo(b.$3);
    });

    var can = Uint8List(size * size * 4);
    for (final (_, _, _, pp) in stack) {
      _blitCell(can, pp, fi);
    }
    if (spec.lean != 0) can = _lean(can, spec.lean);
    can = _outlineAndLight(can, job.outline);
    _quantize(can, job.palette, nearestCache ?? <int, int>{});
    if (spec.dx != 0 || spec.dy != 0) can = _shift(can, spec.dx, spec.dy);
    switch (spec.fx) {
      case 'flash':
        _flash(can);
      case 'ghost':
        can = _ghost(can, spec.ghostDx - spec.dx);
      case 'spark':
        _spark(can, spec.sparkX, spec.sparkY);
    }
    return can;
  }

  static void _blitCell(Uint8List can, LpcPartPixels pp, int fi) {
    final p = pp.part;
    final stripW = p.w * p.present.length;
    for (var cy = 0; cy < p.h; cy++) {
      final y = p.y + cy;
      if (y < 0 || y >= size) continue;
      for (var cx = 0; cx < p.w; cx++) {
        final x = p.x + cx;
        if (x < 0 || x >= size) continue;
        final si = (cy * stripW + fi * p.w + cx) * 4;
        final a = pp.rgba[si + 3];
        if (a == 0) continue;
        final di = (y * size + x) * 4;
        // Recoloured layers are opaque; alpha_composite of an opaque pixel
        // replaces what is under it.
        can[di] = pp.rgba[si];
        can[di + 1] = pp.rgba[si + 1];
        can[di + 2] = pp.rgba[si + 2];
        can[di + 3] = 255;
      }
    }
  }

  /// (x0, y0, x1, y1) of alpha > 0, y1/x1 exclusive; null when empty.
  static (int, int, int, int)? _bbox(Uint8List im) {
    var x0 = size, y0 = size, x1 = -1, y1 = -1;
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        if (im[(y * size + x) * 4 + 3] == 0) continue;
        if (x < x0) x0 = x;
        if (x > x1) x1 = x;
        if (y < y0) y0 = y;
        if (y > y1) y1 = y;
      }
    }
    if (x1 < 0) return null;
    return (x0, y0, x1 + 1, y1 + 1);
  }

  /// Python's round(): halves go to the even neighbour.
  static int _roundHalfEven(double v) {
    final f = v.floorToDouble();
    final diff = v - f;
    if (diff > 0.5) return f.toInt() + 1;
    if (diff < 0.5) return f.toInt();
    final i = f.toInt();
    return i.isEven ? i : i + 1;
  }

  static Uint8List _lean(Uint8List can, int lean) {
    final bb = _bbox(can);
    if (bb == null) return can;
    final top = bb.$2;
    final hip = top + ((bb.$4 - top) * 0.55).toInt();
    final out = Uint8List(can.length);
    final span = hip - top < 1 ? 1 : hip - top;
    for (var y = 0; y < size; y++) {
      final s = y >= hip ? 0 : _roundHalfEven(lean * (hip - y) / span);
      for (var x = 0; x < size; x++) {
        final sx = x - s;
        if (sx < 0 || sx >= size) continue;
        final di = (y * size + x) * 4;
        final si = (y * size + sx) * 4;
        out[di] = can[si];
        out[di + 1] = can[si + 1];
        out[di + 2] = can[si + 2];
        out[di + 3] = can[si + 3];
      }
    }
    return out;
  }

  static Uint8List _outlineAndLight(Uint8List src, int outline) {
    final bb = _bbox(src);
    final out = Uint8List.fromList(src);
    if (bb == null) return out;
    final oR = (outline >> 16) & 0xFF;
    final oG = (outline >> 8) & 0xFF;
    final oB = outline & 0xFF;
    final y0 = bb.$2;
    final y1 = bb.$4;
    bool opaque(int x, int y) => src[(y * size + x) * 4 + 3] != 0;
    bool isEdge(int x, int y) {
      if (!opaque(x, y)) return false;
      return (x + 1 >= size || !opaque(x + 1, y)) ||
          (x - 1 < 0 || !opaque(x - 1, y)) ||
          (y + 1 >= size || !opaque(x, y + 1)) ||
          (y - 1 < 0 || !opaque(x, y - 1));
    }

    const n4 = [(1, 0), (-1, 0), (0, 1), (0, -1)];
    final hSpan = (y1 - y0) < 1 ? 1 : (y1 - y0);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final i = (y * size + x) * 4;
        if (src[i + 3] == 0) continue;
        if (isEdge(x, y)) {
          out[i] = oR;
          out[i + 1] = oG;
          out[i + 2] = oB;
          out[i + 3] = 255;
          continue;
        }
        var r = src[i], g = src[i + 1], b = src[i + 2];
        if (r == oR && g == oG && b == oB) {
          var n = 0, sr = 0, sg = 0, sb = 0;
          for (final (dx, dy) in n4) {
            final j = ((y + dy) * size + (x + dx)) * 4;
            if (src[j + 3] == 0) continue;
            if (src[j] == oR && src[j + 1] == oG && src[j + 2] == oB) continue;
            n++;
            sr += src[j];
            sg += src[j + 1];
            sb += src[j + 2];
          }
          if (n >= 2) {
            final ar = sr ~/ n, ag = sg ~/ n, ab = sb ~/ n;
            r = (ar * 0.45 + 32 * 0.55).toInt();
            g = (ag * 0.45 + 22 * 0.55).toInt();
            b = (ab * 0.45 + 18 * 0.55).toInt();
          }
        }
        final rim = (y > 0 && isEdge(x, y - 1)) ||
            (x > 0 && isEdge(x - 1, y) && y < y0 + (y1 - y0) * 0.6);
        if (rim) {
          const k = 0.22;
          r = (r + (222 - r) * k).toInt();
          g = (g + (185 - g) * k).toInt();
          b = (b + (142 - b) * k).toInt();
        }
        final t = (y - y0) / hSpan;
        if (t > 0.55) {
          final k = (t - 0.55) * 0.25;
          r = (r + (32 - r) * k).toInt();
          g = (g + (22 - g) * k).toInt();
          b = (b + (18 - b) * k).toInt();
        }
        out[i] = r;
        out[i + 1] = g;
        out[i + 2] = b;
        out[i + 3] = 255;
      }
    }
    return out;
  }

  static void _quantize(Uint8List im, List<int> palette, Map<int, int> cache) {
    for (var i = 0; i < im.length; i += 4) {
      if (im[i + 3] == 0) continue;
      final c = (im[i] << 16) | (im[i + 1] << 8) | im[i + 2];
      final q = cache[c] ??= _nearest(im[i], im[i + 1], im[i + 2], palette);
      im[i] = (q >> 16) & 0xFF;
      im[i + 1] = (q >> 8) & 0xFF;
      im[i + 2] = q & 0xFF;
      im[i + 3] = 255;
    }
  }

  static int _nearest(int r, int g, int b, List<int> palette) {
    var best = palette.first;
    var bestD = -1;
    for (final q in palette) {
      final dr = ((q >> 16) & 0xFF) - r;
      final dg = ((q >> 8) & 0xFF) - g;
      final db = (q & 0xFF) - b;
      final d = 2 * dr * dr + 4 * dg * dg + 3 * db * db;
      if (bestD < 0 || d < bestD) {
        bestD = d;
        best = q;
      }
    }
    return best;
  }

  static Uint8List _shift(Uint8List can, int dx, int dy) {
    final out = Uint8List(can.length);
    for (var y = 0; y < size; y++) {
      final ty = y + dy;
      if (ty < 0 || ty >= size) continue;
      for (var x = 0; x < size; x++) {
        final tx = x + dx;
        if (tx < 0 || tx >= size) continue;
        final si = (y * size + x) * 4;
        if (can[si + 3] == 0) continue;
        final di = (ty * size + tx) * 4;
        out[di] = can[si];
        out[di + 1] = can[si + 1];
        out[di + 2] = can[si + 2];
        out[di + 3] = can[si + 3];
      }
    }
    return out;
  }

  static void _flash(Uint8List can) {
    for (var i = 0; i < can.length; i += 4) {
      if (can[i + 3] == 0) continue;
      can[i] = (can[i] + 150).clamp(0, 255);
      can[i + 1] = (can[i + 1] + 140).clamp(0, 255);
      can[i + 2] = (can[i + 2] + 130).clamp(0, 255);
      can[i + 3] = 255;
    }
  }

  /// PIL's DIV255 rounding.
  static int _div255(int v) {
    final t = v + 128;
    return ((t >> 8) + t) >> 8;
  }

  /// Afterimage: a 35 % alpha copy offset by [offset] under the figure.
  static Uint8List _ghost(Uint8List can, int offset) {
    final out = Uint8List(can.length);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final si = (y * size + x) * 4;
        final a0 = can[si + 3];
        if (a0 == 0) continue;
        final tx = x + offset;
        if (tx < 0 || tx >= size) continue;
        final m = (a0 * 0.35 + 0.5).toInt();
        if (m == 0) continue;
        final di = (y * size + tx) * 4;
        // paste(g, mask=g) onto transparent: every channel × m / 255.
        out[di] = _div255(can[si] * m);
        out[di + 1] = _div255(can[si + 1] * m);
        out[di + 2] = _div255(can[si + 2] * m);
        out[di + 3] = _div255(m * m);
      }
    }
    for (var i = 0; i < can.length; i += 4) {
      if (can[i + 3] == 0) continue;
      out[i] = can[i];
      out[i + 1] = can[i + 1];
      out[i + 2] = can[i + 2];
      out[i + 3] = can[i + 3];
    }
    return out;
  }

  static void _spark(Uint8List can, int sx, int sy) {
    void put(int x, int y, int r, int g, int b) {
      if (x < 0 || y < 0 || x >= size || y >= size) return;
      final i = (y * size + x) * 4;
      can[i] = r;
      can[i + 1] = g;
      can[i + 2] = b;
      can[i + 3] = 255;
    }

    for (var d = -4; d <= 4; d++) {
      put(sx + d, sy, 255, 240, 200);
      put(sx, sy + d, 255, 240, 200);
    }
    for (var d = -3; d <= 3; d++) {
      put(sx + d, sy + d, 255, 240, 200);
      put(sx + d, sy - d, 255, 240, 200);
    }
    put(sx, sy, 255, 255, 255);
  }
}
