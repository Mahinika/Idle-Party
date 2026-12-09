import '../models/hero.dart';
import '../models/loot.dart';
import 'film_capture_gate.dart';

/// In-memory capture toggles. Lives in core so prod code can read flags without
/// importing `lib/capture/`. Capture entry sets these; never saved.
class FilmRuntime {
  FilmRuntime._();

  static bool suppressPersist = false;
  static bool hudHidden = false;
  static int critMode = 0;
  static double timeScale = 1.0;
  static bool lockOnBoss = false;
  static double zoomColsDelta = 0;
  static bool invulnerableParty = false;
  static bool winnableParty = true;
  static LootRarity burstRarity = LootRarity.legendary;
  static int burstCount = 0;
  static int? sceneSeed;
  static String sceneZoneId = 'sandy';

  /// Party level for the next scene. Null means max level (a strong party).
  /// A low value films the "level 1" half of a before/after clip.
  static int? sceneHeroLevel;

  /// Name of the last preset applied over HTTP or the panel (for `/status`).
  static String? presetName;

  /// Boss kills since launch. The Shorts recorder cuts on the change, so a
  /// boss that dies between two `/status` polls still counts.
  static int bossKills = 0;

  /// Fast-forward (4×) until the boss is down to [rushBossHpFrac] of its
  /// health, then play at [timeScale] so the kill itself looks normal and the
  /// recorder does not wait a minute for it.
  static bool rushToPayoff = false;
  static const double rushBossHpFrac = 0.25;
  static const double rushScale = 4.0;

  static void reset() {
    suppressPersist = false;
    hudHidden = false;
    critMode = 0;
    timeScale = 1.0;
    lockOnBoss = false;
    zoomColsDelta = 0;
    invulnerableParty = false;
    winnableParty = true;
    burstRarity = LootRarity.legendary;
    burstCount = 0;
    sceneSeed = null;
    sceneZoneId = 'sandy';
    sceneHeroLevel = null;
    presetName = null;
    bossKills = 0;
    rushToPayoff = false;
  }

  static List<LootDrop> takeBurstDrops({
    required int battleNumber,
    required int ascensionLevel,
    required String dungeonId,
    required List<PartyHero> party,
    required List<LootDrop> Function({
      required int count,
      required LootRarity rarity,
      required int battleNumber,
      required int ascensionLevel,
      required String dungeonId,
      required List<PartyHero> party,
    })
    roll,
  }) {
    if (!filmCaptureActive || burstCount <= 0) return const [];
    final n = burstCount;
    burstCount = 0;
    return roll(
      count: n,
      rarity: burstRarity,
      battleNumber: battleNumber,
      ascensionLevel: ascensionLevel,
      dungeonId: dungeonId,
      party: party,
    );
  }
}
