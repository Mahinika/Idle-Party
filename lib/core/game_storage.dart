import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'save_codec.dart';
import 'flutter_test_env_stub.dart'
    if (dart.library.io) 'flutter_test_env_io.dart'
    as test_env;

import '../models/dungeon_def.dart';
import 'debug_play_log.dart';
import 'crash_report.dart';
import 'game_logic.dart';
import 'game_state.dart';
import 'save_needs_update.dart';

/// One of the five title-screen save files.
class SaveSlotSummary {
  const SaveSlotSummary({
    required this.index,
    this.partyName,
    this.zoneName,
    this.ascensionLevel,
    this.partyLevel,
    this.corrupt = false,
  });

  final int index;
  final String? partyName;
  final String? zoneName;
  final int? ascensionLevel;
  final int? partyLevel;
  final bool corrupt;

  bool get occupied => partyName != null || corrupt;

  String get label => 'SAVE ${index + 1}';

  /// Zone, party level, and Ascend level for the title row.
  String? get detail {
    if (!occupied || corrupt) return null;
    final bits = <String>[zoneName ?? 'Sandy Caverns'];
    if (partyLevel != null) bits.add('Lv $partyLevel');
    if ((ascensionLevel ?? 0) > 0) bits.add('AL $ascensionLevel');
    return bits.join(' · ');
  }

  static SaveSlotSummary empty(int index) => SaveSlotSummary(index: index);

  static SaveSlotSummary unreadable(int index) =>
      SaveSlotSummary(index: index, corrupt: true);

  static SaveSlotSummary fromState(int index, GameState? state) {
    if (state == null) return empty(index);
    return SaveSlotSummary(
      index: index,
      partyName: state.partyName,
      zoneName: DungeonCatalog.byId(state.dungeonId).name,
      ascensionLevel: state.ascensionLevel,
      partyLevel: GameLogic.partyMeanLevel(state),
    );
  }

  /// Lightweight read so the title can list slots without a full migrate.
  static SaveSlotSummary fromBlob(int index, String raw) =>
      _readBlob(index, raw).summary;

  /// [fromBlob], plus whether the full migrate parsed the blob. Only a
  /// clean parse is safe to cache: a failed one can note a save refusal
  /// ([GameLogic.takeSaveRefusal]) that a later caller still expects.
  static ({SaveSlotSummary summary, bool clean}) _readBlob(
    int index,
    String raw,
  ) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return (summary: unreadable(index), clean: false);
      final json = Map<String, dynamic>.from(decoded);
      final full = _partyLevelFromJsonFull(json);
      final level = full ?? _partyLevelFromJsonLegacy(json);
      final dungeonId = json['dungeonId'] as String? ?? 'sandy';
      final name = json['partyName'];
      return (
        summary: SaveSlotSummary(
          index: index,
          partyName: name is String && name.trim().isNotEmpty
              ? name.trim()
              : 'The Party',
          zoneName: DungeonCatalog.byId(dungeonId).name,
          ascensionLevel: (json['ascensionLevel'] as num?)?.toInt() ?? 0,
          partyLevel: level,
        ),
        clean: full != null,
      );
    } catch (_) {
      return (summary: unreadable(index), clean: false);
    }
  }

  /// Active-party mean for the title row. Uses the same migrate path as play
  /// ([GameLogic.stateFromJson]) so labels match the fight party. Display only.
  static int partyLevelFromJson(Map<String, dynamic> json) =>
      _partyLevelFromJsonFull(json) ?? _partyLevelFromJsonLegacy(json);

  static int? _partyLevelFromJsonFull(Map<String, dynamic> json) {
    try {
      final state = GameLogic.stateFromJson(json);
      return GameLogic.partyMeanLevel(state);
    } catch (_) {
      return null;
    }
  }

  static int _partyLevelFromJsonLegacy(Map<String, dynamic> json) {
    final roster = json['heroRoster'];
    final levels = <String, int>{};
    if (roster is List) {
      for (final hero in roster) {
        if (hero is! Map) continue;
        final level = hero['level'];
        final id = hero['id'];
        if (level is! num || id is! String || id.isEmpty) continue;
        levels[id] = level.toInt();
      }
    }
    final active = json['activeHeroIds'];
    final picked = <int>[];
    if (active is List) {
      for (final id in active) {
        if (id is! String || id.isEmpty) continue;
        final level = levels[id];
        if (level != null) picked.add(level);
      }
    }
    final values = picked.isNotEmpty
        ? picked
        : levels.values.toList(growable: false);
    if (values.isEmpty) return 1;
    final level =
        values.fold<int>(0, (sum, value) => sum + value) ~/ values.length;
    return level < 1 ? 1 : level;
  }
}

/// Persist / load [GameState] blobs (SharedPreferences or in-memory for tests).
abstract class GameStorage {
  static const int slotCount = 5;
  static const String displacedKey = 'idle_party_displaced_save';
  static const String stagingKey = 'idle_party_save_staging';
  static const String holdKey = 'idle_party_save_hold';
  static const String journalKey = 'idle_party_save_journal';
  static const String mirrorKey = 'idle_party_save_v2';
  static const String previousSlotPrefix = 'idle_party_save_prev_';

  /// Device-level JSON list of consumable purchase ids already granted in
  /// any save slot. Outside the slots, so a Play replay of an unconsumed
  /// pack cannot pay again in another slot or a new game.
  static const String grantedPurchasesKey = 'idle_party_granted_purchase_ids';

  static String previousKeyFor(int slot) => '$previousSlotPrefix$slot';
  static const String legacyMirrorKey = 'idle_party_save_v1';
  static const String mirrorCorruptKey = 'idle_party_save_v2_corrupt';

  static String slotCorruptKey(int slot) =>
      'idle_party_save_slot_${slot}_corrupt';

  /// Where the previous quarantined copy goes when [key] is quarantined
  /// again. At most two quarantined copies are kept per key.
  static String olderCopyKey(String key) => '${key}_older';

