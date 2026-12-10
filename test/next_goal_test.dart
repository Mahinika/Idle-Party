import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/chase_contract.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/next_goal.dart';
import 'package:idle_party/ui/shell/home/home_gold_dock.dart';

GameState _afterBoss({required int gold}) => GameLogic.createInitialState(
  now: DateTime(2026, 12, 8),
).copyWith(bossVictories: 1, gold: gold);

void main() {
  _goalLineTests();
  test('meter fills toward the BEST TRAIN track and caps at full', () {
    final cost = NextGoal.trainCost(_afterBoss(gold: 0));
    expect(cost, greaterThan(0));
    expect(NextGoal.trainFill(_afterBoss(gold: 0)), 0);
    expect(
      NextGoal.trainFill(_afterBoss(gold: cost ~/ 2)),
      closeTo((cost ~/ 2) / cost, 1e-9),
    );
    expect(NextGoal.trainFill(_afterBoss(gold: cost * 3)), 1);
  });

  test('hidden until TRAIN opens', () {
    final fresh = GameLogic.createInitialState(now: DateTime(2026, 12, 8));
    expect(NextGoal.showTrainMeter(fresh), isFalse);
    expect(NextGoal.showTrainMeter(_afterBoss(gold: 0)), isTrue);
  });

  test('line names the track and the gold', () {
    final s = _afterBoss(gold: 3);
    final name = NextGoal.trackName(NextGoal.trainTrack(s));
    expect(
      NextGoal.trainLine(s),
      'Next TRAIN: $name · 3/${NextGoal.trainCost(s)}g',
    );
    final rich = _afterBoss(gold: NextGoal.trainCost(s));
    expect(NextGoal.trainLine(rich), contains('ready to buy'));
  });

  testWidgets('bar fill follows the gold', (tester) async {
    final s = _afterBoss(gold: NextGoal.trainCost(_afterBoss(gold: 0)) ~/ 2);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(width: 300, child: TrainGoalMeter(state: s)),
        ),
      ),
    );
    expect(find.byKey(TrainGoalMeter.barKey), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

void _goalLineTests() {
  test('goal line says Buy TRAIN once gold covers it, not before', () {
    final poor = _afterBoss(gold: 0);
    expect(
      ChaseContract.goalLine(poor, inDungeon: true),
      isNot(startsWith('Buy TRAIN')),
    );
    final cost = NextGoal.trainCost(poor);
    final rich = _afterBoss(gold: cost);
    expect(NextGoal.readyLine(rich), startsWith('Buy TRAIN '));
    expect(NextGoal.readyLine(poor), isNull);
    expect(
      NextGoal.readyLine(
        GameLogic.createInitialState(
          now: DateTime(2026, 12, 8),
        ).copyWith(gold: 999999),
      ),
      isNull,
    );
  });
}
