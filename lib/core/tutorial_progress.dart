/// Guided-tutorial save. One object per save slot.
///
/// JSON key is [tutorialProgressKey]. Old saves omit it and load as an
/// active existing-player tutorial on step 1. A 1.15.0 build drops unknown
/// keys on save; [ledgerPrefix] inside `seenTips` (a field that build
/// already writes) keeps the same progress so the next upgrade does not
/// reset the tutorial or pay a step twice.
class TutorialProgress {
  const TutorialProgress({
    this.version = formatVersion,
    this.status = TutorialStatus.active,
    this.stepId = TutorialSteps.enterCave,
    this.cohort = cohortNew,
    this.shopTipSeen = false,
    this.craftTipSeen = false,
    this.watchFightMs = 0,
    this.fastForwarded = false,
    this.started = false,
    this.farmOrPushDone = false,
    this.settled = const <String>[],
    this.shown = const <String>[],
    this.paid = const <String, int>{},
    this.holdSmash = -1,
    this.cardDismissed = const <String>[],
    this.skippedViaSettings = false,
    this.lessonBurstCount = 0,
    this.lessonGapAnchorMs = 0,
    this.lessonGapAnchorFloor = 0,
    this.lastModalCardId = '',
    this.cardHiddenOnScene = const <String, String>{},
    this.cardDismissedScene = const <String, String>{},
  });

  /// Brand-new game. Cohort `new`, still on step 1.
  static const newGame = TutorialProgress();

  /// Save written before this field existed. Active, not yet fast-forwarded.
  static const existingGame = TutorialProgress(cohort: cohortExisting);

  static const int formatVersion = 1;
  static const String tutorialProgressKey = 'tutorialProgress';
  static const String ledgerPrefix = 'tutorial.ledger:';
  static const String cohortNew = 'new';
  static const String cohortExisting = 'existing';

  final int version;
  final TutorialStatus status;
  final String stepId;
  final String cohort;
  final bool shopTipSeen;
  final bool craftTipSeen;
  final int watchFightMs;
  final bool fastForwarded;
  final bool started;
  final bool farmOrPushDone;

  /// Steps that will never grant gold again (completed, waived, or skipped).
  final List<String> settled;

  /// Cards already shown, so `tutorial_step_shown` fires once.
  final List<String> shown;

  /// Gold actually added to the wallet for that step. Historical steps store 0.
  final Map<String, int> paid;

  /// Smash count already on the save when God Hand is the card we still
  /// show. -1 means the step pays normally. Missing on old tutorial JSON.
  final int holdSmash;

  /// Step cards the player closed with OK. The ring stays; the card hides.
  final List<String> cardDismissed;

  /// True only when the player chose Skip tutorial in SETTINGS.
  final bool skippedViaSettings;

  /// Contextual lessons shown since the last floor clear or 20s gap.
  final int lessonBurstCount;

  final int lessonGapAnchorMs;
  final int lessonGapAnchorFloor;

  /// Last tutorial modal dismissed in this session (dedupe back-to-back).
  final String lastModalCardId;

  /// Step id → scene key where the player tapped OK (modal stays hidden).
  final Map<String, String> cardHiddenOnScene;

  /// Legacy pair for old saves; kept in sync with [cardHiddenOnScene].
  final Map<String, String> cardDismissedScene;

  bool get isActive => status == TutorialStatus.active;

  bool cardDismissedId(String id) => cardDismissed.contains(id);

  bool settledStep(String id) => settled.contains(id);

  int paidFor(String id) => paid[id] ?? 0;

