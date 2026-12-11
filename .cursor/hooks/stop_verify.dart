/// stop: if *this chat* edited code, run flutter analyze (+ changelog sync,
/// ship smoke, or share-fast when those areas moved).
/// On failure, emit followup_message so the agent fixes without owner typing "fix it".
/// When green, nudge once if files edited in this chat are still uncommitted.
/// Other chats' edits stay on their own list.
import 'dart:convert';
import 'dart:io';

import 'verify_dirty.dart';

const _maxOut = 3500;

Future<void> main() async {
  final raw = await stdin.transform(utf8.decoder).join();
  Map<String, dynamic> payload = <String, dynamic>{};
  try {
    payload = jsonDecode(raw.isEmpty ? '{}' : raw) as Map<String, dynamic>;
  } catch (_) {}

  final status = payload['status']?.toString() ?? '';
  if (status != 'completed') {
    _emit(<String, dynamic>{});
    return;
  }

  final chatId = conversationId(payload);
  if (chatId == null) {
    _emit(<String, dynamic>{});
    return;
  }

  final dirtyPaths = dirtyPathsFor(chatId);
  if (dirtyPaths.isEmpty) {
    _emit(<String, dynamic>{});
    return;
  }

  final dirtyText = dirtyPaths.join('\n');

  if (_onlyDocsOrRules(dirtyText)) {
    clearDirtyChat(chatId);
    _emit(<String, dynamic>{});
    return;
  }

  final needChangelog = _touchesChangelog(dirtyText);
  final needShipSmoke = _touchesChase(dirtyText);

  final analyze = await _run(
    'flutter',
    <String>['analyze', 'lib', 'test', '--no-fatal-infos'],
  );
  if (analyze.exitCode != 0) {
    _emit(<String, dynamic>{
      'followup_message':
          'Stop-hook: flutter analyze failed. Fix the issues below, '
          're-run `flutter analyze lib test --no-fatal-infos`, then finish.\n\n'
          '${_trim(analyze.combined)}',
    });
    return;
  }

  if (needChangelog) {
    final changelog = await _run(
      'flutter',
      <String>['test', 'test/changelog_sync_test.dart'],
    );
    if (changelog.exitCode != 0) {
      _emit(<String, dynamic>{
        'followup_message':
            'Stop-hook: changelog sync test failed. Align pubspec, '
            'MetaSystems.currentVersion / What’s New, and zone mentions, '
            'then re-run `flutter test test/changelog_sync_test.dart`.\n\n'
            '${_trim(changelog.combined)}',
      });
      return;
    }
  }

  if (needShipSmoke) {
    final smoke = await _run(
      'flutter',
      <String>['test', 'test/ship_smoke_test.dart'],
    );
    if (smoke.exitCode != 0) {
      _emit(<String, dynamic>{
        'followup_message':
            'Stop-hook: ship_smoke failed. Hub TODAY / unlock / guides '
            'copy is lying. Fix ChaseContract honesty, then re-run '
            '`flutter test test/ship_smoke_test.dart`.\n\n'
            '${_trim(smoke.combined)}',
      });
      return;
    }
  }

  if (_touchesRigAnim(dirtyText) && !_touchesOwnedGear(dirtyText)) {
    const rigSuites = <String>[
      'test/visual/rig_core_test.dart',
      'test/visual/rig_rest_parity_test.dart',
      'test/visual/rig_clip_quality_test.dart',
      'test/visual/rig_pixel_cleanup_test.dart',
      'test/visual/body_family_test.dart',
      'test/visual/hero_anim_controller_test.dart',
      'test/visual/mage_ability_clips_test.dart',
      'test/visual/warrior_rig_ability_clips_test.dart',
    ];
    final rigOut = StringBuffer();
    for (final suite in rigSuites) {
      await _quietKillFlutterTesters();
      final rigVisual = await _run('flutter', <String>['test', suite]);
      rigOut.write(rigVisual.combined);
      if (rigVisual.exitCode != 0) {
        _emit(<String, dynamic>{
          'followup_message':
              'Stop-hook: rig anim visual tests failed on $suite. '
              'Fix the clip or registry wiring, then re-run that file.\n\n'
              '${_trim(rigOut.toString())}',
        });
        return;
      }
    }
  }

  if (_touchesOwnedGear(dirtyText)) {
    final visual = await _runVisualSuite();
    if (visual.exitCode != 0) {
      _emit(<String, dynamic>{
        'followup_message':
            'Stop-hook: visual tests failed after a gear edit. Fix the '
            'resolver or the asset list, then re-run '
            '`flutter test test/visual --exclude-tags facit,artifact`.\n\n'
            '${_trim(visual.combined)}',
      });
      return;
    }
    final sw = Stopwatch()..start();
    final facit = await _run(
      _pythonExe,
      <String>[
        ..._pythonPrefix,
        'tool/check_paper_doll_facit.py',
        '--fast',
        '--no-lock',
      ],
    );
    sw.stop();
    if (sw.elapsed.inSeconds > 120) {
      _emit(<String, dynamic>{
        'followup_message':
            'Stop-hook: facit --fast took ${sw.elapsed.inSeconds}s, '
            'so it is not a stop-hook gate. Run '
            '`$_pythonLabel tool/check_paper_doll_facit.py --no-lock` once before '
            'you call the gear done.',
      });
      return;
    }
    if (facit.exitCode != 0) {
      _emit(<String, dynamic>{
        'followup_message':
            'Stop-hook: paper-doll facit failed. Fix the art and re-run '
            '`$_pythonLabel tool/check_paper_doll_facit.py --fast --no-lock`.\n\n'
            '${_trim(facit.combined)}',
      });
      return;
    }
  }

  if (_touchesListing(dirtyText)) {
    final listing = await _run(
      'flutter',
      <String>['test', 'test/store_listing_plan_test.dart'],
    );
    if (listing.exitCode != 0) {
      _emit(<String, dynamic>{
        'followup_message':
            'Stop-hook: store listing plan test failed. The Play shots or '
            'the preview video no longer match the first-minute cave. '
            'Fix the plan (skill store-listing-shoot) and re-run '
            '`flutter test test/store_listing_plan_test.dart`.\n\n'
            '${_trim(listing.combined)}',
      });
      return;
    }
  }

  if (_touchesKits(dirtyText)) {
    final share = await _run(
      'flutter',
      <String>['test', 'test/class_balance_share_fast_test.dart'],
    );
    if (share.exitCode != 0) {
      _emit(<String, dynamic>{
        'followup_message':
            'Stop-hook: share-fast failed after a kit or combat edit. A spec '
            'is outside the ±20% DPS share. Trim it (skill grinding-until-pass), '
            'then re-run `flutter test test/class_balance_share_fast_test.dart`.\n\n'
            '${_trim(share.combined)}',
      });
      return;
    }
  }

  clearDirtyChat(chatId);

  final pending = await _uncommitted(dirtyText);
  if (pending.isNotEmpty) {
    _emit(<String, dynamic>{
      'followup_message':
          'Stop-hook: checks are green, but files edited this batch are not '
          'committed:\n${pending.join('\n')}\n\n'
          'Commit them locally (20-how-we-work), or tell the owner in one '
          'line why they stay open.',
    });
    return;
  }
  _emit(<String, dynamic>{});
}

