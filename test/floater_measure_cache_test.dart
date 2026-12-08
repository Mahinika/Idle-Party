import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:idle_party/ui/floater_paint.dart';
import 'package:idle_party/ui/game_theme.dart';

/// What `_pixelLineWidth` measured before the cache: a fresh painter.
double _freshWidth(String text, double size) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: GameTheme.pixelCached(size: size, color: const Color(0xFFFFFFFF)),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await GameTheme.loadGlyphFallback();
    await GoogleFonts.pendingFonts([GoogleFonts.pressStart2p(fontSize: 12)]);
  });

  setUp(FloaterMeasureCache.clear);

  const texts = ['ENRAGE', 'CRIT 42', 'Running low!', '-1,234', 'Back!', ''];
  const sizes = [9.0, 10.8, 12.0, 13.37];

  test('cached widths equal a fresh measure, first and second time', () {
    for (final text in texts) {
      for (final size in sizes) {
        final fresh = _freshWidth(text, size);
        expect(FloaterMeasureCache.width(text, size), fresh, reason: text);
        expect(FloaterMeasureCache.width(text, size), fresh, reason: text);
      }
    }
  });

  test('width cache stays bounded', () {
    for (var i = 0; i < FloaterMeasureCache.widthCap + 50; i++) {
      FloaterMeasureCache.width('$i', 9);
    }
    expect(FloaterMeasureCache.widthLength, FloaterMeasureCache.widthCap);
    // An evicted key measures again to the same answer.
    expect(FloaterMeasureCache.width('0', 9), _freshWidth('0', 9));
  });

  test('gutter lane label is the same from a cold and a warm cache', () {
    const shouts = [
      'ENRAGE',
      'CRIT 42',
      'Running low!',
      'Stay off my backline!',
      'ENRAGE x3',
      'DODGE',
      '',
    ];
    for (final maxWidth in [40.0, 64.0, 120.0]) {
      for (final shout in shouts) {
        FloaterMeasureCache.clear();
        final cold = resolveGutterLaneLabel(
          text: shout,
          preferred: 10.8,
          maxWidth: maxWidth,
        );
        final warm = resolveGutterLaneLabel(
          text: shout,
          preferred: 10.8,
          maxWidth: maxWidth,
        );
        expect(warm, cold, reason: '$shout @ $maxWidth');
        expect(
          gutterLabelFontSize(text: shout, preferred: 10.8, maxWidth: maxWidth),
          gutterLabelFontSize(text: shout, preferred: 10.8, maxWidth: maxWidth),
        );
      }
    }
    expect(
      FloaterMeasureCache.laneLength,
      lessThanOrEqualTo(FloaterMeasureCache.laneCap),
    );
  });

  test('gutter font size uses the same width as a fresh measure', () {
    const text = 'Stay off my backline!';
    const preferred = 10.8;
    const maxWidth = 64.0;
    final full = _freshWidth(text, preferred);
    final expected = full <= maxWidth + 0.5
        ? preferred
        : (preferred * maxWidth / full * 0.96 >= GameTheme.hudPixel
              ? preferred * maxWidth / full * 0.96
              : GameTheme.hudPixel);
    expect(
      gutterLabelFontSize(
        text: text,
        preferred: preferred,
        maxWidth: maxWidth,
      ),
      expected,
    );
  });
}
