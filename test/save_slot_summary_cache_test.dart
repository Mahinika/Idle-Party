import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/game_logic.dart';
import 'package:idle_party/core/game_state.dart';
import 'package:idle_party/core/game_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

GameState _party(String name, int level) {
  final base = GameLogic.createInitialState(
    now: DateTime(2026, 12, 1),
    partyName: name,
  );
  return base.copyWith(
    heroRoster: [for (final hero in base.heroRoster) hero.copyWith(level: level)],
  );
}

void _expectSameSummary(SaveSlotSummary a, SaveSlotSummary b) {
  expect(a.index, b.index);
  expect(a.partyName, b.partyName);
  expect(a.zoneName, b.zoneName);
  expect(a.ascensionLevel, b.ascensionLevel);
  expect(a.partyLevel, b.partyLevel);
  expect(a.corrupt, b.corrupt);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;
  late SharedPreferencesGameStorage storage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'idle_party_slots_ready': true,
      'idle_party_active_slot': 0,
      'idle_party_save_slot_0': jsonEncode(_party('Alpha', 7).toJson()),
      'idle_party_save_slot_2': jsonEncode(_party('Gamma', 12).toJson()),
    });
    prefs = await SharedPreferences.getInstance();
    storage = SharedPreferencesGameStorage(preferences: prefs);
  });

  test('a second list reuses the summaries and matches fromBlob', () async {
    final first = await storage.listSlots();
    expect(storage.debugSummaryParses, 2);
    final second = await storage.listSlots();
    expect(storage.debugSummaryParses, 2, reason: 'no re-parse');
    for (var i = 0; i < GameStorage.slotCount; i++) {
      _expectSameSummary(second[i], first[i]);
      final raw = prefs.getString('idle_party_save_slot_$i');
      if (raw != null) {
        _expectSameSummary(second[i], SaveSlotSummary.fromBlob(i, raw));
      }
    }
    expect(second[0].partyName, 'Alpha');
    expect(second[0].partyLevel, 7);
    expect(second[2].partyName, 'Gamma');
    expect(second[2].partyLevel, 12);
    expect(second[1].occupied, isFalse);
  });

  test('a save invalidates that slot only', () async {
    await storage.listSlots();
    expect(storage.debugSummaryParses, 2);
    expect(await storage.save(_party('Alpha Prime', 20)), isTrue);
    final after = await storage.listSlots();
    expect(storage.debugSummaryParses, 3);
    expect(after[0].partyName, 'Alpha Prime');
    expect(after[0].partyLevel, 20);
    expect(after[2].partyName, 'Gamma');
  });

  test('a raw write and a clear are seen', () async {
    await storage.listSlots();
    expect(
      await storage.writeSlotRaw(2, jsonEncode(_party('Delta', 3).toJson())),
      isTrue,
    );
    var slots = await storage.listSlots();
    expect(slots[2].partyName, 'Delta');
    expect(slots[2].partyLevel, 3);

    await storage.clearSlot(2);
    slots = await storage.listSlots();
    expect(slots[2].occupied, isFalse);
  });

  test('bytes changed behind the storage are re-read', () async {
    await storage.listSlots();
    await prefs.setString(
      'idle_party_save_slot_0',
      jsonEncode(_party('Sneaky', 9).toJson()),
    );
    final slots = await storage.listSlots();
    expect(slots[0].partyName, 'Sneaky');
    expect(slots[0].partyLevel, 9);
  });

  test('an unreadable slot is not cached and stays corrupt', () async {
    await prefs.setString('idle_party_save_slot_4', '{not json');
    final first = await storage.listSlots();
    final parses = storage.debugSummaryParses;
    final second = await storage.listSlots();
    expect(first[4].corrupt, isTrue);
    expect(second[4].corrupt, isTrue);
    expect(storage.debugSummaryParses, parses + 1);
  });
}
