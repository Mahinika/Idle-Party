import '../core/loot_pipeline.dart';
import '../models/hero.dart';
import '../models/loot.dart';
import 'film_capture_build.dart';

/// In-memory film controls. Never serialized to the player save.
class FilmModeSession {
  FilmModeSession._();

  static final FilmModeSession instance = FilmModeSession._();

  bool hudHidden = false;

  /// 0 = hide routine CRIT gutter numbers; 1 = show only large crit payoffs.
  int critMode = 0;

  /// Sim dt multiplier (0.25 slow-mo … 4 fast-forward). Does not change economy.
  double timeScale = 1.0;

  /// Lock camera on living boss (centre, zoom in, max 2×).
  bool lockOnBoss = false;

  /// Optional hero pin; null = party centroid unless [lockOnBoss].
  int? cameraPinHeroIndex;

  /// Extra tile columns subtracted from live framing (zoom in). Capped in UI.
  double zoomColsDelta = 0;

  /// When true, heroes take no damage (boss choreography).
  bool invulnerableParty = false;

  /// When true, use [winnableParty] preset on scene start.
  bool winnableParty = true;

  /// On the next kill(s), spawn this many gear drops at [burstRarity] via [LootPipeline].
  LootRarity burstRarity = LootRarity.legendary;
  int burstCount = 0;

  int? sceneSeed;
  String sceneZoneId = 'sandy';

  void reset() {
    hudHidden = false;
    critMode = 0;
    timeScale = 1.0;
    lockOnBoss = false;
    cameraPinHeroIndex = null;
    zoomColsDelta = 0;
    invulnerableParty = false;
    winnableParty = true;
    burstRarity = LootRarity.legendary;
    burstCount = 0;
    sceneSeed = null;
    sceneZoneId = 'sandy';
  }

  List<LootDrop> takeBurstDrops({
    required int battleNumber,
    required int ascensionLevel,
    required String dungeonId,
    required List<PartyHero> party,
  }) {
    if (!filmCaptureActive || burstCount <= 0) return const [];
    final n = burstCount;
    burstCount = 0;
    return LootPipeline.filmForcedGearDrops(
      count: n,
      rarity: burstRarity,
      battleNumber: battleNumber,
      ascensionLevel: ascensionLevel,
      dungeonId: dungeonId,
      party: party,
    );
  }
}

/// Set while a capture scene is live; durable save/cloud writes are skipped.
class FilmPersistGate {
  static bool suppress = false;
}