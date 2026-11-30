import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// Render-only checks for the innkeeper-style warrior prototype.
///
/// These assets are not hooked into the live HeroRigPainter. The test
/// just confirms the authored 96×112 cells, the ink outline, and the
/// idle gear layers are present and the right size so CI stays green
/// if a cell is dropped or resized by accident.
void main() {
  const cellW = 96;
  const cellH = 112;
  const root = 'assets/custom/hero_proto/warrior';

  const frames = <String>[
    'frames/m_idle_none.png',
    'frames/m_idle_low.png',
    'frames/m_idle_high.png',
    'frames/m_attack_high.png',
    'frames/m_block_high.png',
    'frames/m_hit_high.png',
    'frames/f_idle_none.png',
    'frames/f_idle_high.png',
    'body/m_idle.png',
    'body/f_idle.png',
  ];

  const layerSets = <String, List<String>>{
    'layers/m_idle_low': <String>[
      'body',
      'helm',
      'chest',
      'shoulders',
      'weapon',
      'shield',
    ],
    'layers/m_idle_high': <String>[
      'body',
      'cloak',
      'helm',
      'chest',
      'shoulders',
      'weapon',
      'shield',
    ],
    'layers/f_idle_high': <String>[
      'body',
      'cloak',
      'helm',
      'chest',
      'shoulders',
      'weapon',
      'shield',
    ],
  };

  Future<ui.Image> decode(String rel) async {
    final file = File('$root/$rel');
    expect(file.existsSync(), isTrue, reason: rel);
    final codec = await ui.instantiateImageCodec(file.readAsBytesSync());
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  Future<bool> hasInk(ui.Image image) async {
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    expect(data, isNotNull);
    final bytes = data!.buffer.asUint8List();
    for (var i = 0; i < bytes.length; i += 4) {
      if (bytes[i + 3] < 128) {
        continue;
      }
      final r = bytes[i], g = bytes[i + 1], b = bytes[i + 2];
      if (r == 32 && g == 22 && b == 18) {
        return true;
      }
    }
    return false;
  }

  test('authored warrior proto cells are 96×112 with ink', () async {
    for (final rel in frames) {
      final image = await decode(rel);
      expect(image.width, cellW, reason: rel);
      expect(image.height, cellH, reason: rel);
      expect(
        await hasInk(image),
        isTrue,
        reason: '$rel missing ink (32,22,18)',
      );
    }
  });

  test('idle gear layer sets are 96×112 and present', () async {
    for (final entry in layerSets.entries) {
      for (final name in entry.value) {
        final rel = '${entry.key}/$name.png';
        final image = await decode(rel);
        expect(image.width, cellW, reason: rel);
        expect(image.height, cellH, reason: rel);
      }
    }
  });

  test('high-gear layer stack covers the dressed frame', () async {
    // Exclusive cuts: every opaque pixel of the authored frame is in
    // exactly one layer, so a union of alpha should match the frame.
    final frame = await decode('frames/m_idle_high.png');
    final layers = <ui.Image>[];
    for (final name in layerSets['layers/m_idle_high']!) {
      layers.add(await decode('layers/m_idle_high/$name.png'));
    }
    final frameData = await frame.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    final layerData = <ByteData>[];
    for (final layer in layers) {
      layerData.add(
        (await layer.toByteData(format: ui.ImageByteFormat.rawRgba))!,
      );
    }
    final fb = frameData!.buffer.asUint8List();
    var covered = 0;
    var opaque = 0;
    var overlap = 0;
    final n = cellW * cellH;
    for (var i = 0; i < n; i++) {
      final o = i * 4;
      final frameOpaque = fb[o + 3] >= 128;
      var hits = 0;
      for (final ld in layerData) {
        if (ld.buffer.asUint8List()[o + 3] >= 128) {
          hits++;
        }
      }
      if (frameOpaque) {
        opaque++;
        if (hits >= 1) {
          covered++;
        }
      }
      if (hits > 1) {
        overlap++;
      }
    }
    expect(overlap, 0, reason: 'layers should be exclusive');
    expect(
      covered / opaque,
      greaterThan(0.99),
      reason: 'layers should rebuild the frame',
    );
  });
}
