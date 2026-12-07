import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/visual/rig/rig_pixel_cleanup.dart';

// ---------------------------------------------------------------------------
// Oracle: the in-line cleanup HeroRigPainter ran on the UI isolate up to
// b313717, copied verbatim. The background version must match it byte for byte.
// ---------------------------------------------------------------------------

bool _oldCloseCracks(Uint8List bytes, int size) {
  var changed = false;
  for (var pass = 0; pass < 2; pass++) {
    final prior = Uint8List.fromList(bytes);
    var step = false;
    for (var y = 1; y < size - 1; y++) {
      for (var x = 1; x < size - 1; x++) {
        final index = (y * size + x) * 4;
        if (prior[index + 3] > 40) continue;
        final cols = <int>[];
        for (final next in [
          index - 4,
          index + 4,
          index - size * 4,
          index + size * 4,
        ]) {
          if (prior[next + 3] <= 40) continue;
          cols.add(next);
        }
        if (cols.length < 3) continue;
        cols.sort((a, b) {
          final la = prior[a] + prior[a + 1] + prior[a + 2];
          final lb = prior[b] + prior[b + 1] + prior[b + 2];
          return la.compareTo(lb);
        });
        final pick = cols[cols.length ~/ 2];
        bytes[index] = prior[pick];
        bytes[index + 1] = prior[pick + 1];
        bytes[index + 2] = prior[pick + 2];
        bytes[index + 3] = 255;
        step = true;
      }
    }
    if (!step) break;
    changed = true;
  }
  return changed;
}

List<int> _oldSlivers(Uint8List bytes, int size) {
  final count = size * size;
  final on = List<bool>.filled(count, false);
  for (var i = 0; i < count; i++) {
    on[i] = bytes[i * 4 + 3] > 40;
  }
  final seen = List<bool>.filled(count, false);
  final kill = <int>[];
  for (var i = 0; i < count; i++) {
    if (!on[i] || seen[i]) continue;
    final cells = <int>[i];
    seen[i] = true;
    var cursor = 0;
    var minX = size;
    var maxX = 0;
    var minY = size;
    var maxY = 0;
    while (cursor < cells.length) {
      final here = cells[cursor++];
      final x = here % size;
      final y = here ~/ size;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
      for (final next in [here - 1, here + 1, here - size, here + size]) {
        if (next < 0 || next >= count || seen[next] || !on[next]) continue;
        if ((next % size - x).abs() + (next ~/ size - y).abs() != 1) continue;
        seen[next] = true;
        cells.add(next);
      }
    }
    final span = (maxX - minX) < (maxY - minY) ? maxX - minX : maxY - minY;
    if (span <= 4 && cells.length < 40) kill.addAll(cells);
  }
  return kill;
}

/// The old `_strip` body: null when the image was left alone.
Uint8List? _oldStrip(Uint8List bytes, int size) {
  final closed = _oldCloseCracks(bytes, size);
  final kill = _oldSlivers(bytes, size);
  if (!closed && kill.isEmpty) return null;
  for (final index in kill) {
    bytes[index * 4 + 3] = 0;
  }
  return bytes;
}

// ---------------------------------------------------------------------------

/// Random RGBA. [density] is the chance a pixel is solid. Alpha of a clear
/// pixel straddles the 40 threshold so the cut-off is exercised.
Uint8List _noise(int size, int seed, double density) {
  final rnd = math.Random(seed);
  final out = Uint8List(size * size * 4);
  for (var i = 0; i < size * size; i++) {
    final solid = rnd.nextDouble() < density;
    out[i * 4] = rnd.nextInt(256);
    out[i * 4 + 1] = rnd.nextInt(256);
    out[i * 4 + 2] = rnd.nextInt(256);
    out[i * 4 + 3] = solid ? 41 + rnd.nextInt(215) : rnd.nextInt(41);
  }
  return out;
}

