import 'capture/capture_registry.dart';
import 'main.dart' as app;

/// Android `capture` flavor / web robot entry. Play prod uses [main.dart] only.
Future<void> main() async {
  registerCaptureModule();
  await app.main();
}