  /// Slot 0 keeps the original key so a file written before the keys were
  /// split still resolves. An early build also stored every slot's journal
  /// under these unsuffixed names. The selected slot is not the owner.
  /// [SaveSwap] copies an older journal onto another slot only when that
  /// slot's saved bytes are the only match. A journal this build writes
  /// names its slot. A missing file is not that proof.
  static String displacedKeyFor(int slot) =>
      slot <= 0 ? displacedKey : '${displacedKey}_$slot';

  static String stagingKeyFor(int slot) =>
      slot <= 0 ? stagingKey : '${stagingKey}_$slot';

  static String holdKeyFor(int slot) =>
      slot <= 0 ? holdKey : '${holdKey}_$slot';

  static String journalKeyFor(int slot) =>
      slot <= 0 ? journalKey : '${journalKey}_$slot';

  /// Active slot (the save Continue / autosave uses).
  int get activeSlotIndex;

  /// True after a slot commit returned false or threw. The platform map may
  /// already show the rejected bytes. A later read of that map is not a
  /// successful save, and a duplicate purchase must not be acknowledged
  /// while this is set. Cleared only by a slot commit that returns true.
  bool get hasUnprovenWrite;

  Future<GameState?> load();

  /// False when the active-slot commit did not return true. A thrown error
  /// is a failed write too. A later reload is not proof: the platform map
  /// can already show a commit that returned false. A mirror write that
  /// fails after the slot commit returned true does not fail this call.
  Future<bool> save(GameState state);

  /// Copies [state] beside the live slot. Autosave does not call this.
  Future<bool> snapshotActiveSlot(GameState state) async => false;

  /// Raw JSON of the active slot's previous copy (RESTORE PREVIOUS). Null
  /// when there is none. Does not touch the live slot.
  Future<String?> loadPreviousRaw() async => null;

  /// Replaces the active slot's previous copy. Null or empty clears it.
  /// False when the bytes did not land, or while a slot commit is unproven.
  Future<bool> writePreviousRaw(String? json) async => false;

  /// Drops the previous copy kept for [index]. A new party in that slot
  /// must not be able to restore the party that was there before.
  Future<bool> clearPreviousSlot(int index) async => true;

  /// The Android Auto Backup copy of [index], as last mirrored by [save].
  /// Null when there is none or the platform has no backup file.
  Future<String?> loadDeviceBackup(int index) async => null;

  /// While [hold] is true, [save] does not mirror into the Auto Backup
  /// files. Boot holds it while a restored backup has not been offered.
  void holdDeviceBackupMirror(bool hold) {}

  /// True when the active slot has a persisted blob.
  Future<bool> hasSave();

  Future<void> clear();

  Future<List<SaveSlotSummary>> listSlots();

  Future<void> setActiveSlot(int index);

  Future<GameState?> loadSlot(int index);

  /// Deletes one slot and its restore-previous snapshot. False when a
  /// delete did not commit; the slot may then still hold its party.
  Future<bool> clearSlot(int index);

  /// JSON kept when a cloud restore replaces the active slot. Not a sixth slot.
  /// An empty string clears it.
  Future<bool> keepDisplacedSave(String json);

  Future<String?> loadDisplacedSave();

  /// Raw active-slot JSON, without migrating it into a [GameState].
  Future<String?> loadActiveRaw();

  /// Raw JSON for one slot. Recovery of a slot that is not active uses this.
  Future<String?> loadSlotRaw(int index);

  /// True when a slot does not parse, or an empty active file still has a
  /// mirror or a quarantined copy. Does not delete anything.
  Future<bool> hasUnadoptedCopy();

  /// Writes [json] as the active slot. False when the bytes did not land.
  Future<bool> writeActiveRaw(String json);

  /// Writes [json] into [index] without changing which slot is selected.
  ///
  /// A journal replay uses this so the selected slot is not the owner.
  /// False when the bytes did not land. While a slot commit is unproven
  /// this returns false and writes nothing: a successful commit of any
  /// key would flush the rejected party.
  Future<bool> writeSlotRaw(int index, String json);

  /// Try again to put back the bytes from a slot commit that returned
  /// false. True when nothing is unproven, or when that restore commit
  /// returns true. Does not move the selected slot and does not treat a
  /// rejected party as saved.
  Future<bool> retryUnprovenRestore();

  /// Side file (device copy, staging, journal). Null [json] deletes it.
  Future<String?> loadExtra(String key);

  Future<bool> writeExtra(String key, String? json);

  /// Replace the Dart cache from the platform map. That map is not the
  /// file: a commit can update it and still return false. Callers must
  /// not treat a matching reload as a durable write.
  Future<void> reloadDurable();
}

/// Thrown by the in-memory store to simulate a process death after durable
/// bytes changed and before the caller observed success. This is not a real
/// process kill.
class SimulatedSaveKill implements Exception {
  const SimulatedSaveKill();
}

class SharedPreferencesGameStorage implements GameStorage {
  /// Non-empty only for the Android `capture` flavor ([CaptureSaveKeys.prefix]).
  SharedPreferencesGameStorage({
    SharedPreferences? preferences,
    this.prefsKeyPrefix = '',
  }) : _preferences = preferences;

  final SharedPreferences? _preferences;
  final String prefsKeyPrefix;

  String get _saveKey => '$prefsKeyPrefix${GameStorage.mirrorKey}';
  String get _legacySaveKey => '$prefsKeyPrefix${GameStorage.legacyMirrorKey}';
  String get _corruptSaveKey => '$prefsKeyPrefix${GameStorage.mirrorCorruptKey}';
  String get _activeKey => '${prefsKeyPrefix}idle_party_active_slot';
  String get _slotsReadyKey => '${prefsKeyPrefix}idle_party_slots_ready';
  int _active = 0;
  bool _unprovenWrite = false;
  int? _unprovenSlot;
  String? _unprovenPrevious;
  bool _unprovenMissing = false;

