import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// Render-only checks for the innkeeper-style warrior prototype.
///
/// The 96×112 proto cells, layers, and anchors are still not hooked into
/// the live HeroRigPainter. Live warriors use a separate 96×168 baked
/// sheet set. This test keeps checking the 96×112 authored cells, the
/// ink outline, the additive gear layers, sword/shield sides, and the
/// per-frame anchor table.
void main() {
  const cellW = 96;
  const cellH = 112;
  const root = 'assets/custom/hero_proto/warrior';

  const bodyFrames = <String>[
    'body/m_idle.png',
    'body/m_walk_0.png',
    'body/m_walk_1.png',
    'body/m_walk_2.png',
    'body/m_walk_3.png',
    'body/m_attack.png',
    'body/m_block.png',
    'body/m_dodge.png',
    'body/m_parry.png',
    'body/m_hit.png',
    'body/m_death.png',
    'body/m_victory.png',
    'body/f_idle.png',
  ];

  const previewFrames = <String>[
    'frames/m_idle_none.png',
    'frames/m_idle_low.png',
    'frames/m_idle_high.png',
    'frames/m_walk_0_low.png',
    'frames/m_walk_0_high.png',
    'frames/m_attack_low.png',
    'frames/m_attack_high.png',
    'frames/m_block_low.png',
    'frames/m_block_high.png',
    'frames/m_dodge_low.png',
    'frames/m_hit_high.png',
    'frames/m_death_high.png',
    'frames/m_victory_high.png',
    'frames/f_idle_none.png',
    'frames/f_idle_high.png',
  ];

  const additiveLayers = <String, List<String>>{
    'layers/low': <String>['helm', 'chest', 'shoulders', 'weapon', 'shield'],
    'layers/high': <String>[
      'helm',
      'chest',
      'shoulders',
      'cloak',
      'legs',
      'weapon',
      'shield',
    ],
    'layers/pose': <String>[
      'attack_weapon',
      'attack_shield',
      'block_weapon',
      'block_shield',
      'attack_weapon_high',
      'attack_shield_high',
      'block_weapon_high',
      'block_shield_high',
    ],
  };

  const anchorFrames = <String>[
    'idle',
    'walk_0',
    'walk_1',
    'walk_2',
    'walk_3',
    'attack',
    'block',
    'dodge',
    'parry',
    'hit',
    'death',
    'victory',
  ];

  Future<ui.Image> decode(String rel) async {
    final file = File('$root/$rel');
    expect(file.existsSync(), isTrue, reason: rel);
    final codec = await ui.instantiateImageCodec(file.readAsBytesSync());
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  Future<ByteData> rgba(ui.Image image) async {
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    expect(data, isNotNull);
    return data!;
  }

  Future<bool> hasInk(ui.Image image) async {
    final bytes = (await rgba(image)).buffer.asUint8List();
    for (var i = 0; i < bytes.length; i += 4) {
      if (bytes[i + 3] < 128) {
        continue;
      }
      if (bytes[i] == 32 && bytes[i + 1] == 22 && bytes[i + 2] == 18) {
        return true;
      }
    }
    return false;
  }

  Future<({int cx, int count})> opaqueCentroidX(ui.Image image) async {
    final bytes = (await rgba(image)).buffer.asUint8List();
    var sx = 0;
    var n = 0;
    for (var y = 0; y < cellH; y++) {
      for (var x = 0; x < cellW; x++) {
        final o = (y * cellW + x) * 4;
        if (bytes[o + 3] >= 128) {
          sx += x;
          n++;
        }
      }
    }
    expect(n, greaterThan(0), reason: 'layer should not be empty');
    return (cx: sx ~/ n, count: n);
  }

  test('authored warrior proto cells are 96×112 with ink', () async {
    for (final rel in [...bodyFrames, ...previewFrames]) {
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

  test('shared body is the canonical idle undertunic', () async {
    // body/m_idle.png and frames/m_idle_none.png must be the same cell.
    final a = (await rgba(
      await decode('body/m_idle.png'),
    )).buffer.asUint8List();
    final b = (await rgba(
      await decode('frames/m_idle_none.png'),
    )).buffer.asUint8List();
    expect(a, equals(b));
  });

  test('additive gear layers are 96×112 and present', () async {
    for (final entry in additiveLayers.entries) {
      for (final name in entry.value) {
        final rel = '${entry.key}/$name.png';
        final image = await decode(rel);
        expect(image.width, cellW, reason: rel);
        expect(image.height, cellH, reason: rel);
      }
    }
    // Female idle layers from the first proto are still shipped.
    for (final name in <String>[
      'body',
      'cloak',
      'helm',
      'chest',
      'shoulders',
      'weapon',
      'shield',
    ]) {
      final rel = 'layers/f_idle_high/$name.png';
      final image = await decode(rel);
      expect(image.width, cellW, reason: rel);
      expect(image.height, cellH, reason: rel);
    }
  });

  test('sword stays on the right and shield on the left', () async {
    for (final rel in <String>[
      'layers/low/weapon.png',
      'layers/high/weapon.png',
      'layers/pose/attack_weapon.png',
      'layers/pose/block_weapon.png',
    ]) {
      final c = await opaqueCentroidX(await decode(rel));
      expect(c.cx, greaterThan(48), reason: '$rel centroid x=${c.cx}');
    }
    for (final rel in <String>[
      'layers/low/shield.png',
      'layers/high/shield.png',
      'layers/pose/attack_shield.png',
      'layers/pose/block_shield.png',
    ]) {
      final c = await opaqueCentroidX(await decode(rel));
      expect(c.cx, lessThan(48), reason: '$rel centroid x=${c.cx}');
    }
  });

  test('shared body has no leftover enamel or plate field', () async {
    // The undertunic must not carry high-tier enamel (the blue kite field)
    // or a closed gold-brow helm. A few warm greys in the belt are fine.
    final bytes = (await rgba(
      await decode('body/m_idle.png'),
    )).buffer.asUint8List();
    var enamel = 0;
    for (var i = 0; i < bytes.length; i += 4) {
      if (bytes[i + 3] < 128) {
        continue;
      }
      final r = bytes[i], g = bytes[i + 1], b = bytes[i + 2];
      // Enamel blue used on the high kite: clearly cooler than the undertunic.
      if (b > r + 8 && b > g && b >= 48) {
        enamel++;
      }
    }
    expect(enamel, 0, reason: 'undertunic should not contain shield enamel');
  });

  test('anchor table maps every authored pose', () async {
    final file = File('$root/anchors.json');
    expect(file.existsSync(), isTrue);
    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(json['cell'], equals(<int>[cellW, cellH]));
    expect((json['sides'] as Map)['shield'], 'left');
    expect((json['sides'] as Map)['weapon'], 'right');
    final frames = json['frames'] as Map<String, dynamic>;
    for (final name in anchorFrames) {
      expect(frames.containsKey(name), isTrue, reason: name);
      final anchors = frames[name] as Map<String, dynamic>;
      for (final key in <String>['head', 'torso', 'main_hand', 'off_hand']) {
        final pt = (anchors[key] as List).cast<int>();
        expect(pt, hasLength(2), reason: '$name $key');
        expect(pt[0], inInclusiveRange(0, cellW - 1), reason: '$name $key x');
        expect(pt[1], inInclusiveRange(0, cellH - 1), reason: '$name $key y');
      }
      // Main hand is on the viewer's right of the off hand in this facing.
      final main = (anchors['main_hand'] as List).cast<int>();
      final off = (anchors['off_hand'] as List).cast<int>();
      expect(
        main[0],
        greaterThan(off[0]),
        reason: '$name main_hand should be to the right of off_hand',
      );
    }
  });
}