  TutorialProgress copyWith({
    int? version,
    TutorialStatus? status,
    String? stepId,
    String? cohort,
    bool? shopTipSeen,
    bool? craftTipSeen,
    int? watchFightMs,
    bool? fastForwarded,
    bool? started,
    bool? farmOrPushDone,
    List<String>? settled,
    List<String>? shown,
    Map<String, int>? paid,
    int? holdSmash,
    List<String>? cardDismissed,
    bool? skippedViaSettings,
    int? lessonBurstCount,
    int? lessonGapAnchorMs,
    int? lessonGapAnchorFloor,
    String? lastModalCardId,
    Map<String, String>? cardHiddenOnScene,
    Map<String, String>? cardDismissedScene,
  }) {
    return TutorialProgress(
      version: version ?? this.version,
      status: status ?? this.status,
      stepId: stepId ?? this.stepId,
      cohort: cohort ?? this.cohort,
      shopTipSeen: shopTipSeen ?? this.shopTipSeen,
      craftTipSeen: craftTipSeen ?? this.craftTipSeen,
      watchFightMs: watchFightMs ?? this.watchFightMs,
      fastForwarded: fastForwarded ?? this.fastForwarded,
      started: started ?? this.started,
      farmOrPushDone: farmOrPushDone ?? this.farmOrPushDone,
      settled: settled ?? this.settled,
      shown: shown ?? this.shown,
      paid: paid ?? this.paid,
      holdSmash: holdSmash ?? this.holdSmash,
      cardDismissed: cardDismissed ?? this.cardDismissed,
      skippedViaSettings: skippedViaSettings ?? this.skippedViaSettings,
      lessonBurstCount: lessonBurstCount ?? this.lessonBurstCount,
      lessonGapAnchorMs: lessonGapAnchorMs ?? this.lessonGapAnchorMs,
      lessonGapAnchorFloor: lessonGapAnchorFloor ?? this.lessonGapAnchorFloor,
      lastModalCardId: lastModalCardId ?? this.lastModalCardId,
      cardHiddenOnScene: cardHiddenOnScene ?? this.cardHiddenOnScene,
      cardDismissedScene: cardDismissedScene ?? this.cardDismissedScene,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'v': version,
    'status': status.name,
    'stepId': stepId,
    'cohort': cohort,
    'shopTipSeen': shopTipSeen,
    'craftTipSeen': craftTipSeen,
    'watchFightMs': watchFightMs,
    'fastForwarded': fastForwarded,
    'started': started,
    'farmOrPushDone': farmOrPushDone,
    'settled': settled,
    'shown': shown,
    'paid': paid,
    'holdSmash': holdSmash,
    if (cardDismissed.isNotEmpty) 'cardDismissed': cardDismissed,
    if (skippedViaSettings) 'skippedViaSettings': true,
    if (lessonBurstCount > 0) 'lessonBurstCount': lessonBurstCount,
    if (lessonGapAnchorMs > 0) 'lessonGapAnchorMs': lessonGapAnchorMs,
    if (lessonGapAnchorFloor > 0) 'lessonGapAnchorFloor': lessonGapAnchorFloor,
    if (lastModalCardId.isNotEmpty) 'lastModalCardId': lastModalCardId,
    if (cardHiddenOnScene.isNotEmpty) 'cardHiddenOnScene': cardHiddenOnScene,
    if (cardDismissedScene.isNotEmpty) 'cardDismissedScene': cardDismissedScene,
  };

  /// Corrupt blobs, unknown step ids, and unknown versions do not throw.
  /// A future version still keeps paid amounts we can read so a step is
  /// not granted twice.
  factory TutorialProgress.fromJson(
    Object? raw, {
    required String cohortIfMissing,
  }) {
    if (raw is! Map) return _fresh(cohortIfMissing);
    try {
      final map = Map<String, dynamic>.from(raw);
      final version = _int(map['v'], formatVersion);
      final status = TutorialStatus.parse(map['status']);
      final stepRaw = map['stepId'];
      final stepId = stepRaw is String && TutorialSteps.isKnown(stepRaw)
          ? stepRaw
          : TutorialSteps.enterCave;
      final cohortRaw = map['cohort'];
      final cohort =
          cohortRaw == TutorialProgress.cohortNew ||
              cohortRaw == TutorialProgress.cohortExisting
          ? cohortRaw as String
          : cohortIfMissing;
      return TutorialProgress(
        version: version <= 0 ? formatVersion : version,
        status: status,
        stepId: stepId,
        cohort: cohort,
        shopTipSeen: map['shopTipSeen'] == true,
        craftTipSeen: map['craftTipSeen'] == true,
        watchFightMs: _int(map['watchFightMs'], 0).clamp(0, 3600000),
        fastForwarded: map['fastForwarded'] == true,
        started: map['started'] == true,
        farmOrPushDone: map['farmOrPushDone'] == true,
        settled: _ids(map['settled']),
        shown: _ids(map['shown']),
        paid: _paid(map['paid']),
        holdSmash: _holdSmash(map['holdSmash']),
        cardDismissed: _ids(map['cardDismissed']),
        skippedViaSettings: map['skippedViaSettings'] == true,
        lessonBurstCount: _int(map['lessonBurstCount'], 0).clamp(0, 99),
        lessonGapAnchorMs: _int(map['lessonGapAnchorMs'], 0).clamp(0, 1 << 62),
        lessonGapAnchorFloor: _int(
          map['lessonGapAnchorFloor'],
          0,
        ).clamp(0, 1 << 20),
        lastModalCardId: map['lastModalCardId'] is String
            ? map['lastModalCardId'] as String
            : '',
        cardHiddenOnScene: _sceneMap(map['cardHiddenOnScene']),
        cardDismissedScene: _sceneMap(map['cardDismissedScene']),
      );
    } catch (_) {
      return _fresh(cohortIfMissing);
    }
  }

  /// Field missing: ledger in `seenTips` wins, otherwise a fresh existing run.
  static TutorialProgress decodeSave({
    required Object? field,
    required List<String> seenTips,
    required bool fieldPresent,
  }) {
    if (fieldPresent) {
      return TutorialProgress.fromJson(field, cohortIfMissing: cohortExisting);
    }
    final restored = TutorialProgress.fromLedger(seenTips);
    return restored ?? existingGame;
  }

  static TutorialProgress? fromLedger(List<String> seenTips) {
    for (final tip in seenTips) {
      if (!tip.startsWith(ledgerPrefix)) continue;
      final parsed = _parseLedger(tip.substring(ledgerPrefix.length));
      if (parsed != null) return parsed;
    }
    return null;
  }

  String toLedger() {
    final settledIds = settled.where(TutorialSteps.isPayable).join(',');
    final shownIds = shown.where(TutorialSteps.isKnownTipOrStep).join(',');
    final paidBits = <String>[
      for (final entry in paid.entries)
        if (TutorialSteps.isPayable(entry.key)) '${entry.key}:${entry.value}',
    ].join(',');
    return '$ledgerPrefix$version|${status.name}|$stepId|$cohort|'
        '${shopTipSeen ? 1 : 0}|${craftTipSeen ? 1 : 0}|$watchFightMs|'
        '${fastForwarded ? 1 : 0}|${started ? 1 : 0}|${farmOrPushDone ? 1 : 0}|'
        '$settledIds|$shownIds|$paidBits|$holdSmash';
  }

  static TutorialProgress? _parseLedger(String body) {
    final parts = body.split('|');
    if (parts.length < 11) return null;
    try {
      final version = int.parse(parts[0]);
      if (version <= 0) return null;
      final status = TutorialStatus.parse(parts[1]);
      final stepId = TutorialSteps.isKnown(parts[2])
          ? parts[2]
          : TutorialSteps.enterCave;
      final cohort = parts[3] == cohortNew || parts[3] == cohortExisting
          ? parts[3]
          : cohortExisting;
      return TutorialProgress(
        version: version,
        status: status,
        stepId: stepId,
        cohort: cohort,
        shopTipSeen: parts[4] == '1',
        craftTipSeen: parts[5] == '1',
        watchFightMs: int.parse(parts[6]).clamp(0, 3600000),
        fastForwarded: parts[7] == '1',
        started: parts[8] == '1',
        farmOrPushDone: parts[9] == '1',
        settled: _csvIds(parts[10], tips: true),
        shown: parts.length > 11 ? _csvIds(parts[11], tips: true) : const [],
        paid: parts.length > 12 ? _csvPaid(parts[12]) : const {},
        holdSmash: parts.length > 13 ? _holdSmash(int.tryParse(parts[13])) : -1,
      );
    } catch (_) {
      return null;
    }
  }

  static TutorialProgress _fresh(String cohort) =>
      cohort == cohortNew ? newGame : existingGame;

  static int _holdSmash(Object? raw) {
    final value = _int(raw, -1);
    if (value < 0) return -1;
    if (value > 1000000) return 1000000;
    return value;
  }

  static int _int(Object? raw, int fallback) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return fallback;
  }