  void _noteUnproven(int slot, String? previous) {
    _unprovenWrite = true;
    _unprovenSlot = slot;
    _unprovenPrevious = previous;
    _unprovenMissing = previous == null;
  }

  void _clearUnproven() {
    _unprovenWrite = false;
    _unprovenSlot = null;
    _unprovenPrevious = null;
    _unprovenMissing = false;
  }

  @override
  bool get hasUnprovenWrite => _unprovenWrite;

  /// Whether a slot's bytes import, kept for the exact bytes it was read from.
  final Map<int, ({String raw, bool readable})> _readableCache = {};

  int _readableParses = 0;

  /// Full save parses run for the title list and the unadopted-copy probe.
  @visibleForTesting
  int get debugSlotParseCount => debugSummaryParses + _readableParses;

  Future<SharedPreferences> get _prefs async =>
      _preferences ?? SharedPreferences.getInstance();

  String _slotKey(int index) => '${prefsKeyPrefix}idle_party_save_slot_$index';

  String _prefsKey(String bare) => '$prefsKeyPrefix$bare';

  @override
  int get activeSlotIndex => _active;

  Future<void> _prepare(SharedPreferences prefs) async {
    if (prefs.getBool(_slotsReadyKey) != true) {
      final hasSlot = List<int>.generate(GameStorage.slotCount, (i) => i).any((
        i,
      ) {
        final raw = prefs.getString(_slotKey(i));
        return raw != null && raw.isNotEmpty;
      });
      if (!hasSlot) {
        final rawV2 = prefs.getString(_saveKey);
        final rawV1 = prefs.getString(_legacySaveKey);
        final raw = (rawV2 != null && rawV2.isNotEmpty) ? rawV2 : rawV1;
        if (raw != null && raw.isNotEmpty) {
          final wroteSlot = await prefs.setString(_slotKey(0), raw);
          final wroteActive = await prefs.setInt(_activeKey, 0);
          // A false commit must not mark the phone migrated. The next boot
          // still sees the legacy blob and tries the copy again.
          if (!wroteSlot || !wroteActive) return;
        }
      } else if (prefs.getInt(_activeKey) == null) {
        // The slot string landed and the active index did not. Retry that
        // write before calling the phone migrated.
        final wroteActive = await prefs.setInt(_activeKey, 0);
        if (!wroteActive) return;
      }
      await prefs.setBool(_slotsReadyKey, true);
    }
    _active = (prefs.getInt(_activeKey) ?? 0).clamp(
      0,
      GameStorage.slotCount - 1,
    );
  }

  int _clampSlot(int index) => index.clamp(0, GameStorage.slotCount - 1);

