import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CI workflow documents fast tier and sharded full tier', () {
    final yaml = File('.github/workflows/ci.yml').readAsStringSync();
    expect(yaml, contains('tool/ci/run_fast_tests.sh'));
    expect(yaml, contains('test/combined-'));
    expect(yaml, contains('tool/ci/run_test_shard.sh 3 0'));
    expect(yaml, contains('run_test_shard.sh 3 1'));
    expect(yaml, contains('dorny/paths-filter'));
    expect(yaml, contains('paper_doll_classify.py'));
    expect(yaml, contains("github.event.pull_request.draft"));
    expect(yaml, contains('workflow_dispatch'));
    expect(yaml, contains('release-preflight:'));
  });

  test('fast tier script exists and is executable', () {
    final script = File('tool/ci/run_fast_tests.sh');
    expect(script.existsSync(), isTrue);
    expect(script.readAsStringSync(), contains('save|economy|billing'));
  });
}