/// Edited paths from the dirty list that git still shows as changed.
Future<List<String>> _uncommitted(String dirtyText) async {
  final root = '${Directory.current.path.replaceAll('\\', '/')}/'.toLowerCase();
  final paths = <String>{};
  for (final line in dirtyText.split('\n')) {
    var p = line.trim().replaceAll('\\', '/');
    if (p.isEmpty) continue;
    if (p.toLowerCase().startsWith(root)) p = p.substring(root.length);
    if (p.startsWith('/') || p.contains(':')) continue;
    paths.add(p);
  }
  if (paths.isEmpty) return const <String>[];
  final status = await _run(
    'git',
    <String>['status', '--porcelain', '--', ...paths],
  );
  if (status.exitCode != 0) return const <String>[];
  return status.combined
      .split('\n')
      .map((l) => l.trimRight())
      .where((l) => l.isNotEmpty && !l.startsWith('warning:'))
      .toList();
}

bool _onlyDocsOrRules(String dirtyText) {
  final t = dirtyText.toLowerCase().replaceAll('\\', '/');
  for (final line in t.split('\n')) {
    final p = line.trim();
    if (p.isEmpty) continue;
    final isDoc = p.contains('/docs/') ||
        p.contains('.cursor/rules/') ||
        p.contains('.cursor/hooks/') ||
        p.contains('.cursor/skills/') ||
        p.endsWith('.md') ||
        p.endsWith('.mdc');
    if (!isDoc) return false;
  }
  return true;
}

bool _touchesChangelog(String dirtyText) {
  final t = dirtyText.toLowerCase().replaceAll('\\', '/');
  return t.contains('meta_systems.dart') ||
      t.contains('pubspec.yaml') ||
      t.contains('dungeon_def.dart') ||
      t.contains('changelog_sync');
}

bool _touchesKits(String dirtyText) {
  final t = dirtyText.toLowerCase().replaceAll('\\', '/');
  const needles = <String>[
    '/lib/models/kits/',
    'class_ability.dart',
    'ability_effects.dart',
    'kit_migrated_casts.dart',
    'spatial_combat.dart',
    'class_balance',
  ];
  for (final n in needles) {
    if (t.contains(n)) return true;
  }
  return false;
}

/// Paper-doll paths, owned gear resolvers, and LPC gear layers — not rig clips.
bool _touchesOwnedGear(String dirtyText) {
  final t = dirtyText.toLowerCase().replaceAll('\\', '/');
  const needles = <String>[
    'assets/custom/char/',
    'tool/facit/',
    'tool/gear_style.py',
    'tool/build_owned_gear_layers.py',
    'tool/author_gear_standard.py',
    'tool/check_paper_doll_facit.py',
    'tool/active_gear_models.json',
    'owned_gear_assets.dart',
    'owned_gear_grips.dart',
    'equipment_visual_resolver.dart',
    'equipment_model_catalog.dart',
    'paint_owned_hero',
    'lpc_gear',
    'gear_lookbook',
  ];
  for (final n in needles) {
    if (t.contains(n)) return true;
  }
  return false;
}

