import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/gold_income.dart';
import 'package:idle_party/core/paragon.dart';
import 'package:idle_party/core/story_lore.dart';
import 'package:idle_party/models/meta_depth.dart';

GameState _atCap({int lifetimeAscends = GameLogic.maxAscensionLevel}) {
  final base = GameLogic.createInitialState(now: DateTime(2026, 12, 1));
  return base.copyWith(
    ascensionLevel: GameLogic.maxAscensionLevel,
    essence: 0,
    metaDepth: base.metaDepth.copyWith(lifetimeAscends: lifetimeAscends),
  );
}

void main() {
  test('locked before AL20 and spending does nothing', () {
    final early = GameLogic.createInitialState();
    expect(Paragon.unlocked(early), isFalse);
    final rich = early.copyWith(
      metaDepth: early.metaDepth.copyWith(paragonPointsEarned: 5),
    );
    expect(Paragon.spend(rich, Paragon.gold).metaDepth.paragonGold, 0);
  });

  test('each Grand Rebirth grants one point, kept on later Grand Rebirths', () {
    var state = _atCap();
    expect(Paragon.pointsAvailable(state), 0);
    state = GameLogic.rebornAtCap(state, now: DateTime(2026, 12, 2));
    expect(state.metaDepth.paragonPointsEarned, 1);
    state = Paragon.spend(state, Paragon.gold);
    expect(state.metaDepth.paragonGold, 1);
    expect(Paragon.pointsAvailable(state), 0);
    // No point left: a second spend is a no-op.
    expect(Paragon.spend(state, Paragon.essence).metaDepth.paragonEssence, 0);

    state = GameLogic.rebornAtCap(state, now: DateTime(2026, 12, 3));
    expect(state.metaDepth.paragonPointsEarned, 2);
    expect(state.metaDepth.paragonGold, 1, reason: 'spent points survive');
    state = Paragon.spend(state, Paragon.essence);
    expect(Paragon.goldFindPercent(state), 1);
    expect(Paragon.essencePercent(state), 1);
  });

  test('earned points cap at 20', () {
    var state = _atCap();
    for (var i = 0; i < Paragon.cap + 3; i++) {
      state = GameLogic.rebornAtCap(state, now: DateTime(2026, 12, 2));
    }
    expect(state.metaDepth.paragonPointsEarned, Paragon.cap);
    for (var i = 0; i < Paragon.cap + 3; i++) {
      state = Paragon.spend(state, Paragon.gold);
    }
    expect(state.metaDepth.paragonGold, Paragon.cap);
    expect(Paragon.pointsAvailable(state), 0);
  });

  test('old saves get one point per Grand Rebirth already done', () {
    // 20 Ascends to reach AL20, then 4 Reborns.
    final old = _atCap(lifetimeAscends: GameLogic.maxAscensionLevel + 4);
    final json = old.toJson();
    final md = Map<String, dynamic>.from(json['metaDepth'] as Map)
      ..remove('paragonPointsEarned')
      ..remove('paragonGold')
      ..remove('paragonEssence');
    json['metaDepth'] = md;
    final loaded = GameState.fromJson(json);
    expect(loaded.metaDepth.paragonPointsEarned, 0);
    final ensured = Paragon.ensure(loaded);
    expect(ensured.metaDepth.paragonPointsEarned, 4);
    expect(identical(Paragon.ensure(ensured), ensured), isTrue);

    // The next Reborn adds exactly one on top of the backfill.
    final reborn = GameLogic.rebornAtCap(ensured, now: DateTime(2026, 12, 2));
    expect(reborn.metaDepth.paragonPointsEarned, 5);
    // Even if the backfill never ran before the Reborn.
    final rebornRaw = GameLogic.rebornAtCap(loaded, now: DateTime(2026, 12, 2));
    expect(rebornRaw.metaDepth.paragonPointsEarned, 5);
  });

  test('backfill never lowers a stored total and ignores pre-AL20', () {
    final kept = _atCap().copyWith(
      metaDepth: _atCap().metaDepth.copyWith(paragonPointsEarned: 7),
    );
    expect(Paragon.ensure(kept).metaDepth.paragonPointsEarned, 7);
    final early = GameLogic.createInitialState().copyWith(
      metaDepth: const MetaDepthState(lifetimeAscends: 30),
    );
    expect(identical(Paragon.ensure(early), early), isTrue);
  });

  test('save round trip keeps Paragon fields', () {
    final state = _atCap().copyWith(
      metaDepth: _atCap().metaDepth.copyWith(
        paragonPointsEarned: 6,
        paragonGold: 2,
        paragonEssence: 3,
      ),
    );
    final back = GameState.fromJson(state.toJson()).metaDepth;
    expect(back.paragonPointsEarned, 6);
    expect(back.paragonGold, 2);
    expect(back.paragonEssence, 3);
  });

  test('gold points add to gold find and show in the multiplier line', () {
    final base = _atCap();
    final withGold = base.copyWith(
      metaDepth: base.metaDepth.copyWith(
        paragonPointsEarned: 3,
        paragonGold: 3,
      ),
    );
    expect(withGold.totalGoldFindPercent, base.totalGoldFindPercent + 3);
    expect(GoldIncome.multiplierLine(withGold), contains('Paragon +3%'));
  });

  test('essence points scale Grand Rebirth, job and KEY essence', () {
    final base = _atCap();
    final ess = base.copyWith(
      metaDepth: base.metaDepth.copyWith(
        paragonPointsEarned: 10,
        paragonEssence: 10,
      ),
    );
    expect(Paragon.scaleEssence(base, 100), 100);
    expect(Paragon.scaleEssence(ess, 100), 110);
    expect(Paragon.scaleEssence(ess, 5), 6); // 5.5 rounds up
    expect(Paragon.scaleEssence(ess, 0), 0);

    final reward = GameLogic.rebornEssenceReward();
    final plain = GameLogic.rebornAtCap(base, now: DateTime(2026, 12, 2));
    final boosted = GameLogic.rebornAtCap(ess, now: DateTime(2026, 12, 2));
    expect(
      boosted.essence - plain.essence,
      Paragon.scaleEssence(ess, reward) - reward,
    );
  });

  test('Grand Rebirth copy names the Paragon point', () {
    expect(
      StoryLore.rebornConfirmBody(
        rewardEssence: 10,
        godHandLevel: 0,
        blessings: 20,
      ),
      contains('1 PARAGON point'),
    );
    expect(
      StoryLore.rebornToast(essence: 10, paragonPoint: true),
      contains('+1 PARAGON'),
    );
  });
}
