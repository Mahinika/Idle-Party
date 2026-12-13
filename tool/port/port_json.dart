import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Shared JSON helpers for the Godot port artifacts (balance export and
/// golden traces).
///
/// Every file is written with sorted keys and two-space indent so a diff
/// between two runs, or between Dart and Godot, shows only real changes.
/// Doubles keep Dart's shortest round-trip text; ints stay ints.

/// Bump when the shape of any port artifact changes.
const int portFormatVersion = 1;

/// Output root. Override with `--dart-define=PORT_OUT=some/dir`.
const String portOutRoot =
    String.fromEnvironment('PORT_OUT', defaultValue: 'build/port');

/// Recursively sort map keys so encoding is stable.
Object? sortedJson(Object? value) {
  if (value is Map) {
    final entries = [
      for (final e in value.entries) MapEntry(e.key.toString(), e.value),
    ]..sort((a, b) => a.key.compareTo(b.key));
    return <String, Object?>{
      for (final e in entries) e.key: sortedJson(e.value),
    };
  }
  if (value is Iterable) {
    return [for (final v in value) sortedJson(v)];
  }
  if (value is double) {
    // JSON has no NaN / Infinity. Keep them visible instead of crashing.
    if (value.isNaN) return 'NaN';
    if (value.isInfinite) return value > 0 ? 'Infinity' : '-Infinity';
  }
  return value;
}

String encodePortJson(Object? value) =>
    const JsonEncoder.withIndent('  ').convert(sortedJson(value));

File writePortJson(String relativePath, Object? value) {
  final file = File('$portOutRoot/$relativePath');
  file.parent.createSync(recursive: true);
  file.writeAsStringSync('${encodePortJson(value)}\n');
  return file;
}

/// Calls [f] and returns its result, or `{"error": "<Type>"}` when it throws.
///
/// Godot must throw (or report an error) for the same inputs, so the error
/// is part of the record instead of stopping the export.
Object? sample(Object? Function() f) {
  try {
    return f();
  } catch (e) {
    return <String, Object?>{'error': e.runtimeType.toString()};
  }
}

/// Wraps a [Random] and counts draws, so a trace can show how many random
/// numbers each combat step consumed. A different count on the Godot side
/// means the call order differs, even when the values still look right.
class CountingRandom implements Random {
  CountingRandom(this.inner);

  final Random inner;
  int draws = 0;

  @override
  bool nextBool() {
    draws++;
    return inner.nextBool();
  }

  @override
  double nextDouble() {
    draws++;
    return inner.nextDouble();
  }

  @override
  int nextInt(int max) {
    draws++;
    return inner.nextInt(max);
  }
}
