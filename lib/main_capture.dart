import 'capture/capture_hooks.dart';
import 'main.dart' as app;

/// Android `capture` flavor entry. Play/release builds use [main.dart] only.
Future<void> main() async {
  installCaptureHooks();
  await app.main();
}