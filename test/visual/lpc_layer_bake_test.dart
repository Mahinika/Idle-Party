import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/visual/body_family.dart';
import 'package:idle_party/visual/lpc/lpc_layer_bake.dart';
import 'package:idle_party/visual/lpc/lpc_layer_manifest.dart';

const _fixtures = 'test/visual/fixtures/lpc_layers';

Future<Uint8List> _rgba(String path) async {
  final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
  final frame = await codec.getNextFrame();
  codec.dispose();
  final data = await frame.image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  frame.image.dispose();
  return data!.buffer.asUint8List();
}

/// Differences in visible pixels (rgb ignored where both are transparent).
///
/// [b] comes from the engine's PNG decoder, which reads premultiplied
/// pixels back; for the afterimage's 12 % alpha pixels that loses rgb, so
/// those compare on alpha only.
int _diff(Uint8List a, Uint8List b) {
  var n = 0;
  for (var i = 0; i < a.length; i += 4) {
    if (a[i + 3] == 0 && b[i + 3] == 0) continue;
    if (a[i + 3] == b[i + 3] && a[i + 3] < 255) continue;
    if (a[i] != b[i] ||
        a[i + 1] != b[i + 1] ||
        a[i + 2] != b[i + 2] ||
        a[i + 3] != b[i + 3]) {
      n++;
    }
  }
  return n;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LpcLayerManifest manifest;
  setUpAll(() {
    manifest = LpcLayerManifest.parse(
      File(LpcLayerManifest.assetPathFor(BodyFamily.warrior))
          .readAsStringSync(),
    );
  });

  test('manifest lists the warrior clip set', () {
    expect(manifest.cell, 128);
    expect(manifest.frameCount, 53);
    expect(manifest.stems['idle'], hasLength(2));
    expect(manifest.stems['attack'], hasLength(6));
    expect(manifest.stems['block_unarmed'], hasLength(5));
    for (final p in manifest.parts) {
      expect(p.present, hasLength(manifest.frameCount), reason: p.id);
      expect(
        File(LpcLayerManifest.pathIn(BodyFamily.warrior, p)).existsSync(),
        isTrue,
        reason: p.file,
      );
    }
  });

  test('Dart bake matches the Python reference pixel for pixel', () async {
    final looks = (jsonDecode(File('$_fixtures/looks.json').readAsStringSync())
            as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, (v as List).cast<String>()));
    final pixels = <String, Uint8List>{};
    var checked = 0;
    var failures = 0;
    for (final file in Directory(_fixtures).listSync().whereType<File>()) {
      final name = file.uri.pathSegments.last;
      if (!name.endsWith('.png')) continue;
      final bits = name.replaceAll('.png', '').split('_');
      final look = bits.first;
      final fi = int.parse(bits.last);
      final parts = <LpcPartPixels>[];
      for (final p in manifest.partsFor(looks[look]!)) {
        pixels[p.id] ??=
            await _rgba(LpcLayerManifest.pathIn(BodyFamily.warrior, p));
        parts.add(LpcPartPixels(p, pixels[p.id]!));
      }
      final job = LpcBakeJob(
        frames: manifest.frames,
        palette: manifest.palette,
        outline: manifest.outline,
        parts: parts,
      );
      final got = LpcLayerBake.bakeFrame(job, fi);
      final want = await _rgba(file.path);
      final d = _diff(got, want);
      if (d != 0) debugPrint("DIFF $name $d");
      if (d != 0) failures++;
      checked++;
    }
    expect(failures, 0);
    expect(checked, 18);
  });
}
