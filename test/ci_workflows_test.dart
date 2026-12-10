import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('test APK prerelease workflow ships arm64 and x86_64', () {
    final yaml = File('.github/workflows/test-apk-prerelease.yml')
        .readAsStringSync();
    expect(yaml, contains('name: Test APK prerelease'));
    expect(yaml, contains('android-arm64,android-x64'));
    expect(yaml, contains('--split-per-abi'));
    expect(yaml, contains('idle-party-test-arm64.apk'));
    expect(yaml, contains('idle-party-test-x86_64.apk'));
    expect(yaml, contains('patch_android_test_apk.py'));
    expect(yaml, contains('ensure_google_services_test_apk.py'));
  });

  test('test APK workflow validates Firebase config for .test package', () {
    final yaml = File('.github/workflows/test-apk-prerelease.yml')
        .readAsStringSync();
    expect(yaml, contains('ensure_google_services_test_apk.py'));
    expect(yaml, contains('firebase_sync_test_apk_config.sh'));
  });

  test('Android Gradle applies Firebase for Play and test package ids', () {
    final gradle =
        File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('com.google.gms.google-services'));
    expect(gradle, isNot(contains('!idleTestPackage')));
  });

  test('Flutter 3.47.9 is read from .flutter-version', () {
    final pin = File('.flutter-version').readAsStringSync().trim();
    expect(pin, '3.47.9');
    final install = File('tool/ci/install_flutter_pinned.sh').readAsStringSync();
    expect(install, contains('.flutter-version'));
    expect(install, isNot(contains('flutter-version:')));
    const workflows = <String>[
      '.github/workflows/ci.yml',
      '.github/workflows/build-apk.yml',
      '.github/workflows/sim-nightly.yml',
      '.github/workflows/test-apk-prerelease.yml',
      '.github/workflows/emulator-smoke.yml',
    ];
    for (final path in workflows) {
      final yaml = File(path).readAsStringSync();
      expect(yaml, contains('.flutter-version'), reason: path);
      expect(yaml, contains('steps.flutter-pin.outputs.version'), reason: path);
      expect(yaml, isNot(contains("flutter-version: '3.47.9'")), reason: path);
    }
    final ci = File('.github/workflows/ci.yml').readAsStringSync();
    expect(
      ci,
      contains("cancel-in-progress: \${{ github.event_name == 'pull_request' }}"),
    );
    expect(ci, contains('install_android_sdk_ci.sh'));
    expect(ci, contains('timeout-minutes: 45'));
    expect(ci, contains('timeout-minutes: 40'));
    expect(ci, contains('timeout-minutes: 10'));
    final stale = File('.github/workflows/stale-prs.yml').readAsStringSync();
    expect(stale, contains('days-before-pr-close: 7'));
    expect(stale, isNot(contains('days-before-pr-close: 0')));
  });

  test('release Play workflow stays a default APK plus AAB', () {
    final yaml = File('.github/workflows/build-apk.yml')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    expect(yaml, contains("flutter build appbundle --release"));
    expect(yaml, contains("tags:\n      - 'v*'"));
    expect(yaml, isNot(contains('android-x64')));
    expect(yaml, isNot(contains('split-per-abi')));
  });
}
