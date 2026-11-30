import '../core/game_storage.dart';
/// SharedPreferences keys for the capture package only (never the Play save).
abstract final class CaptureSaveKeys {
  static const String prefix = 'icap_';

  static String slot(int index) => '${prefix}idle_party_save_slot_$index';
  static const String active = '${prefix}idle_party_active_slot';
  static const String slotsReady = '${prefix}idle_party_slots_ready';
  static const String mirror = '${prefix}mirror';
  static const String legacy = '${prefix}legacy';
  static const String mirrorCorrupt = '${prefix}mirror_corrupt';

  static String displaced(int slot) =>
      slot <= 0 ? '${prefix}displaced' : '${prefix}displaced_$slot';
  static String staging(int slot) =>
      slot <= 0 ? '${prefix}staging' : '${prefix}staging_$slot';
  static String hold(int slot) =>
      slot <= 0 ? '${prefix}hold' : '${prefix}hold_$slot';
  static String journal(int slot) =>
      slot <= 0 ? '${prefix}journal' : '${prefix}journal_$slot';
  static String slotCorrupt(int slot) => '${prefix}slot_${slot}_corrupt';
  static String previous(int slot) => '${prefix}prev_$slot';
}

/// Drop-in [GameStorage] that never touches production prefs keys.
class CaptureGameStorage extends SharedPreferencesGameStorage {
  CaptureGameStorage({super.preferences})
    : super(prefsKeyPrefix: CaptureSaveKeys.prefix);
}