  Future<GameState?> _readBlob(
    SharedPreferences prefs,
    String key,
    String raw,
  ) async {
    try {
      return GameLogic.stateFromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on SaveNeedsAppUpdate {
      // A newer build wrote this file. Leave every copy where it is.
      return null;
    } catch (e, st) {
      CrashReport.recordNonFatal(e, st, reason: 'game_storage:load');
      DebugPlayLog.event('save', 'load failed (quarantined): $e');
      if (kDebugMode) debugPrint('save load failed (quarantined): $e\n$st');
      final rawV2 = prefs.getString(_saveKey);
      final rawV1 = prefs.getString(_legacySaveKey);
      if (rawV2 != null &&
          rawV2.isNotEmpty &&
          rawV1 != null &&
          rawV1.isNotEmpty &&
          raw == rawV2) {
        try {
          final recovered = GameLogic.stateFromJson(
            jsonDecode(rawV1) as Map<String, dynamic>,
          );
          if (!await _copyAside(prefs, _corruptSaveKey, raw)) {
            throw StateError('unreadable save was left in place');
          }
          final dropped = await prefs.remove(_saveKey);
          final replaced = await prefs.setString(
            key,
            jsonEncode(recovered.toJson()),
          );
          if (!dropped || !replaced) {
            throw StateError('legacy recovery did not commit');
          }
          DebugPlayLog.event('save', 'recovered from legacy v1');
          debugPrint('save load recovered from legacy v1 after corrupt v2');
          return recovered;
        } catch (e2, st2) {
          if (e2 is StateError) rethrow;
          debugPrint('legacy v1 also failed: $e2\n$st2');
        }
      }
      final corruptKey = raw == rawV2 ? _corruptSaveKey : '${key}_corrupt';
      // The original stays until the protective copy has committed.
      // A false or thrown copy must not reach remove().
      if (!await _copyAside(prefs, corruptKey, raw)) {
        throw StateError('unreadable save was left in place');
      }
      final dropped = await prefs.remove(key);
      final mirrorDropped = raw == rawV2 ? await prefs.remove(_saveKey) : true;
      final legacyDropped = raw == rawV1
          ? await prefs.remove(_legacySaveKey)
          : true;
      if (!dropped || !mirrorDropped || !legacyDropped) {
        throw StateError('unreadable save was left in place');
      }
      return null;
    }
  }

  Future<GameState?> _readSlot(SharedPreferences prefs, int index) async {
    final key = _slotKey(_clampSlot(index));
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    return _readBlob(prefs, key, raw);
  }

  @override
  Future<GameState?> load() async {
    final prefs = await _prefs;
    await _prepare(prefs);
    return _readSlot(prefs, _active);
  }

  @override
  Future<GameState?> loadSlot(int index) async {
    final prefs = await _prefs;
    await _prepare(prefs);
    return _readSlot(prefs, index);
  }

  /// False when the copy did not commit, including a throw. Does not remove
  /// the original. A different copy already under [key] moves to
  /// [GameStorage.olderCopyKey] first, so a second quarantine of the same
  /// slot does not erase the first.
  Future<bool> _copyAside(
    SharedPreferences prefs,
    String key,
    String raw,
  ) async {
    try {
      final earlier = prefs.getString(key);
      if (earlier != null && earlier.isNotEmpty && earlier != raw) {
        final kept = await prefs.setString(
          GameStorage.olderCopyKey(key),
          earlier,
        );
        if (!kept) return false;
      }
      return await prefs.setString(key, raw);
    } catch (error, stack) {
      debugPrint('quarantine copy failed: $error\n$stack');
      return false;
    }
  }

  @override
  Future<bool> save(GameState state) async {
    final prefs = await _prefs;
    await _prepare(prefs);
    final raw = await encodeGameJson(state.toJson());
    final slotKey = _slotKey(_active);
    final previous = prefs.getString(slotKey);
    // Each Android commit rewrites the whole preferences file. Bytes that
    // already sit in the slot and the mirror were proven by an earlier
    // commit (nothing is unproven), so writing them again only costs disk.
    if (!_unprovenWrite &&
        previous == raw &&
        prefs.getString(_saveKey) == raw) {
      return true;
    }
    _dropSummary(_active);
    // commit() updates the native map before it reports the disk result.
    // A false return is not retried by reading that map back.
    bool slotOk;
    try {
      slotOk = await prefs.setString(slotKey, raw);
    } catch (error, stack) {
      _noteUnproven(_active, previous);
      debugPrint('save slot commit threw: $error\n$stack');
      rethrow;
    }
    if (!slotOk) {
      _noteUnproven(_active, previous);
      // Put the previous bytes back into the map before any later commit.
      // Android writes the whole map, so a later successful key would
      // otherwise flush the rejected party.
      try {
        final restored = previous == null
            ? await prefs.remove(slotKey)
            : await prefs.setString(slotKey, previous);
        if (restored) _clearUnproven();
      } catch (error, stack) {
        debugPrint('save restore after a false commit failed: $error\n$stack');
      }
      return false;
    }
    try {
      final mirrorOk =
          prefs.getString(_saveKey) == raw ||
          await prefs.setString(_saveKey, raw);
      if (!mirrorOk) {
        debugPrint('save mirror was not committed');
      }
    } catch (error, stack) {
      debugPrint('save mirror failed: $error\n$stack');
    }
    _clearUnproven();
    if (!_backupMirrorHeld) unawaited(_mirrorBackupFile(_active, raw));
    return true;
  }

  static const _backupChannel = MethodChannel('idle_party/screen');

  bool _backupMirrorHeld = false;

  @override
  void holdDeviceBackupMirror(bool hold) {
    _backupMirrorHeld = hold;
  }

  /// Under `flutter test` an unmocked platform channel never answers inside
  /// a widget test's fake clock, so the boot scan would hang. Tests that mock
  /// the backup channel turn this on.
  @visibleForTesting
  static bool debugReadDeviceBackupInTests = false;

  @override
  Future<String?> loadDeviceBackup(int index) async {
    if (test_env.inFlutterTestProcess() && !debugReadDeviceBackupInTests) {
      return null;
    }
    try {
      final raw = await _backupChannel.invokeMethod<String>(
        'readSaveBackup',
        {'slot': _clampSlot(index)},
      );
      if (raw == null || raw.isEmpty) return null;
      return raw;
    } catch (_) {
      // Tests and web have no Android backup file.
      return null;
    }
  }

  Future<void> _mirrorBackupFile(int slot, String raw) async {
    try {
      await _backupChannel.invokeMethod<bool>('writeSaveBackup', {
        'slot': slot,
        'json': raw,
      });
    } catch (_) {
      // Tests and web have no Android backup file.
    }
  }

  @override
  Future<bool> snapshotActiveSlot(GameState state) async {
    // An optional copy. A successful commit would flush a rejected party.
    if (_unprovenWrite) return false;
    final prefs = await _prefs;
    await _prepare(prefs);
    final raw = await encodeGameJson(state.toJson());
    return prefs.setString(
      _prefsKey(GameStorage.previousKeyFor(_active)),
      raw,
    );
  }

  @override
  Future<String?> loadPreviousRaw() async {
    final prefs = await _prefs;
    await _prepare(prefs);
    final raw = prefs.getString(_prefsKey(GameStorage.previousKeyFor(_active)));
    if (raw == null || raw.isEmpty) return null;
    return raw;
  }

  @override
  Future<bool> writePreviousRaw(String? json) async {
    // A successful commit writes every key. A rejected slot string may
    // still be the only copy in the map.
    if (_unprovenWrite) return false;
    final prefs = await _prefs;
    await _prepare(prefs);
    final key = _prefsKey(GameStorage.previousKeyFor(_active));
    if (json == null || json.isEmpty) return prefs.remove(key);
    return prefs.setString(key, json);
  }

  @override
  Future<bool> clearPreviousSlot(int index) async {
    if (_unprovenWrite) return false;
    final prefs = await _prefs;
    await _prepare(prefs);
    return prefs.remove(
      _prefsKey(GameStorage.previousKeyFor(_clampSlot(index))),
    );
  }

  @override
  Future<bool> retryUnprovenRestore() async {
    if (!_unprovenWrite) return true;
    final slot = _unprovenSlot;
    if (slot == null) return false;
    final prefs = await _prefs;
    final key = _slotKey(slot);
    final restored = _unprovenMissing
        ? await prefs.remove(key)
        : await prefs.setString(key, _unprovenPrevious!);
    if (!restored) return false;
    _clearUnproven();
    return true;
  }

  @override
  Future<bool> hasSave() async {
    final prefs = await _prefs;
    await _prepare(prefs);
    final raw = prefs.getString(_slotKey(_active));
    return raw != null && raw.isNotEmpty;
  }

  @override
  Future<void> clear() => clearSlot(_active);

  @override
  Future<bool> clearSlot(int index) async {
    // A delete that commits writes the whole map, including a rejected party.
    if (_unprovenWrite) return false;
    final prefs = await _prefs;
    await _prepare(prefs);
    final slot = _clampSlot(index);
    final key = _slotKey(slot);
    final raw = prefs.getString(key);
    _dropSummary(slot);
    // The snapshot goes first. A restore-previous must not bring back an
    // erased party, and a failure here leaves the slot as it was.
    final previousKey = _prefsKey(GameStorage.previousKeyFor(slot));
    if (prefs.getString(previousKey) != null &&
        !await prefs.remove(previousKey)) {
      return false;
    }
    if (!await prefs.remove(key)) return false;
    if (raw != null && raw == prefs.getString(_saveKey)) {
      if (!await prefs.remove(_saveKey)) {
        debugPrint('erase: legacy mirror was not removed');
      }
    }
    return true;
  }

  @override
  Future<void> setActiveSlot(int index) async {
    final prefs = await _prefs;
    await _prepare(prefs);
    final slot = _clampSlot(index);
    // A successful commit writes every key. Skip it while a rejected
    // string may still be the only copy in the map. Leave the index on
    // the durable slot: the next prepare would undo a memory-only change
    // and the following save would write this party over the other file.
    if (_unprovenWrite) {
      return;
    }
    _active = slot;
    await prefs.setInt(_activeKey, _active);
  }

  @override
  Future<List<SaveSlotSummary>> listSlots() async {
    final prefs = await _prefs;
    await _prepare(prefs);
    return [
      for (var i = 0; i < GameStorage.slotCount; i++)
        _summary(i, prefs.getString(_slotKey(i))),
    ];
  }

  /// Last summary per slot and the exact bytes it was read from. The title
  /// list is read several times during boot and after save actions; each
  /// miss runs a full migrate of that slot. A hit needs the same bytes
  /// (identity first, then string equality), so any write is seen even if
  /// it bypassed this class. Writes and clears below also drop the entry.
  final List<({String raw, SaveSlotSummary summary})?> _summaries =
      List<({String raw, SaveSlotSummary summary})?>.filled(
        GameStorage.slotCount,
        null,
      );

  void _dropSummary(int slot) {
    if (slot >= 0 && slot < _summaries.length) _summaries[slot] = null;
  }

  @visibleForTesting
  int debugSummaryParses = 0;

  SaveSlotSummary _summary(int index, String? raw) {
    if (raw == null || raw.isEmpty) {
      _summaries[index] = null;
      return SaveSlotSummary.empty(index);
    }
    final hit = _summaries[index];
    if (hit != null && (identical(hit.raw, raw) || hit.raw == raw)) {
      return hit.summary;
    }
    debugSummaryParses++;
    final read = SaveSlotSummary._readBlob(index, raw);
    _summaries[index] = read.clean ? (raw: raw, summary: read.summary) : null;
    return read.summary;
  }

  bool _slotReadable(int index, String raw) {
    final cached = _readableCache[index];
    if (cached != null && (identical(cached.raw, raw) || cached.raw == raw)) {
      return cached.readable;
    }
    _readableParses++;
    final readable =
        GameLogic.importSaveJson(raw, keepCombatRandom: true) != null;
    // Only a good read is remembered. A failed one is probed again, so a
    // fixed build or a transient error is not stuck behind the gate.
    if (readable) {
      _readableCache[index] = (raw: raw, readable: true);
    } else {
      _readableCache.remove(index);
    }
    return readable;
  }

  @override
  Future<bool> keepDisplacedSave(String json) => writeExtra(
    GameStorage.displacedKeyFor(_active),
    json.isEmpty ? null : json,
  );

  @override
  Future<String?> loadDisplacedSave() =>
      loadExtra(GameStorage.displacedKeyFor(_active));

  @override
  Future<String?> loadActiveRaw() => loadSlotRaw(_active);

  @override
  Future<String?> loadSlotRaw(int index) async {
    final prefs = await _prefs;
    await _prepare(prefs);
    final raw = prefs.getString(_slotKey(_clampSlot(index)));
    if (raw == null || raw.isEmpty) return null;
    return raw;
  }

  @override
  Future<bool> hasUnadoptedCopy() async {
    final prefs = await _prefs;
    await _prepare(prefs);
    bool filled(String? raw) => raw != null && raw.isNotEmpty;
    final activeRaw = prefs.getString(_slotKey(_active));
    if (!filled(activeRaw) &&
        (filled(prefs.getString(_saveKey)) ||
            filled(prefs.getString(_legacySaveKey)))) {
      return true;
    }
    if (filled(prefs.getString(_corruptSaveKey))) return true;
    for (var i = 0; i < GameStorage.slotCount; i++) {
      if (filled(prefs.getString(_prefsKey(GameStorage.slotCorruptKey(i))))) {
        return true;
      }
      final raw = prefs.getString(_slotKey(i));
      if (filled(raw) && !_slotReadable(i, raw!)) {
        return true;
      }
    }
    return false;
  }

  @override
  Future<bool> writeActiveRaw(String json) async {
    final prefs = await _prefs;
    await _prepare(prefs);
    final slotKey = _slotKey(_active);
    final previous = prefs.getString(slotKey);
    _dropSummary(_active);
    // Same bookkeeping as [save]: a false or thrown slot commit is unproven
    // until the previous bytes are put back by a commit that returns true.
    bool slotOk;
    try {
      slotOk = await prefs.setString(slotKey, json);
    } catch (error, stack) {
      _noteUnproven(_active, previous);
      debugPrint('writeActiveRaw slot commit threw: $error\n$stack');
      rethrow;
    }
    if (!slotOk) {
      _noteUnproven(_active, previous);
      // The map already holds the rejected bytes. Put the previous party
      // back before any later commit flushes the whole map.
      try {
        final restored = previous == null
            ? await prefs.remove(slotKey)
            : await prefs.setString(slotKey, previous);
        if (restored) _clearUnproven();
      } catch (error, stack) {
        debugPrint(
          'writeActiveRaw restore after a false commit failed: $error\n$stack',
        );
      }
      return false;
    }
    final previousMirror = prefs.getString(_saveKey);
    final mirrorOk = await prefs.setString(_saveKey, json);
    if (!mirrorOk) {
      try {
        if (previousMirror == null) {
          await prefs.remove(_saveKey);
        } else {
          await prefs.setString(_saveKey, previousMirror);
        }
      } catch (error, stack) {
        debugPrint(
          'writeActiveRaw mirror restore after a false commit failed: $error\n$stack',
        );
      }
      return false;
    }
    await prefs.reload();
    return prefs.getString(slotKey) == json &&
        prefs.getString(_saveKey) == json;
  }

  @override
  Future<bool> writeSlotRaw(int index, String json) async {
    final slot = _clampSlot(index);
    // Checked before the active-slot branch: any commit that succeeds
    // writes the whole map, including a rejected party.
    if (_unprovenWrite) return false;
    if (slot == _active) return writeActiveRaw(json);
    final prefs = await _prefs;
    await _prepare(prefs);
    final key = _slotKey(slot);
    _dropSummary(slot);
    final wrote = await prefs.setString(key, json);
    if (!wrote) return false;
    await prefs.reload();
    return prefs.getString(key) == json;
  }

  @override
  Future<String?> loadExtra(String key) async {
    final prefs = await _prefs;
    final k = _prefsKey(key);
    final raw = prefs.getString(k);
    if (raw == null || raw.isEmpty) return null;
    return raw;
  }

  @override
  Future<bool> writeExtra(String key, String? json) async {
    final prefs = await _prefs;
    final k = _prefsKey(key);
    if (json == null || json.isEmpty) {
      final removed = await prefs.remove(k);
      if (!removed) return false;
      await prefs.reload();
      return prefs.getString(k) == null;
    }
    final wrote = await prefs.setString(k, json);
    if (!wrote) return false;
    await prefs.reload();
    return prefs.getString(k) == json;
  }

  @override
  Future<void> reloadDurable() async {
    final prefs = await _prefs;
    await prefs.reload();
    await _prepare(prefs);
  }
}

class InMemoryGameStorage implements GameStorage {
  InMemoryGameStorage([GameState? state]) {
    if (state != null) {
      _slots[0] = state;
      _activeRaw = GameLogic.exportSaveJson(state);
      _slotRaw[0] = _activeRaw;
    }
  }

