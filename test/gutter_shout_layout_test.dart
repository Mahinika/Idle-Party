import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:idle_party/spatial/combat_floater_layout.dart';
import 'package:idle_party/ui/floater_label_cache.dart';
import 'package:idle_party/ui/floater_paint.dart';
import 'package:idle_party/ui/game_theme.dart';

/// Right gutter on a ~412 dp fight after scrum + WATCH reserve.
const _narrowLanePx = 64.0;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await GameTheme.loadGlyphFallback();
    await GoogleFonts.pendingFonts([
      GoogleFonts.pressStart2p(fontSize: 12),
    ]);
  });

  setUp(FloaterLabelCache.reset);
  tearDown(FloaterLabelCache.reset);

  test('resolveGutterLaneLabel keeps shouts on whole words in a narrow lane', () {
    const preferred = 10.8;
    final shouts = [
      'ENRAGE',
      'CRIT 42',
      'Running low!',
      'Stay off my backline!',
      'DODGE',
    ];
    for (final shout in shouts) {
      final resolved = resolveGutterLaneLabel(
        text: shout,
        preferred: preferred,
        maxWidth: _narrowLanePx,
      );
      FloaterLabelCache.beginFrame();
      final pair = FloaterLabelCache.pair(
        text: resolved.text,
        size: resolved.size,
        color: const Color(0xFFFFFFFF),
        outline: const Color(0xFF000000),
        maxWidth: resolved.layoutMaxWidth,
        maxLines: resolved.maxLines,
        ellipsize: resolved.ellipsize,
      );
      final lines = pair.fill.computeLineMetrics();
      expect(lines.length, lessThanOrEqualTo(resolved.maxLines), reason: shout);
      expect(pair.fill.didExceedMaxLines, isFalse, reason: shout);
      expect(resolved.text, isNot(contains('…')), reason: shout);
      _expectNoMidWordBreak(resolved.text, pair.fill);
      FloaterLabelCache.endFrame();
    }
  });

  test('merged ability shouts keep whole words on two lines when needed', () {
    final resolved = resolveGutterLaneLabel(
      text: 'ENRAGE x3',
      preferred: 10.8,
      maxWidth: _narrowLanePx,
    );
    expect(resolved.text, 'ENRAGE x3');
    expect(resolved.maxLines, lessThanOrEqualTo(2));
    FloaterLabelCache.beginFrame();
    final pair = FloaterLabelCache.pair(
      text: resolved.text,
      size: resolved.size,
      color: const Color(0xFFFFFFFF),
      outline: const Color(0xFF000000),
      maxWidth: resolved.layoutMaxWidth,
      maxLines: resolved.maxLines,
      ellipsize: resolved.ellipsize,
    );
    expect(pair.fill.text!.toPlainText(), isNot(contains('…')));
    _expectNoMidWordBreak(resolved.text, pair.fill);
    FloaterLabelCache.endFrame();
  });

  test('speech barks like There it is render in full', () {
    final resolved = resolveGutterLaneLabel(
      text: 'There it is!',
      preferred: GameTheme.hudPixel,
      maxWidth: _narrowLanePx,
    );
    expect(resolved.text, 'There it is!');
    expect(resolved.ellipsize, isFalse);
    FloaterLabelCache.beginFrame();
    final pair = FloaterLabelCache.pair(
      text: resolved.text,
      size: resolved.size,
      color: const Color(0xFFFFFFFF),
      outline: const Color(0xFF000000),
      maxWidth: resolved.layoutMaxWidth,
      maxLines: resolved.maxLines,
      ellipsize: resolved.ellipsize,
    );
    expect(pair.fill.text!.toPlainText(), isNot(contains('…')));
    _expectNoMidWordBreak(resolved.text, pair.fill);
    expect(pair.fill.didExceedMaxLines, isFalse);
    FloaterLabelCache.endFrame();
  });

  test('loot drop names like Trinket render in full in a narrow gutter lane', () {
    final resolved = resolveGutterLaneLabel(
      text: 'Trinket',
      preferred: GameTheme.hudPixel,
      maxWidth: _narrowLanePx,
    );
    expect(resolved.text, 'Trinket');
    expect(resolved.ellipsize, isFalse);
    FloaterLabelCache.beginFrame();
    final pair = FloaterLabelCache.pair(
      text: resolved.text,
      size: resolved.size,
      color: const Color(0xFFFFFFFF),
      outline: const Color(0xFF000000),
      maxWidth: resolved.layoutMaxWidth,
      maxLines: resolved.maxLines,
      ellipsize: resolved.ellipsize,
    );
    expect(pair.fill.text!.toPlainText(), 'Trinket');
    expect(pair.fill.text!.toPlainText(), isNot(contains('…')));
    expect(pair.fill.didExceedMaxLines, isFalse);
    FloaterLabelCache.endFrame();
  });

  test('compactGutterShout fits Running low in one line at hud size', () {
    final short = CombatFloaterLayout.compactGutterShout('Running low!');
    expect(short, 'Low!');
    final resolved = resolveGutterLaneLabel(
      text: short,
      preferred: GameTheme.hudPixel,
      maxWidth: _narrowLanePx,
    );
    expect(resolved.maxLines, 1);
  });
}

void _expectNoMidWordBreak(String source, TextPainter painter) {
  final plain = painter.text?.toPlainText() ?? source;
  for (final token in source.split(RegExp(r'\s+'))) {
    if (token.length < 4) continue;
    final mid = token.length ~/ 2;
    final broken =
        '${token.substring(0, mid)}\n${token.substring(mid)}';
    expect(plain.contains(broken), isFalse, reason: token);
  }
}