  static Map<String, String> _sceneMap(Object? raw) {
    if (raw is! Map) return const {};
    final out = <String, String>{};
    raw.forEach((key, value) {
      if (key is! String || !TutorialSteps.isKnownTipOrStep(key)) return;
      if (value is! String || value.isEmpty) return;
      out[key] = value;
    });
    return out;
  }

  static List<String> _ids(Object? raw) {
    if (raw is! List) return const [];
    return <String>[
      for (final item in raw)
        if (item is String && TutorialSteps.isPayable(item)) item,
    ];
  }

  static List<String> _csvIds(String raw, {bool tips = false}) {
    if (raw.isEmpty) return const [];
    return <String>[
      for (final item in raw.split(','))
        if (tips
            ? TutorialSteps.isKnownTipOrStep(item)
            : TutorialSteps.isKnown(item))
          item,
    ];
  }

  static Map<String, int> _paid(Object? raw) {
    if (raw is! Map) return const {};
    final out = <String, int>{};
    raw.forEach((key, value) {
      if (key is! String || !TutorialSteps.isPayable(key)) return;
      final amount = value is num ? value.toInt() : null;
      if (amount == null || amount < 0) return;
      out[key] = amount;
    });
    return out;
  }

  static Map<String, int> _csvPaid(String raw) {
    if (raw.isEmpty) return const {};
    final out = <String, int>{};
    for (final bit in raw.split(',')) {
      final pair = bit.split(':');
      if (pair.length != 2 || !TutorialSteps.isPayable(pair[0])) continue;
      final amount = int.tryParse(pair[1]);
      if (amount == null || amount < 0) continue;
      out[pair[0]] = amount;
    }
    return out;
  }