  final List<GameState?> _slots = List<GameState?>.filled(
    GameStorage.slotCount,
    null,
  );
  final List<String?> _slotRaw = List<String?>.filled(
    GameStorage.slotCount,
    null,
  );
  int _active = 0;
  bool _unprovenWrite = false;
  String? _activeRaw;
  final Map<String, String> _extras = <String, String>{};

  /// Test seam. The next raw or active write waits on this, once.
  Future<void>? pauseBeforeNextWrite;

  /// Test seam. The next active-slot write fails and does not change bytes.
  bool failNextActiveWrite = false;

  /// In-process test seam. The next [save] throws before any byte changes.
  /// This is not an operating-system kill.
  bool throwNextActiveWrite = false;

  /// In-process test seam. The next [save] writes the bytes, then returns
  /// false. This is a landed-but-rejected setter, not an OS kill.
  bool landThenFailSave = false;

  /// Test seam. After this many successful [save] calls, later saves return
  /// false and do not change bytes. Armed by [armFailAfterSuccessfulSaves].
  int? failAfterSuccessfulSaves;

  int _savesSinceArm = 0;

  void armFailAfterSuccessfulSaves(int successes) {
    failAfterSuccessfulSaves = successes;
    _savesSinceArm = 0;
  }

  /// Test seam. Plants active bytes without parsing. A malformed plant
  /// leaves the slot unreadable so recovery can fail closed.
  void debugPlantActiveRaw(String raw) {
    _activeRaw = raw;
    _slotRaw[_active] = raw;
    _slots[_active] = GameLogic.importSaveJson(raw);
    if (_diskSplit) _disk['\u0000active'] = raw;
  }

