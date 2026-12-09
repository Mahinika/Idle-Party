import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/ui/game_theme.dart';
import 'package:idle_party/ui/spatial_dungeon_view.dart';

/// Settings → Battery saver and Readable text (R2-081 / R2-082).
Future<GameDirector> _boot() async {
  final seed = GameLogic.createInitialState();
  final director = GameDirector(
    InMemoryGameStorage(seed),
    initialState: seed,
    enableSpatialLoop: false,
  );
  addTearDown(director.dispose);
  await director.boot(deferCombatLoop: true);
  return director;
}

void main() {
  tearDown(() => GameTheme.readableType = false);

  test('toggles write roi2 and display reset clears them', () async {
    final director = await _boot();
    expect(director.state.metaDepth.roi2.batterySaver, isFalse);
    expect(director.state.metaDepth.roi2.readableType, isFalse);

    director.setBatterySaver(true);
    director.setReadableType(true);
    expect(director.state.metaDepth.roi2.batterySaver, isTrue);
    expect(director.state.metaDepth.roi2.readableType, isTrue);

    director.resetDisplayDefaults();
    expect(director.state.metaDepth.roi2.batterySaver, isFalse);
    expect(director.state.metaDepth.roi2.readableType, isFalse);
  });

  test('readable text grows body roles and keeps the ramp order', () {
    GameTheme.readableType = false;
    expect(GameTheme.readable().fontSize, GameTheme.typeBody);
    expect(GameTheme.hint().fontSize, GameTheme.typeHint);
    final title = GameTheme.title().fontSize;

    GameTheme.readableType = true;
    expect(GameTheme.readable().fontSize, greaterThan(GameTheme.typeBody));
    expect(GameTheme.hint().fontSize, greaterThan(GameTheme.typeHint));
    expect(GameTheme.title().fontSize, title);
    expect(GameTheme.typeTitle, greaterThan(GameTheme.sectionSize));
    expect(GameTheme.sectionSize, greaterThan(GameTheme.bodySize));
    expect(GameTheme.bodySize, greaterThan(GameTheme.hintSize));
  });

  testWidgets('battery saver leaves dungeon ambient widget still', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: DungeonAmbientParticles(
          batterySaver: true,
          child: SizedBox(width: 10, height: 10),
        ),
      ),
    );
    final state = tester.state<DungeonAmbientParticlesState>(
      find.byType(DungeonAmbientParticles),
    );
    expect(state.hasActiveController, isFalse);
  });
}