/// A plate with cracks, equal-luma neighbors (tie order), border specks, and
/// islands just under and just over the sliver limits.
Uint8List _plate(int size) {
  final out = Uint8List(size * size * 4);
  void put(int x, int y, int r, int g, int b, [int a = 255]) {
    final i = (y * size + x) * 4;
    out[i] = r;
    out[i + 1] = g;
    out[i + 2] = b;
    out[i + 3] = a;
  }

  // Big plate with a one-pixel crack column and a hole.
  for (var y = 20; y < 120; y++) {
    for (var x = 30; x < 110; x++) {
      if (x == 70 && y > 40 && y < 90) continue;
      if (x == 50 && y == 50) continue;
      final r = (x * 7) % 256;
      final g = (y * 3) % 256;
      final b = math.max(0, math.min(255, 300 - r - g));
      put(x, y, r, g, b);
    }
  }
  for (var x = 40; x < 44; x++) {
    put(x, 60, 10, 20, 30);
  }
  // Equal-luma cross around a clear pixel: stable tie order decides the pick.
  put(150, 149, 100, 0, 0);
  put(149, 150, 0, 100, 0);
  put(151, 150, 0, 0, 100);
  put(150, 151, 50, 50, 0);
  // Three equal-luma neighbors.
  put(160, 159, 30, 0, 0);
  put(159, 160, 0, 30, 0);
  put(161, 160, 0, 0, 30);
  // Specks on the edges and corners (wrap-around adjacency).
  put(0, 0, 1, 2, 3);
  put(size - 1, 0, 1, 2, 3);
  put(0, 1, 9, 9, 9);
  put(size - 1, size - 1, 4, 5, 6);
  put(0, size - 1, 4, 5, 6);
  // 39-cell line (span 0 -> killed), 6x6 block (36 cells, span 5 -> kept),
  // 5x5 block (25 cells, span 4 -> killed), 4x10 strip (40 cells -> kept).
  for (var x = 0; x < 39; x++) {
    put(10 + x, 200, 200, 200, 200);
  }
  for (var y = 0; y < 6; y++) {
    for (var x = 0; x < 6; x++) {
      put(180 + x, 180 + y, 60, 70, 80);
    }
  }
  for (var y = 0; y < 5; y++) {
    for (var x = 0; x < 5; x++) {
      put(200 + x, 30 + y, 60, 70, 80);
    }
  }
  for (var y = 0; y < 10; y++) {
    for (var x = 0; x < 4; x++) {
      put(220 + x, 60 + y, 60, 70, 80);
    }
  }
  // Translucent pixels right at the threshold.
  put(130, 130, 255, 255, 255, 40);
  put(131, 130, 255, 255, 255, 41);
  return out;
}

void _expectSame(Uint8List input, int size, String reason) {
  final expected = _oldStrip(Uint8List.fromList(input), size);
  final actual = RigPixelCleanup.clean(
    RigCleanupJob(Uint8List.fromList(input), size),
  );
  expect(actual == null, expected == null, reason: '$reason: changed flag');
  if (expected != null) {
    expect(actual, orderedEquals(expected), reason: reason);
  }
}

void main() {
  test('blank frame is left alone, like the old pass', () {
    final blank = Uint8List(256 * 256 * 4);
    expect(RigPixelCleanup.clean(RigCleanupJob(blank, 256)), isNull);
    _expectSame(blank, 256, 'blank');
  });

  test('solid frame is left alone, like the old pass', () {
    final solid = Uint8List(64 * 64 * 4)..fillRange(0, 64 * 64 * 4, 200);
    _expectSame(solid, 64, 'solid');
  });

  test('synthetic plate matches the old cleanup byte for byte', () {
    final input = _plate(256);
    // The plate exercises both passes: something must change.
    expect(_oldStrip(Uint8List.fromList(input), 256), isNotNull);
    _expectSame(input, 256, 'plate');
  });

  test('random buffers match the old cleanup byte for byte', () {
    for (final density in [0.05, 0.3, 0.55, 0.8, 0.95]) {
      for (var seed = 1; seed <= 3; seed++) {
        _expectSame(_noise(256, seed * 97, density), 256, 'd=$density s=$seed');
      }
    }
  });

  test('small odd sizes match the old cleanup', () {
    for (final size in [3, 5, 17]) {
      _expectSame(_noise(size, size, 0.6), size, 'size $size');
    }
  });

  test('compute entry is the same function', () {
    final input = _plate(256);
    final a = cleanRigPixels(RigCleanupJob(Uint8List.fromList(input), 256));
    final b = RigPixelCleanup.clean(
      RigCleanupJob(Uint8List.fromList(input), 256),
    );
    expect(a, orderedEquals(b!));
  });
}