  /// Test seam. The next N side-file writes fail and do not change bytes.
  /// This counts attempts from now, not the Nth successful write.
  int failNextExtraWrites = 0;

  /// Test seam. When this returns true the side-file write fails once.
  bool Function(String key, String? value)? failExtraWhen;

  /// Test seam. 1-based. That side-file attempt returns false and does not
  /// change bytes. An in-process fault, not an operating-system kill.
  int? failNthExtraWrite;

  /// Test seam. 1-based. That side-file attempt throws before the bytes change.
  /// An in-process fault, not an operating-system kill.
  int? throwBeforeNthExtraWrite;

  /// Test seam. 1-based. That side-file attempt lands, then throws.
  /// An in-process fault, not an operating-system kill.
  int? throwAfterNthExtraWrite;

  int _extraWriteOrdinal = 0;

  /// Arms one simulated side-file cut and starts the count at the next write.
  /// At most one of [failAt], [throwBefore], and [throwAfter] should be set.
  void armExtraWriteCut({int? failAt, int? throwBefore, int? throwAfter}) {
    _extraWriteOrdinal = 0;
    failNthExtraWrite = failAt;
    throwBeforeNthExtraWrite = throwBefore;
    throwAfterNthExtraWrite = throwAfter;
  }

  /// Drops a cut armed by [armExtraWriteCut] so the next write is honest.
  void clearExtraWriteCut() {
    failNthExtraWrite = null;
    throwBeforeNthExtraWrite = null;
    throwAfterNthExtraWrite = null;
  }

  /// Test seam. A failed write updates the cache and leaves durable bytes.
  /// Models shared_preferences, which updates its map before the platform
  /// returns. This is a simulation of that cache, not a device.
  bool cacheAheadOnFailedWrite = false;

