@Tags(['artifact'])
import 'package:idle_party/visual/lpc/lpc_layer_cache.dart';
import 'package:flutter_test/flutter_test.dart';

import 'lpc_warrior_sync_artifacts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {});
  // These tests cover the tier composites; the per-slot bake has its own.
  setUp(() => LpcLayerCache.enabled = false);
  tearDown(() => LpcLayerCache.enabled = true);

  test('LPC fight/hub artifacts + pixel-diff (sync)', () async {
    await generateLpcArtifactsAndVerify();
  });
}