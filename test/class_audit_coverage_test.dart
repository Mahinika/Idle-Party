import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/class_audit_coverage.dart';
import 'package:idle_party/models/class_ability.dart';
import 'package:idle_party/models/hero_spec.dart';

bool assetExists(String path) => File(path).existsSync();

void main() {

  test('prints spell inventory grouped by HeroClassId with shared body column', () {
    for (final line in ClassAuditCoverage.inventoryByClass()) {
      // ignore: avoid_print
      print(line);
    }
    expect(HeroSpecs.all.length, 31);
    for (final classId in HeroClassId.values) {
      expect(ClassAuditCoverage.specsForClass(classId), isNotEmpty);
    }
  });

  test('warrior class specs are Arms Fury and Protection only', () {
    final warriorClass = HeroSpecs.all
        .where((d) => d.classId.name == 'warrior')
        .map((d) => d.id)
        .toList();
    expect(
      warriorClass,
      containsAll([HeroSpecId.arms, HeroSpecId.fury, HeroSpecId.protection]),
    );
    expect(warriorClass.length, 3);
  });

  test('cast pose gaps are per spell not per body LPC stem', () {
    // Warrior anim gaps stay on the Warrior branch — use them as unwired examples.
    expect(
      ClassAuditCoverage.abilityAnimWired(
        ClassKits.defFor(AbilityId.colossusSmash)!,
      ),
      isFalse,
    );
    expect(
      ClassAuditCoverage.abilityAnimWired(
        ClassKits.defFor(AbilityId.executeFury)!,
      ),
      isFalse,
    );
    final gaps = ClassAuditCoverage.gapsForSpec(
      HeroSpecId.arcane,
      assetExists: assetExists,
    );
    expect(gaps, isNot(contains('Arcane · Arcane Barrage · Anim missing')));
    expect(
      ClassAuditCoverage.gapsForSpec(
        HeroSpecId.frostMage,
        assetExists: assetExists,
      ),
      isNot(contains('Frost Mage · Frostbolt · Anim missing')),
    );
  });

  test('gap lines use spec ownership not shared body family', () {
    const plateShared = [HeroSpecId.protPaladin, HeroSpecId.blood];
    for (final id in plateShared) {
      expect(ClassAuditCoverage.sharedBodyLabel(id), 'warrior body');
      expect(
        HeroSpecs.def(id).classId,
        isNot(HeroClassId.warrior),
        reason: 'plate body reuse must not move gaps to Warrior class',
      );
    }
    expect(ClassAuditCoverage.sharedBodyLabel(HeroSpecId.shadow), 'healer body');
    expect(HeroSpecs.def(HeroSpecId.shadow).classId, HeroClassId.priest);
  });

  test('every spec spells anim vfx and body assets coverage board', () {
    final gaps = ClassAuditCoverage.allGaps(assetExists: assetExists)..sort();
    const baselinePath = 'test/fixtures/class_audit_gap_baseline.txt';
    if (Platform.environment['WRITE_CLASS_AUDIT_BASELINE'] == '1') {
      File(baselinePath).writeAsStringSync('${gaps.join('\n')}\n');
    }
    final baseline = File(baselinePath)
        .readAsLinesSync()
        .where((l) => l.trim().isNotEmpty)
        .toList()
      ..sort();
    expect(baseline, isNotEmpty, reason: 'Missing $baselinePath');
    final newGaps = gaps.where((g) => !baseline.contains(g)).toList();
    final fixed = baseline.where((g) => !gaps.contains(g)).toList();
    if (newGaps.isNotEmpty || fixed.isNotEmpty) {
      fail(
        [
          if (newGaps.isNotEmpty) 'New gaps:\n${newGaps.join('\n')}',
          if (fixed.isNotEmpty)
            'Fixed gaps (refresh $baselinePath):\n${fixed.join('\n')}',
        ].join('\n\n'),
      );
    }
  });
}