  /// Test seam. The slot bytes land and the legacy mirror does not.
  /// [writeActiveRaw] returns false. A durable reload still sees the slot.
  bool failNextMirrorWrite = false;

  /// Test seam. Durable active bytes land, then this throws
  /// [SimulatedSaveKill]. Not a real process kill. [bytesAtKill] keeps the
  /// durable map from the moment of the throw, before recovery continues
  /// in this process.
  bool killAfterNextActiveDurableWrite = false;

  /// Durable bytes at the simulated kill, if one was thrown.
  Map<String, String>? bytesAtKill;

  /// Test seam. The next N [reloadDurable] calls throw after the bytes
  /// have already landed. An in-process failure, not a process kill.
  int reloadThrowsRemaining = 0;

  /// Test seam. This many reloads succeed before [reloadThrowsRemaining]
  /// starts. A swap reloads before cleanup; the throw has to land after
  /// the parties are already in place.
  int skipReloadsBeforeThrow = 0;

  /// Test seam. Deleting this extra key succeeds, then throws.
  /// Models an interrupted cleanup cut.
  String? throwAfterDeletingKey;

  /// Test seam. Set when a write is entered, including one that then waits.
  bool writeEntered = false;

  final Map<String, String> _disk = <String, String>{};
  bool _diskSplit = false;

  void _captureDisk() {
    _disk
      ..clear()
      ..addAll(_extras);
    if (_activeRaw != null) _disk['\u0000active'] = _activeRaw!;
  }

  /// Bytes that would survive a process death. The cache is not included
  /// once a failed write has split it from this map.
  Map<String, String> durableBytes() {
    if (_diskSplit) return Map<String, String>.from(_disk);
    final out = Map<String, String>.from(_extras);
    if (_activeRaw != null) out['\u0000active'] = _activeRaw!;
    return out;
  }

  /// Loads [bytes] from [durableBytes] as a new process would.
  void restoreDurableBytes(Map<String, String> bytes) {
    _diskSplit = false;
    _disk.clear();
    _extras
      ..clear()
      ..addAll(bytes)
      ..remove('\u0000active');
    _activeRaw = bytes['\u0000active'];
    _slotRaw[_active] = _activeRaw;
    final raw = _activeRaw;
    _slots[_active] = raw == null ? null : GameLogic.importSaveJson(raw);
  }

  Future<void> _awaitPause() async {
    writeEntered = true;
    final pause = pauseBeforeNextWrite;
    if (pause == null) return;
    pauseBeforeNextWrite = null;
    await pause;
  }

  int _clampSlot(int index) => index.clamp(0, GameStorage.slotCount - 1);

  @override
  int get activeSlotIndex => _active;

  @override
  bool get hasUnprovenWrite => _unprovenWrite;

  @override
  Future<bool> retryUnprovenRestore() async => !_unprovenWrite;

  @override
  Future<bool> writeSlotRaw(int index, String json) async {
    final slot = _clampSlot(index);
    if (_unprovenWrite) return false;
    if (slot == _active) return writeActiveRaw(json);
    final parsed = GameLogic.importSaveJson(json);
    if (parsed == null) return false;
    _slotRaw[slot] = json;
    _slots[slot] = parsed;
    return true;
  }

  @override
  Future<GameState?> load() async => _slots[_active];

  @override
  Future<GameState?> loadSlot(int index) async => _slots[_clampSlot(index)];

  @override
  Future<bool> save(GameState state) async {
    await _awaitPause();
    if (throwNextActiveWrite) {
      throwNextActiveWrite = false;
      throw StateError('simulated active write failure');
    }
    if (failNextActiveWrite) {
      failNextActiveWrite = false;
      return false;
    }
    if (failAfterSuccessfulSaves != null &&
        _savesSinceArm >= failAfterSuccessfulSaves!) {
      return false;
    }
    _slots[_active] = state;
    _activeRaw = GameLogic.exportSaveJson(state);
    _slotRaw[_active] = _activeRaw;
    if (_diskSplit && _activeRaw != null) _disk['\u0000active'] = _activeRaw!;
    if (failAfterSuccessfulSaves != null) _savesSinceArm++;
    if (landThenFailSave) {
      landThenFailSave = false;
      _unprovenWrite = true;
      return false;
    }
    _unprovenWrite = false;
    if (!backupMirrorHeld) deviceBackups[_active] = _activeRaw!;
    return true;
  }

  final Map<int, String> _previousRaw = {};

  /// Test seam. Android Auto Backup files by slot. [save] mirrors into
  /// this map unless the mirror is held, like the Android file.
  final Map<int, String> deviceBackups = <int, String>{};

  /// Test seam. True while [holdDeviceBackupMirror] holds the mirror.
  bool backupMirrorHeld = false;

  @override
  void holdDeviceBackupMirror(bool hold) {
    backupMirrorHeld = hold;
  }

  @override
  Future<String?> loadDeviceBackup(int index) async {
    final raw = deviceBackups[_clampSlot(index)];
    if (raw == null || raw.isEmpty) return null;
    return raw;
  }

  @override
  Future<bool> snapshotActiveSlot(GameState state) async {
    if (_unprovenWrite) return false;
    final raw = GameLogic.exportSaveJson(state);
    _previousRaw[_active] = raw;
    return true;
  }

  @override
  Future<String?> loadPreviousRaw() async {
    final raw = _previousRaw[_active];
    if (raw == null || raw.isEmpty) return null;
    return raw;
  }

  @override
  Future<bool> writePreviousRaw(String? json) async {
    if (_unprovenWrite) return false;
    if (json == null || json.isEmpty) {
      _previousRaw.remove(_active);
    } else {
      _previousRaw[_active] = json;
    }
    return true;
  }

  @override
  Future<bool> clearPreviousSlot(int index) async {
    if (_unprovenWrite) return false;
    _previousRaw.remove(_clampSlot(index));
    return true;
  }

  @override
  Future<bool> hasSave() async => _slots[_active] != null;