bool _touchesRigAnim(String dirtyText) {
  final t = dirtyText.toLowerCase().replaceAll('\\', '/');
  const needles = <String>[
    '/lib/visual/rig/',
    'hero_anim_controller.dart',
    'hero_anim_state.dart',
    'rig_ability_clip',
    'rig_mage_ability',
    'test/visual/rig_',
    'test/visual/body_family_test.dart',
    'test/visual/hero_anim_controller_test.dart',
    'test/visual/mage_ability_clips_test.dart',
    'test/visual/warrior_rig_ability_clips_test.dart',
  ];
  for (final n in needles) {
    if (t.contains(n)) return true;
  }
  return false;
}

Future<void> _quietKillFlutterTesters() async {
  if (Platform.isWindows) return;
  await Process.run('pkill', <String>['-f', 'flutter_tester'],
      runInShell: true);
  await Future<void>.delayed(const Duration(milliseconds: 400));
}

Future<({int exitCode, String combined})> _runVisualSuite() async {
  const shardCount = 3;
  final combined = StringBuffer();
  for (var shard = 0; shard < shardCount; shard++) {
    await _quietKillFlutterTesters();
    for (var attempt = 1; attempt <= 2; attempt++) {
      final visual = await _run(
        'flutter',
        <String>[
          'test',
          'test/visual',
          '--concurrency=1',
          '--exclude-tags',
          'facit,artifact',
          '--total-shards',
          '$shardCount',
          '--shard-index',
          '$shard',
        ],
      );
      combined.write(visual.combined);
      if (visual.exitCode == 0) break;
      if (!_visualLoadFlake(visual.combined) || attempt == 2) {
        return (exitCode: visual.exitCode, combined: combined.toString());
      }
      await Future<void>.delayed(const Duration(seconds: 2));
    }
  }
  return (exitCode: 0, combined: combined.toString());
}

/// Loader/WebSocket flakes show as load failures without assertion text.
bool _visualLoadFlake(String output) {
  if (output.contains('Expected:') || output.contains('Actual:')) {
    return false;
  }
  return output.contains('loading ') && output.contains('[E]');
}

bool _touchesListing(String dirtyText) {
  final t = dirtyText.toLowerCase().replaceAll('\\', '/');
  const needles = <String>[
    'lib/visual/',
    'lib/ui/shell/',
    'lib/spatial/',
    'hero_rig',
    'paint_owned_hero',
    'store_listing',
  ];
  for (final n in needles) {
    if (t.contains(n)) return true;
  }
  return false;
}

bool _touchesChase(String dirtyText) {
  final t = dirtyText.toLowerCase().replaceAll('\\', '/');
  const needles = <String>[
    'hub_chase.dart',
    'chase_contract.dart',
    'hub_screen.dart',
    'game_guides.dart',
    'ascend_roadmap.dart',
    'first_session_tips.dart',
    'story_lore.dart',
    'ship_smoke_test.dart',
  ];
  for (final n in needles) {
    if (t.contains(n)) return true;
  }
  return false;
}

String get _pythonExe => Platform.isWindows ? 'py' : 'python3';

List<String> get _pythonPrefix =>
    Platform.isWindows ? const <String>['-3'] : const <String>[];

/// Owner-facing one-liner (Windows py launcher vs Linux python3).
String get _pythonLabel => Platform.isWindows ? 'py -3' : 'python3';

Map<String, String> _processEnv() {
  final env = Map<String, String>.from(Platform.environment);
  if (!Platform.isWindows) return env;
  // flutter.bat / cmd expand %PROGRAMFILES(X86)%. Cursor's hook env
  // sometimes omits it, which fails the process before tests run.
  final x86 = env['PROGRAMFILES(X86)'] ??
      env['ProgramFiles(x86)'] ??
      r'C:\Program Files (x86)';
  env['PROGRAMFILES(X86)'] = x86;
  env['ProgramFiles(x86)'] = x86;
  return env;
}

Future<({int exitCode, String combined})> _run(
  String exe,
  List<String> args,
) async {
  final result = await Process.run(
    exe,
    args,
    runInShell: true,
    workingDirectory: Directory.current.path,
    environment: _processEnv(),
  );
  final out = StringBuffer()
    ..write(result.stdout)
    ..write(result.stderr);
  return (exitCode: result.exitCode, combined: out.toString());
}

String _trim(String s) {
  final t = s.trim();
  if (t.length <= _maxOut) return t;
  return '${t.substring(0, _maxOut)}\n…(truncated)…';
}

void _emit(Map<String, dynamic> map) {
  stdout.write(jsonEncode(map));
}
