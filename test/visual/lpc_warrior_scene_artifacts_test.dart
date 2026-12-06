@Tags(['artifact'])
import 'package:flutter_test/flutter_test.dart';

import 'lpc_warrior_sync_artifacts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {});

  test('LPC fight/hub artifacts + pixel-diff (sync)', () async {
    await generateLpcArtifactsAndVerify();
  });
}