  @override
  Future<void> clear() => clearSlot(_active);

  @override
  Future<bool> clearSlot(int index) async {
    if (_unprovenWrite) return false;
    final slot = _clampSlot(index);
    _previousRaw.remove(slot);
    _slots[slot] = null;
    _slotRaw[slot] = null;
    _previousRaw.remove(slot);
    if (slot == _active) _activeRaw = null;
    return true;
  }

  @override
  Future<void> setActiveSlot(int index) async {
    _active = _clampSlot(index);
    _activeRaw = _slotRaw[_active];
  }

  @override
  Future<List<SaveSlotSummary>> listSlots() async => [
    for (var i = 0; i < GameStorage.slotCount; i++)
      SaveSlotSummary.fromState(i, _slots[i]),
  ];

  @override
  Future<bool> keepDisplacedSave(String json) => writeExtra(
    GameStorage.displacedKeyFor(_active),
    json.isEmpty ? null : json,
  );

  @override
  Future<String?> loadDisplacedSave() =>
      loadExtra(GameStorage.displacedKeyFor(_active));

  @override
  Future<String?> loadActiveRaw() async => _activeRaw;

  @override
  Future<String?> loadSlotRaw(int index) async {
    return _slotRaw[_clampSlot(index)];
  }

  @override
  Future<bool> hasUnadoptedCopy() async {
    bool filled(String? raw) => raw != null && raw.isNotEmpty;
    if (!filled(_activeRaw) &&
        (filled(_extras[GameStorage.mirrorKey]) ||
            filled(_extras[GameStorage.legacyMirrorKey]))) {
      return true;
    }
    if (filled(_extras[GameStorage.mirrorCorruptKey])) return true;
    for (var i = 0; i < GameStorage.slotCount; i++) {
      if (filled(_extras[GameStorage.slotCorruptKey(i)])) return true;
      final raw = _slotRaw[i];
      if (filled(raw) &&
          GameLogic.importSaveJson(raw!, keepCombatRandom: true) == null) {
        return true;
      }
    }
    return false;
  }

  @override
  Future<void> reloadDurable() async {
    if (skipReloadsBeforeThrow > 0) {
      skipReloadsBeforeThrow--;
    } else if (reloadThrowsRemaining > 0) {
      reloadThrowsRemaining--;
      throw StateError('simulated reload failure');
    }
    if (!_diskSplit) return;
    _activeRaw = _disk['\u0000active'];
    _slotRaw[_active] = _activeRaw;
    _extras
      ..clear()
      ..addAll(_disk)
      ..remove('\u0000active');
    final raw = _activeRaw;
    _slots[_active] = raw == null ? null : GameLogic.importSaveJson(raw);
  }

  void _splitBeforeLie() {
    if (_diskSplit) return;
    _captureDisk();
    _diskSplit = true;
  }

  @override
  Future<bool> writeActiveRaw(String json) async {
    await _awaitPause();
    if (failNextActiveWrite) {
      failNextActiveWrite = false;
      if (cacheAheadOnFailedWrite) {
        _splitBeforeLie();
        _activeRaw = json;
        final parsed = GameLogic.importSaveJson(json);
        if (parsed != null) _slots[_active] = parsed;
      }
      return false;
    }
    final parsed = GameLogic.importSaveJson(json);
    if (parsed == null) return false;
    _activeRaw = json;
    _slotRaw[_active] = json;
    _slots[_active] = parsed;
    if (_diskSplit) _disk['\u0000active'] = json;
    if (killAfterNextActiveDurableWrite) {
      killAfterNextActiveDurableWrite = false;
      if (!_diskSplit) {
        _captureDisk();
        _diskSplit = true;
      }
      _disk['\u0000active'] = json;
      bytesAtKill = Map<String, String>.from(_disk);
      throw const SimulatedSaveKill();
    }
    if (failNextMirrorWrite) {
      failNextMirrorWrite = false;
      return false;
    }
    return true;
  }

  @override
  Future<String?> loadExtra(String key) async {
    final raw = _extras[key];
    if (raw == null || raw.isEmpty) return null;
    return raw;
  }

  @override
  Future<bool> writeExtra(String key, String? json) async {
    await _awaitPause();
    _extraWriteOrdinal++;
    final ordinal = _extraWriteOrdinal;
    if (throwBeforeNthExtraWrite != null &&
        ordinal == throwBeforeNthExtraWrite) {
      throwBeforeNthExtraWrite = null;
      throw StateError('simulated extra-write cut before bytes');
    }
    if (failNthExtraWrite != null && ordinal == failNthExtraWrite) {
      failNthExtraWrite = null;
      return false;
    }
    final failWhen = failExtraWhen;
    final targeted = failWhen != null && failWhen(key, json);
    if (failNextExtraWrites > 0 || targeted) {
      if (failNextExtraWrites > 0) failNextExtraWrites--;
      if (cacheAheadOnFailedWrite) {
        _splitBeforeLie();
        if (json == null || json.isEmpty) {
          _extras.remove(key);
        } else {
          _extras[key] = json;
        }
      }
      return false;
    }
    if (json == null || json.isEmpty) {
      _extras.remove(key);
      if (_diskSplit) _disk.remove(key);
      if (throwAfterDeletingKey == key) {
        throwAfterDeletingKey = null;
        throw StateError('simulated cleanup cut');
      }
      _throwIfNthExtraWriteLanded(ordinal);
      return true;
    }
    _extras[key] = json;
    if (_diskSplit) _disk[key] = json;
    _throwIfNthExtraWriteLanded(ordinal);
    return true;
  }

  void _throwIfNthExtraWriteLanded(int ordinal) {
    if (throwAfterNthExtraWrite == null || ordinal != throwAfterNthExtraWrite) {
      return;
    }
    throwAfterNthExtraWrite = null;
    throw StateError('simulated extra-write cut after bytes');
  }
}
