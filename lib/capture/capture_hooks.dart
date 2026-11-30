// Deprecated: use [capture_registry.dart]. Kept so older docs/commands still compile.
import 'capture_registry.dart' show registerCaptureModule;

export 'capture_registry.dart' show registerCaptureModule;

@Deprecated('Use registerCaptureModule')
void installCaptureHooks() => registerCaptureModule();