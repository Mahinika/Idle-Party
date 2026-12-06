import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Play upload workflow is dispatch-only with upload/promote/set_fraction', () {
    final play = File('.github/workflows/play-upload.yml').readAsStringSync();
    expect(play, contains('workflow_dispatch'));
    expect(play, isNot(contains('push:')));
    expect(play, contains('PLAY_SERVICE_ACCOUNT_JSON'));
    expect(play, contains('upload'));
    expect(play, contains('promote'));
    expect(play, contains('set_fraction'));
    expect(play, contains('tool/play_upload.py'));
    expect(play, contains('user_fraction'));
    expect(play, contains('internal'));
    expect(play, contains('production'));
    expect(play, isNot(contains('upload-google-play')));
  });

  test('build-apk attaches release report on tag builds', () {
    final yaml = File('.github/workflows/build-apk.yml').readAsStringSync();
    expect(yaml, contains('tool/release_report.py'));
    expect(yaml, contains('release-report.md'));
    expect(yaml, contains("tags:\n      - 'v*'"));
  });

  test('release scripts and docs exist', () {
    expect(File('scripts/release_preflight').existsSync(), isTrue);
    expect(File('tool/play_upload.py').existsSync(), isTrue);
    expect(File('tool/aab_info.py').existsSync(), isTrue);
    expect(File('tool/release_report.py').existsSync(), isTrue);
    expect(File('docs/RELEASE.md').existsSync(), isTrue);
    final release = File('docs/RELEASE.md').readAsStringSync();
    expect(release, contains('RELEASE_1.15.0_CHECKLIST.md'));
    expect(release, contains('debug symbols'));
    expect(release, contains('Firebase App Distribution'));
    expect(release, contains('scripts/release_preflight'));
  });

  test('release_preflight script mentions core checks', () {
    final sh = File('scripts/release_preflight').readAsStringSync();
    expect(sh, contains('CHANGELOG.md'));
    expect(sh, contains('whatsnew-en-US'));
    expect(sh, contains('currentVersion'));
    expect(sh, contains('Idle Party'));
  });
}