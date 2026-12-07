import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_director.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The same storage contract, run against the in-memory store the director
/// tests use and the SharedPreferences store phones use (review #22).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final stores = <String, Future<GameStorage> Function()>{
    'in-memory': () async => InMemoryGameStorage(),
    'shared-preferences': () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = SharedPreferencesGameStorage(preferences: prefs);
      await storage.listSlots();
      return storage;
    },
  };

  final state = GameLogic.createInitialState(now: DateTime.utc(2026, 12, 7));
  final richer = state.copyWith(gold: state.gold + 123);

  tearDown(() => SharedPreferences.setMockInitialValues({}));

  for (final MapEntry(key: name, value: open) in stores.entries) {
    group(name, () {
      test('a saved party loads back', () async {
        final storage = await open();
        expect(await storage.hasSave(), isFalse);
        expect(await storage.load(), isNull);
        expect(await storage.save(richer), isTrue);
        expect(await storage.hasSave(), isTrue);
        expect((await storage.load())!.gold, richer.gold);
        expect(storage.hasUnprovenWrite, isFalse);
      });

      test('slots are independent', () async {
        final storage = await open();
        expect(await storage.save(state), isTrue);
        await storage.setActiveSlot(1);
        expect(storage.activeSlotIndex, 1);
        expect(await storage.hasSave(), isFalse);
        expect(await storage.save(richer), isTrue);
        expect((await storage.loadSlot(0))!.gold, state.gold);
        expect((await storage.loadSlot(1))!.gold, richer.gold);
        final slots = await storage.listSlots();
        expect(slots[0].occupied, isTrue);
        expect(slots[1].occupied, isTrue);
        expect(slots[2].occupied, isFalse);
      });

      test('erasing a slot leaves the others and its snapshot is gone', () async {
        final storage = await open();
        expect(await storage.save(state), isTrue);
        await storage.setActiveSlot(1);
        expect(await storage.save(richer), isTrue);
        expect(await storage.snapshotActiveSlot(richer), isTrue);
        expect(await storage.clearSlot(1), isTrue);
        expect(await storage.hasSave(), isFalse);
        expect(await storage.restorePreviousSlot(), isNull);
        expect((await storage.loadSlot(0))!.gold, state.gold);
      });

      test('restore-previous brings back the snapshot', () async {
        final storage = await open();
        expect(await storage.save(state), isTrue);
        expect(await storage.snapshotActiveSlot(state), isTrue);
        expect(await storage.save(richer), isTrue);
        final restored = await storage.restorePreviousSlot();
        expect(restored, isNotNull);
        expect(restored!.gold, state.gold);
        expect((await storage.load())!.gold, state.gold);
      });

      test('raw slot writes round-trip', () async {
        final storage = await open();
        expect(await storage.save(state), isTrue);
        final raw = await storage.loadActiveRaw();
        expect(raw, isNotNull);
        expect(await storage.writeSlotRaw(2, raw!), isTrue);
        expect(await storage.loadSlotRaw(2), raw);
        expect(storage.activeSlotIndex, 0);
      });

      test('extras write, read and delete', () async {
        final storage = await open();
        expect(await storage.loadExtra(GameStorage.grantedPurchasesKey), isNull);
        expect(
          await storage.writeExtra(GameStorage.grantedPurchasesKey, '["a"]'),
          isTrue,
        );
        expect(
          await storage.loadExtra(GameStorage.grantedPurchasesKey),
          '["a"]',
        );
        expect(
          await storage.writeExtra(GameStorage.grantedPurchasesKey, null),
          isTrue,
        );
        expect(await storage.loadExtra(GameStorage.grantedPurchasesKey), isNull);
      });
    });
  }
}
