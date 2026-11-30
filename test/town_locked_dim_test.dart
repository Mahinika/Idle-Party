import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/ui/shell/home/town_viewport.dart';

/// Locked town art must dim only the art's own pixels. A blend-mode
/// colour filter painted flat #B3A69C on clear pixels and flooded the
/// whole town and HUD (fresh saves: INN is locked until the first ascend).
void main() {
  test('locked dim matrix keeps alpha', () {
    // ColorFilter.matrix row 4 must be exactly (0, 0, 0, 1, 0).
    expect(townLockedDimFilter.toString(), contains('0.0, 0.0, 0.0, 1.0, 0.0'));
  });

  testWidgets('clear pixels around locked art stay clear', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RepaintBoundary(
            key: key,
            child: SizedBox(
              width: 40,
              height: 40,
              child: townLockedDim(
                const Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: ColoredBox(color: Color(0xFFD04020)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final rb = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final px = await tester.runAsync(() async {
      final img = await rb.toImage();
      final d = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      return (d, img.width);
    });
    final (ByteData d, int w) = px!;
    List<int> at(int x, int y) {
      final i = (y * w + x) * 4;
      return [
        d.getUint8(i),
        d.getUint8(i + 1),
        d.getUint8(i + 2),
        d.getUint8(i + 3),
      ];
    }

    // Corners and edges are outside the art: fully transparent, no beige.
    for (final p in const [
      (0, 0),
      (39, 0),
      (0, 39),
      (39, 39),
      (20, 2),
      (2, 20),
    ]) {
      expect(at(p.$1, p.$2), [0, 0, 0, 0], reason: 'pixel $p');
    }
    // 1.16: the art keeps its own colour (red stays red), is lightly dimmed,
    // and stays opaque. The lock badge marks it locked, not a grey ghost.
    final c = at(20, 20);
    expect(c[0], greaterThan(c[1] + 60), reason: 'hue kept: $c');
    expect(c[1], greaterThan(c[2] - 4), reason: 'hue kept: $c');
    expect(c[0], inInclusiveRange(130, 190), reason: 'lightly dimmed: $c');
    expect(c[3], 255);
  });
}