  @override
  bool operator ==(Object other) {
    if (other is! TutorialProgress) return false;
    return version == other.version &&
        status == other.status &&
        stepId == other.stepId &&
        cohort == other.cohort &&
        shopTipSeen == other.shopTipSeen &&
        craftTipSeen == other.craftTipSeen &&
        watchFightMs == other.watchFightMs &&
        fastForwarded == other.fastForwarded &&
        started == other.started &&
        farmOrPushDone == other.farmOrPushDone &&
        _sameList(settled, other.settled) &&
        _sameList(shown, other.shown) &&
        _samePaid(paid, other.paid) &&
        holdSmash == other.holdSmash;
  }

  @override
  int get hashCode => Object.hash(
    version,
    status,
    stepId,
    cohort,
    shopTipSeen,
    craftTipSeen,
    watchFightMs,
    fastForwarded,
    started,
    farmOrPushDone,
    Object.hashAll(settled),
    Object.hashAll(shown),
    Object.hashAll(paid.entries),
    holdSmash,
  );

  static bool _sameList(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static bool _samePaid(Map<String, int> a, Map<String, int> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }
}

enum TutorialStatus {
  active,
  completed,
  skipped;

  static TutorialStatus parse(Object? raw) {
    if (raw is TutorialStatus) return raw;
    if (raw is! String) return TutorialStatus.active;
    for (final status in TutorialStatus.values) {
      if (status.name == raw) return status;
    }
    return TutorialStatus.active;
  }
}

/// Stable ids. Do not rename: they are save values and analytics params.
abstract final class TutorialSteps {
  static const enterCave = 'enter_cave';
  static const watchFight = 'watch_fight';
  static const reachBoss = 'reach_boss';
  static const beatBoss = 'beat_boss';
  static const trainPower = 'train_power';
  static const wearGear = 'wear_gear';
  static const farmOrPush = 'farm_or_push';
  static const godHand = 'god_hand';
  static const shopTip = 'shop';
  static const craftTip = 'craft';

