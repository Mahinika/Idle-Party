import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/play_games_bridge.dart';
import 'package:idle_party/core/play_games_scores.dart';
import 'package:idle_party/models/hero_spec.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PlayGamesBridge.debugResetCloudHooks();
  });
  tearDown(PlayGamesBridge.debugResetCloudHooks);

  group('cloud seal across a day rollover', () {
    // Ahead of the real clock: the clock guard reads an earlier fake day as a
    // clock set back, and then no daily counter rolls over.
    final realNow = DateTime.now().toUtc();
    final day1 = DateTime.utc(realNow.year, realNow.month, realNow.day + 10, 12);
    final day2 = DateTime.utc(realNow.year, realNow.month, realNow.day + 12, 12);

    late DateTime? priorNow;
    setUp(() => priorNow = GameLogic.debugNow);
    tearDown(() => GameLogic.debugNow = priorNow);

    String? cloudRaw;
    var uploads = 0;

    void hookCloud() {
      PlayGamesBridge.debugAccountId = () async => 'player-1';
      PlayGamesBridge.debugLoadCloud = () async => cloudRaw == null
          ? const CloudRead.empty()
          : PlayGamesBridge.decodeCloudPayload(cloudRaw);
      PlayGamesBridge.debugSaveCloud = (state) async {
        cloudRaw = GameLogic.exportSaveJson(state);
        uploads++;
        return true;
      };
    }

    setUp(() {
      cloudRaw = null;
      uploads = 0;
    });

    test('raw seal of uploaded bytes equals the uploaded state seal', () {
      final state = _party(life: 40, cinders: 3);
      expect(
        PlayGamesScores.progressSealOfJson(GameLogic.exportSaveJson(state)),
        PlayGamesScores.progressSeal(state),
      );
      expect(PlayGamesScores.progressSealOfJson('not json'), isEmpty);
    });

    test(
      'automatic upload continues after the cloud copy is decoded on a new day',
      () async {
        GameLogic.debugNow = day1;
        final local = GameLogic.importSaveJson(
          GameLogic.exportSaveJson(_party(life: 40, optIn: true)),
        )!;
        hookCloud();
        await PlayGamesBridge.loadCloud();
        expect(await PlayGamesBridge.saveCloud(local), isTrue);
        expect(uploads, 1);
        final uploadedDay =
            (jsonDecode(cloudRaw!)['metaDepth'] as Map)['dailyQuestDate'];

        GameLogic.debugNow = day2;
        final read = await PlayGamesBridge.loadCloud();
        // The decode migrated the snapshot to the new day. Sealing that
        // state was the bug: it never matched a stored seal again.
        expect(read.state!.metaDepth.dailyQuestDate, isNot(uploadedDay));
        expect(PlayGamesScores.progressSeal(read.state!), isNot(read.seal));
        expect(read.seal, PlayGamesScores.progressSealOfJson(cloudRaw!));

        // Same process: the last uploaded seal still matches.
        final later = local.copyWith(lifetimeGoldEarned: 90);
        expect(await PlayGamesBridge.saveCloud(later), isTrue);
        expect(uploads, 2);

        // Cold start: only the seal stored on the save is left.
        final stored = PlayGamesScores.progressSealOfJson(cloudRaw!);
        PlayGamesBridge.debugResetCloudHooks();
        hookCloud();
        GameLogic.debugNow = day2.add(const Duration(days: 1));
        await PlayGamesBridge.loadCloud();
        final restarted = later.copyWith(
          lifetimeGoldEarned: 140,
          metaDepth: later.metaDepth.copyWith(cloudBackupSeal: stored),
        );
        expect(await PlayGamesBridge.saveCloud(restarted), isTrue);
        expect(uploads, 3);
      },
    );

    test('an opted-in restart past midnight resumes automatic backup', () async {
      GameLogic.debugNow = day1;
      final uploaded = GameLogic.importSaveJson(
        GameLogic.exportSaveJson(_party(life: 40, optIn: true)),
      )!;
      cloudRaw = GameLogic.exportSaveJson(uploaded);
      final local = uploaded.copyWith(
        lifetimeGoldEarned: 80,
        metaDepth: uploaded.metaDepth.copyWith(
          cloudBackupSeal: PlayGamesScores.progressSeal(uploaded),
        ),
      );
      GameLogic.debugNow = day2;
      final director = _hold(local);
      addTearDown(director.dispose);
      hookCloud();
      await director.rebindOptedInCloudBackup();
      expect(PlayGamesBridge.debugHasPendingUpload, isTrue);
      expect(await PlayGamesBridge.debugFlushPendingUpload(), isTrue);
      expect(uploads, 1);
    });
  });

  group('RESTORE PREVIOUS', () {
    test('keeps later purchases and a second restore undoes it', () async {
      final old = _party(life: 50).copyWith(partyName: 'Old');
      final current = _party(
        life: 200,
        adFree: true,
        purchaseIds: const ['bought-after-snapshot'],
      ).copyWith(partyName: 'Current');
      final director = _hold(current);
      addTearDown(director.dispose);
      final storage = director.debugStorage as InMemoryGameStorage;
      expect(await storage.snapshotActiveSlot(old), isTrue);

      expect(await director.restorePreviousSave(), isTrue);
      expect(director.state.partyName, 'Old');
      expect(director.state.metaDepth.adFree, isTrue);
      expect(
        director.state.metaDepth.grantedShopPurchaseIds,
        contains('bought-after-snapshot'),
      );
      final active = GameLogic.importSaveJson((await storage.loadActiveRaw())!);
      expect(active!.partyName, 'Old');
      expect(active.metaDepth.adFree, isTrue);
      final undo = GameLogic.importSaveJson((await storage.loadPreviousRaw())!);
      expect(undo!.partyName, 'Current');

      // An autosave right after the restore keeps the undo copy.
      expect(await director.debugTryPersist(), isTrue);
      final kept = GameLogic.importSaveJson((await storage.loadPreviousRaw())!);
      expect(kept!.partyName, 'Current');

      expect(await director.restorePreviousSave(), isTrue);
      expect(director.state.partyName, 'Current');
      final back = GameLogic.importSaveJson((await storage.loadPreviousRaw())!);
      expect(back!.partyName, 'Old');
    });

    test('drops an upload armed for the replaced party', () async {
      final current = _party(life: 200, optIn: true);
      final director = _hold(current);
      addTearDown(director.dispose);
      final storage = director.debugStorage as InMemoryGameStorage;
      await storage.snapshotActiveSlot(_party(life: 50, optIn: true));
      PlayGamesBridge.debugAccountId = () async => 'player-1';
      PlayGamesBridge.debugLoadCloud = () async => const CloudRead.empty();
      PlayGamesBridge.debugSaveCloud = (_) async => true;
      await PlayGamesBridge.loadCloud();
      PlayGamesBridge.scheduleCloudUpload(director.state);
      expect(PlayGamesBridge.debugHasPendingUpload, isTrue);
      expect(await director.restorePreviousSave(), isTrue);
      expect(PlayGamesBridge.debugHasPendingUpload, isFalse);
    });

    test('is refused when this device has a file memory did not load', () async {
      final director = _hold(_party(life: 200).copyWith(partyName: 'Current'));
      addTearDown(director.dispose);
      final storage = director.debugStorage as InMemoryGameStorage;
      await storage.snapshotActiveSlot(_party(life: 50).copyWith(partyName: 'Old'));
      final disk = GameLogic.exportSaveJson(
        _party(life: 999).copyWith(partyName: 'Disk'),
      );
      storage.debugPlantActiveRaw(disk);

      expect(await director.restorePreviousSave(), isFalse);
      expect(director.debugSaveRecoveryBlocked, isTrue);
      expect(director.state.partyName, 'Current');
      expect(await storage.loadActiveRaw(), disk);
      final prev = GameLogic.importSaveJson((await storage.loadPreviousRaw())!);
      expect(prev!.partyName, 'Old');
      // Still refused while saving is paused.
      expect(await director.restorePreviousSave(), isFalse);
    });

    test('is refused when the restore save fails, and keeps the old copy', () async {
      final director = _hold(_party(life: 200).copyWith(partyName: 'Current'));
      addTearDown(director.dispose);
      final storage = director.debugStorage as InMemoryGameStorage;
      await storage.snapshotActiveSlot(_party(life: 50).copyWith(partyName: 'Old'));
      storage.failNextActiveWrite = true;
      expect(await director.restorePreviousSave(), isFalse);
      expect(director.state.partyName, 'Current');
      final prev = GameLogic.importSaveJson((await storage.loadPreviousRaw())!);
      expect(prev!.partyName, 'Old');
    });

    test('erase clears the previous copy of that slot', () async {
      final director = _hold(_party(life: 200));
      addTearDown(director.dispose);
      final storage = director.debugStorage as InMemoryGameStorage;
      await storage.snapshotActiveSlot(_party(life: 50));
      await director.eraseSaveSlot(0);
      expect(await storage.loadPreviousRaw(), isNull);
      expect(await director.restorePreviousSave(), isFalse);
    });

    test('a new game clears the previous copy of its slot', () async {
      final director = _hold(_party(life: 200));
      addTearDown(director.dispose);
      final storage = director.debugStorage as InMemoryGameStorage;
      await storage.snapshotActiveSlot(_party(life: 50));
      expect(await director.startNewGame(HeroSpecs.starterUnlocked), isTrue);
      expect(await storage.loadPreviousRaw(), isNull);
    });

    test('a cloud install clears the previous copy', () async {
      final director = _hold(_party(life: 200));
      addTearDown(director.dispose);
      final storage = director.debugStorage as InMemoryGameStorage;
      await storage.snapshotActiveSlot(_party(life: 50));
      expect(
        await director.restoreFromPlayGames(
          force: true,
          alreadyRead: _party(life: 700),
        ),
        isTrue,
      );
      expect(await storage.loadPreviousRaw(), isNull);
    });
  });

  group('Android Auto Backup copy', () {
    test('boot offers it and a new game does not overwrite it', () async {
      final raw = GameLogic.exportSaveJson(
        _party(life: 300).copyWith(partyName: 'Backed Up'),
      );
      final storage = InMemoryGameStorage()..deviceBackups[0] = raw;
      final director = GameDirector(storage, enableSpatialLoop: false);
      addTearDown(director.dispose);
      await director.boot();
      expect(director.hasAnySave, isFalse);
      expect(director.deviceBackupSlots.map((slot) => slot.index), [0]);
      expect(director.deviceBackupSlots.single.partyName, 'Backed Up');
      expect(storage.backupMirrorHeld, isTrue);

      expect(await director.startNewGame(HeroSpecs.starterUnlocked), isTrue);
      expect(storage.deviceBackups[0], raw);
    });

    test('restore fills the empty slots and opens the newest', () async {
      final a = _party(life: 300).copyWith(partyName: 'Older');
      final b0 = _party(life: 500).copyWith(partyName: 'Newer');
      final b = b0.copyWith(
        metaDepth: b0.metaDepth.copyWith(
          cloudSaveUpdatedMs: a.metaDepth.cloudSaveUpdatedMs + 5000,
        ),
      );
      final storage = InMemoryGameStorage()
        ..deviceBackups[0] = GameLogic.exportSaveJson(a)
        ..deviceBackups[2] = GameLogic.exportSaveJson(b);
      final director = GameDirector(storage, enableSpatialLoop: false);
      addTearDown(director.dispose);
      await director.boot();
      expect(director.deviceBackupSlots.map((slot) => slot.index), [0, 2]);

      expect(await director.restoreDeviceBackup(), isTrue);
      expect(director.hasExistingSave, isTrue);
      expect(director.activeSaveSlot, 2);
      expect(director.state.partyName, 'Newer');
      expect(director.saveSlots[0].partyName, 'Older');
      expect(director.saveSlots[2].partyName, 'Newer');
      expect(director.deviceBackupSlots, isEmpty);
      expect(storage.backupMirrorHeld, isFalse);
    });

    test('declining releases the mirror', () async {
      final raw = GameLogic.exportSaveJson(_party(life: 300));
      final storage = InMemoryGameStorage()..deviceBackups[0] = raw;
      final director = GameDirector(storage, enableSpatialLoop: false);
      addTearDown(director.dispose);
      await director.boot();
      director.declineDeviceBackup();
      expect(director.deviceBackupSlots, isEmpty);
      expect(storage.backupMirrorHeld, isFalse);
      expect(await director.restoreDeviceBackup(), isFalse);
      expect(await director.startNewGame(HeroSpecs.starterUnlocked), isTrue);
      expect(storage.deviceBackups[0], isNot(raw));
    });

    test('no offer when a slot already has a save', () async {
      final storage = InMemoryGameStorage(_party(life: 10))
        ..deviceBackups[1] = GameLogic.exportSaveJson(_party(life: 300));
      final director = GameDirector(storage, enableSpatialLoop: false);
      addTearDown(director.dispose);
      await director.boot();
      expect(director.deviceBackupSlots, isEmpty);
      expect(storage.backupMirrorHeld, isFalse);
    });

    test('device storage reads the file and holds the mirror', () async {
      final raw = GameLogic.exportSaveJson(_party(life: 300));
      const channel = MethodChannel('idle_party/screen');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final writes = <int>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        final args = Map<Object?, Object?>.from(call.arguments as Map);
        switch (call.method) {
          case 'readSaveBackup':
            return args['slot'] == 1 ? raw : null;
          case 'writeSaveBackup':
            writes.add(args['slot']! as int);
            return true;
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      SharedPreferencesGameStorage.debugReadDeviceBackupInTests = true;
      addTearDown(
        () => SharedPreferencesGameStorage.debugReadDeviceBackupInTests = false,
      );

      final storage = SharedPreferencesGameStorage();
      expect(await storage.loadDeviceBackup(1), raw);
      expect(await storage.loadDeviceBackup(0), isNull);

      storage.holdDeviceBackupMirror(true);
      expect(await storage.save(_party(life: 5)), isTrue);
      await pumpEventQueue();
      expect(writes, isEmpty);

      storage.holdDeviceBackupMirror(false);
      expect(await storage.save(_party(life: 6)), isTrue);
      await pumpEventQueue();
      expect(writes, [0]);
    });
  });
}

GameState _party({
  int life = 0,
  int cinders = 0,
  bool adFree = false,
  bool optIn = false,
  List<String> purchaseIds = const [],
}) {
  final base = GameLogic.createInitialState();
  return base.copyWith(
    lifetimeGoldEarned: life,
    metaDepth: base.metaDepth.copyWith(
      cinders: cinders,
      adFree: adFree,
      playGamesOptIn: optIn,
      grantedShopPurchaseIds: purchaseIds,
    ),
  );
}

GameDirector _hold(GameState state) {
  final director = GameDirector.preview(initialState: state);
  director.debugHoldSave(state);
  return director;
}
