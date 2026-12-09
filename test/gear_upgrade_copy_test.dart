import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/gear/gear_upgrade_copy.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:idle_party/core/game_logic.dart';

void main() {
  test('forgeNextBuyLine names the stat the card title uses', () {
    final state = GameDirector.preview().state;
    final line = GearUpgradeCopy.forgeNextBuyLine(
      state,
      PartyUpgradeType.attack,
    );
    expect(line, contains(' AP '));
    expect(line, isNot(contains('ATK')));
    // A TRAIN buy lasts until Ascend, not one floor.
    expect(line, isNot(contains('next floor')));
    expect(line, contains('whole party'));
  });

  test('spec versus line calls out role change', () {
    final from = HeroSpecs.def(HeroSpecId.protection);
    final to = HeroSpecs.def(HeroSpecId.fire);
    final line = to.versusLine(from);
    expect(line, contains('DPS'));
    expect(line.toLowerCase(), contains('not tank'));
  });

}