  /// Contextual lessons. Not links in the 8-step chain, and they pay 0.
  ///
  /// Boss is two cards so the text stays off the fight buttons.
  /// Ascend is three: gain, reset, stay.
  /// Older one-line ids stay payable so a save that already stored them
  /// still round-trips. They are not shown.
  static const bossWhat = 'boss_what';
  static const bossFail = 'boss_fail';
  static const bossHow = 'boss_how';
  static const bossCard = 'boss_card';
  static const bossWipe = 'boss_wipe';
  static const townReturn = 'town_return';
  static const townQuests = 'town_quests';
  static const townCraft = 'town_craft';
  static const townMarket = 'town_market';
  static const townInn = 'town_inn';
  static const townVault = 'town_vault';
  static const trainAbout = 'train_about';
  static const heroesAbout = 'heroes_about';
  static const ascendWhen = 'ascend_when';
  static const ascendGain = 'ascend_gain';
  static const ascendBlessing = 'ascend_blessing';
  static const ascendParty = 'ascend_party';
  static const ascendLost = 'ascend_lost';
  static const ascendFloors = 'ascend_floors';
  static const ascendKeep = 'ascend_keep';
  static const ascendEssence = 'ascend_essence';
  static const ascendGainAll = 'ascend_gain_all';
  static const ascendReset = 'ascend_reset';
  static const ascendStay = 'ascend_stay';
  static const offlineAway = 'offline_away';
  static const legendaryDrop = 'legendary_drop';
  static const scrollsDaily = 'scrolls_daily';
  static const farmStrength = 'farm_strength';
  static const campAbout = 'camp_about';
  static const mapAbout = 'map_about';
  static const essenceAbout = 'essence_about';

  static const lessons = <String>[
    bossCard,
    bossWipe,
    townReturn,
    townQuests,
    townCraft,
    townMarket,
    townInn,
    townVault,
    trainAbout,
    heroesAbout,
    offlineAway,
    legendaryDrop,
    scrollsDaily,
    farmStrength,
    campAbout,
    mapAbout,
    essenceAbout,
    ascendGainAll,
  ];

  /// One-line cards these merged cards replace. Kept for old saves.
  static const retiredLessons = <String>[
    bossWhat,
    bossFail,
    bossHow,
    ascendWhen,
    ascendGain,
    ascendBlessing,
    ascendParty,
    ascendLost,
    ascendFloors,
    ascendKeep,
    ascendEssence,
  ];

  static const bossLessons = <String>[bossCard, bossWipe];

  /// QUESTS, CRAFT, MARKET, INN, VAULT. Shown when that building opens.
  static const townBuildings = <String>[
    townQuests,
    townCraft,
    townMarket,
    townInn,
    townVault,
  ];

  static bool isTownBuilding(String id) => townBuildings.contains(id);

  static bool isActiveLesson(String id) => lessons.contains(id);

  static bool isLesson(String id) =>
      isActiveLesson(id) || retiredLessons.contains(id);

  /// Main chain. [farmOrPush] is not in this list: it shows only when the
  /// party is stuck, and the chain still walks on to God Hand.
  static const chain = <String>[
    enterCave,
    watchFight,
    reachBoss,
    beatBoss,
    trainPower,
    wearGear,
    godHand,
  ];

  static const all = <String>[
    enterCave,
    watchFight,
    reachBoss,
    beatBoss,
    trainPower,
    wearGear,
    farmOrPush,
    godHand,
  ];

  static bool isKnown(String id) => all.contains(id);

  static bool isKnownTipOrStep(String id) =>
      isKnown(id) || id == shopTip || id == craftTip || isLesson(id);

  /// Steps, tips, and lessons. Paid and settled lists keep all of them.
  /// Lessons pay 0. They are listed so a downgrade ledger does not drop them.
  static bool isPayable(String id) => isKnownTipOrStep(id);

  static int indexOf(String id) {
    if (id == shopTip) return 9;
    if (id == craftTip) return 10;
    final at = all.indexOf(id);
    return at < 0 ? 1 : at + 1;
  }

  static String? nextInChain(String id) {
    final at = chain.indexOf(id);
    if (at < 0 || at + 1 >= chain.length) return null;
    return chain[at + 1];
  }
}
