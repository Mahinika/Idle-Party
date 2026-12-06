import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/remote_tune.dart';
import 'package:idle_party/core/tutorial_machine.dart';
import 'package:idle_party/core/tutorial_progress.dart';

void main() {
  tearDown(RemoteTune.reset);

  test('restart tutorial works when remote tutorial flag is off', () {
    RemoteTune.apply(tutorialEnabled: false);
    var state = GameLogic.createInitialState().copyWith(
      tutorialProgress: TutorialProgress.newGame.copyWith(
        status: TutorialStatus.skipped,
        started: true,
        fastForwarded: true,
        settled: [...TutorialSteps.chain],
        skippedViaSettings: true,
      ),
    );
    final restarted = TutorialMachine.restartTutorial(state);
    expect(restarted.state.tutorialProgress.status, TutorialStatus.active);
    expect(restarted.state.tutorialProgress.skippedViaSettings, isFalse);
  });
}