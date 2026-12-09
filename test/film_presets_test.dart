import 'package:flutter_test/flutter_test.dart';

import 'package:idle_party/capture/film_presets.dart';
import 'package:idle_party/capture/film_scene.dart';
import 'package:idle_party/core/film_runtime.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/models/dungeon_def.dart';
import 'package:idle_party/models/dungeon_room.dart';
import 'package:idle_party/ui/shell/home/home_shell.dart';

void main() {
  group('FilmPresets catalog', () {
    test('names are unique and every zone exists', () {
      final names = FilmPresets.all.map((p) => p.name).toList();
      expect(names.toSet().length, names.length);
      final zones = DungeonCatalog.all.map((z) => z.id).toSet();
      for (final p in FilmPresets.all) {
        expect(zones, contains(p.zone), reason: p.name);
      }
    });

    test('hooks follow the Shorts rule: at most six words', () {
      for (final p in FilmPresets.all) {
        final words = p.hook.trim().split(RegExp(r'\s+'));
        expect(words.length, lessThanOrEqualTo(6), reason: p.name);
        expect(p.hook.trim(), isNotEmpty);
      }
    });

    test('speeds stay inside the capture slider range', () {
      for (final p in FilmPresets.all) {
        expect(p.speed, inInclusiveRange(0.25, 4.0), reason: p.name);
        expect(p.critMode, inInclusiveRange(0, 1), reason: p.name);
      }
    });

    test('a zone tour preset exists for every zone', () {
      for (final z in DungeonCatalog.all) {
        expect(FilmPresets.byName('tour_${z.id}'), isNotNull, reason: z.id);
      }
    });

    test('contrast pair exists for before/after clips', () {
      expect(FilmPresets.byName('weak_party')!.heroLevel, 1);
      expect(FilmPresets.byName('max_party')!.heroLevel, isNull);
    });

    test('toJson carries the fields the clip factory reads', () {
      final j = FilmPresets.byName('loot_rain')!.toJson();
      expect(j['name'], 'loot_rain');
      expect(j['burstRarity'], 'legendary');
      expect(j['hook'], isA<String>());
    });
  });

  group('capture stays off in the Play/test binary', () {
    test('apply is a no-op without the capture define', () {
      final d = GameDirector.preview();
      final before = d.state.toJson().toString();
      expect(FilmPresets.apply(d, 'boss_kill'), isFalse);
      expect(d.state.toJson().toString(), before);
      expect(FilmRuntime.presetName, isNull);
      expect(d.captureStatus(), isEmpty);
    });

    test('home shell never hides chrome on a normal build', () {
      FilmRuntime.hudHidden = true;
      addTearDown(FilmRuntime.reset);
      expect(HomeShell.filmCleanFrame, isFalse);
    });
  });

  group('scene staging (ungated core)', () {
    test('a fresh save can film the last zone boss', () {
      final d = GameDirector.preview();
      final last = DungeonCatalog.all.last;
      final s = FilmScene.stageSceneForTest(
        state: d.state,
        dungeonId: last.id,
        layoutSeed: 42_001,
        winnable: true,
      );
      expect(s.inDungeon, isTrue);
      expect(s.dungeonId, last.id);
      expect(s.currentRoom.type, RoomType.boss);
      expect(s.highestDungeonCleared, greaterThanOrEqualTo(last.number - 1));
      for (final h in s.heroes) {
        expect(h.level, GameLogic.maxHeroLevel);
      }
    });

    test('heroLevel stages a level 1 party for the weak half', () {
      final d = GameDirector.preview();
      final s = FilmScene.stageSceneForTest(
        state: d.state,
        dungeonId: 'sandy',
        layoutSeed: 7,
        winnable: false,
        heroLevel: 1,
      );
      expect(s.heroes, isNotEmpty);
      for (final h in s.heroes) {
        expect(h.level, 1);
      }
      expect(s.ascensionLevel, 0);
    });

    test('unlock never lowers progress', () {
      final d = GameDirector.preview();
      final ahead = d.state.copyWith(highestDungeonCleared: 9);
      expect(
        FilmScene.unlockZoneForTest(ahead, 'goblin').highestDungeonCleared,
        9,
      );
    });
  });
}
