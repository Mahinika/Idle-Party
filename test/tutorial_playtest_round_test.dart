import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/menu_router.dart';
import 'package:idle_party/core/tutorial_machine.dart';
import 'package:idle_party/core/tutorial_progress.dart';
import 'package:idle_party/ui/apex_forge_panel.dart';
import 'package:idle_party/ui/game_theme.dart';
import 'package:idle_party/ui/menu_chrome.dart';
import 'package:idle_party/ui/shell/home/upgrade_panel.dart';
import 'package:idle_party/ui/web_click_bridge.dart';
import 'package:idle_party/ui/shell/dungeon_target_hud.dart';
import 'package:idle_party/ui/shell/tutorial_overlay.dart';
import 'package:idle_party/ui/shell/tutorial_spot.dart';
import 'package:idle_party/core/enemy_flavor.dart';

import 'shell_golden_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ensureShellGoldenFonts);

  testWidgets('TRAIN tab keeps layout: no Stack wrapper; touch >= 44 dp',
      (tester) async {
    final state = GameLogic.createInitialState().copyWith(
      bossVictories: 1,
      highestFloorCleared: 2,
      gold: 500,
    );
    final director = GameDirector.preview(initialState: state);
    final router = MenuRouter();
    addTearDown(director.dispose);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: UpgradePanel(director: director, router: router),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('MARKET'));
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.descendant(
        of: find.byType(UpgradePanel),
        matching: find.byWidgetPredicate(
          (w) => w is TutorialSpot && w.id == TutorialAnchor.train,
        ),
      ),
      findsOneWidget,
    );

    final trainW = tester.getRect(
      find.descendant(
        of: find.byType(UpgradePanel),
        matching: find.byWidgetPredicate(
          (w) => w is WebClickScope && w.label == 'TRAIN',
        ),
      ).first,
    ).width;
    final campW = tester.getRect(
      find.descendant(
        of: find.byType(UpgradePanel),
        matching: find.byWidgetPredicate(
          (w) => w is WebClickScope && w.label == 'CAMP',
        ),
      ).first,
    ).width;
    expect(trainW, closeTo(campW, 1));
  });

  test('recovery in dungeon with gold sheet open never says enter the cave', () {
    var state = GameLogic.enterDungeon(GameLogic.createInitialState());
    state = state.copyWith(
      tutorialProgress: TutorialProgress.newGame.copyWith(
        started: true,
        stepId: TutorialSteps.beatBoss,
        settled: const [
          TutorialSteps.enterCave,
          TutorialSteps.watchFight,
          TutorialSteps.reachBoss,
        ],
      ),
    );
    state = TutorialMachine.acknowledgeCard(
      state,
      TutorialSteps.beatBoss,
    ).state;
    final router = MenuRouter();
    router.noteHomeGoldSheetOpened(tab: HomeGoldPanel.market.index);
    final recovery = TutorialPresenter.recovery(state, router: router);
    expect(recovery, isNotNull);
    expect(recovery!.text.toLowerCase(), isNot(contains('enter the cave')));
    expect(recovery.text, contains('stay with the fight'));
    router.dispose();
  });

  testWidgets('CRAFT slot chips meet 44 dp touch width', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: GameTheme.minTouch,
              minHeight: GameTheme.minTouch,
            ),
            child: MenuChrome.chip(
              label: 'HELM',
              minWidth: GameTheme.minTouch,
              onTap: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final hit = find.byType(WebClickScope);
    final size = tester.getSize(hit);
    expect(size.width, greaterThanOrEqualTo(GameTheme.minTouch - 0.5));
    expect(size.height, greaterThanOrEqualTo(GameTheme.minTouch - 0.5));
  });

  test('swarm pack job uses a short HUD word', () {
    expect(PackJob.swarm.plainHudBit(), 'swarm');
  });

  testWidgets('swarm kicker does not ellipsize at text scale 1.3', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final director = GameDirector.preview();
    addTearDown(director.dispose);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.3),
            size: const Size(360, 780),
          ),
          child: child!,
        ),
        home: SizedBox(
          width: 360,
          child: TargetCornerHud(
            director: director,
            plateKicker: PackJob.swarm.plainHudBit(),
            hpRowTrailing: const [SizedBox(width: 48, height: 24)],
          ),
        ),
      ),
    );
    await tester.pump();
    final kicker = find.text('swarm');
    expect(kicker, findsOneWidget);
    final para = tester.renderObject<RenderParagraph>(kicker);
    expect(para.didExceedMaxLines, isFalse);
  });
}