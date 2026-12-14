import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../models/combat_numbers_density.dart';
import '../models/vfx_quality.dart';
import '../ui/game_theme.dart';

/// Who a combat event happens to — lanes are split by target, not polarity.
enum CombatFloaterTarget { party, enemy, unknown }

/// Where a combat floater is painted relative to the fight view.
enum CombatFloaterPlacement {
  /// Everything that happens to heroes / the party — left gutter.
  gutterParty,

  /// Everything that happens to enemies — right gutter.
  gutterEnemy,

  /// Legacy under-unit pill. New combat text is not placed here.
  unitPill,

  /// Mid-fight payoff leftover (legacy worlds / banner-stack tests).
  payoff,

  /// Speech bark leftover (legacy worlds). New barks use a gutter.
  speech,

  /// Rare room shouts leftover (legacy worlds / banner-stack tests).
  payoffBanner;

  bool get isGutter =>
      this == CombatFloaterPlacement.gutterParty ||
      this == CombatFloaterPlacement.gutterEnemy;

  bool get isLeftGutter => this == CombatFloaterPlacement.gutterParty;

  bool get isRightGutter => this == CombatFloaterPlacement.gutterEnemy;
}

/// Central classification for [SpatialCombat.spawnFloater].
abstract final class CombatFloaterLayout {
  /// Wall-clock window to roll repeated gutter lines on one side.
  static const double mergeWindowSec = 2.4;

  /// Newest-only cap per gutter lane (paint may also trim).
  static const int maxGutterLaneFloaters = 8;

  /// Sentinel [SpatialFloater.x] — left gutter (paint only).
  static const double laneLeftX = -900;

  /// Sentinel [SpatialFloater.x] — right gutter (paint only).
  static const double laneRightX = -901;

  /// Minimum on-screen life for heal/hit gutter numbers (readability).
  static const double gutterLaneLifeSec = 1.55;

  /// Centre scrum band (matches fight golden tests on 360-wide phones).
  static const double scrumBandLeftFraction = 0.34;
  static const double scrumBandRightFraction = 0.66;

  /// Max new gutter lines per second per lane (feeds stay readable).
  static const double gutterSpawnMinGapSec = 0.36;

  /// Routine hits at or below this absolute value may hide in [fewer] mode.
  static const int fewerAbsoluteCap = 2;

  /// Also hide sub-threshold hits below this fraction of target max HP.
  static const double fewerMaxHpFraction = 0.02;

  /// How far a gutter label rises over its life, in tiles.
  static const double gutterLaneRiseTiles = 0.45;

  /// Vertical step between stacked gutter labels, in tiles.
  /// Must clear priority-2 / crit glyph height (0.30 × 1.75 × 1.12).
  static const double gutterLaneLineTiles = 0.64;

  /// Extra pixels above [cameraBottomInset]: FARM/PUSH hint capsule plus
  /// glyph height so the lowest label sits clear of the action row.
  static const double gutterHudGapPx = 48;

  /// Minimum horizontal inset so gutter glyphs are not clipped at the edge.
  static const double gutterLaneEdgeInsetPx = 12;

  /// Right gutter: keep ENRAGE / CRIT above the WATCH ad chip stack.
  static const double gutterLaneRightHudReservePx = 58;

  /// A gutter may use at most this fraction of the view width, so labels
  /// stay in the margins and out of the scrum.
  static const double gutterLaneMaxWidthFraction = 0.28;

  /// Tile cap for gutter label width. Tall enough for "B CRIT 42".
  static const double gutterLaneMaxWidthTiles = 6.0;

  /// Glyph size as a fraction of the camera tile. Matches [paintFloaterLabels].
  static const double unitPillFontTiles = 0.22;

  /// Horizontal pad inside the drawn pill, in tiles.
  static const double unitPillPadXTiles = 0.08;

  /// Vertical pad inside the drawn pill, in tiles.
  static const double unitPillPadYTiles = 0.04;

  /// Pill sits this far below its world anchor, in tiles. Matches paint.
  static const double unitPillFootTiles = 0.16;

  /// Normal zoom on a 360-wide phone (16 columns). The fight goldens use
  /// this tile, so pill clearance matches the drawn bubble there.
  static const double unitPillStackTilePx = 360 / 16;

  /// Actor pill layout width. Pills must not ellipsize at [GameTheme.hudPixel]
  /// and text scale 1.45 — wide enough for long "CRIT …" labels.
  static double unitPillLabelMaxWidth({
    required double tile,
    required String text,
  }) {
    if (isMitigationWord(text)) return tile * 2.65;
    if (isAbilityOrStatusName(text)) return tile * 2.05;
    return tile * gutterLaneMaxWidthTiles;
  }

  /// Extra pixels between stacked gutter rows, on top of glyph height.
  static const double gutterLaneRowGapPx = 3;

  /// Gutter label text is sized as if the view showed this many columns, so
  /// zooming the fight in (bigger heroes) does not grow combat numbers into
  /// the centre scrum band.
  static const double gutterLaneTextRefCols = 20;

  /// Tile size used for gutter label text: the real [tile], capped at the
  /// tile a [gutterLaneTextRefCols]-wide view would have.
  static double gutterTextTile({
    required double tile,
    required double viewWidthPx,
  }) {
    final ref = viewWidthPx / gutterLaneTextRefCols;
    return tile < ref ? tile : ref;
  }

  /// Pixels reserved at the bottom of the fight view for gutter lanes.
  static double gutterLaneBottomInsetPx({
    required double tile,
    double cameraBottomInset = 0,
  }) {
    final reserved = cameraBottomInset > 0
        ? cameraBottomInset + gutterHudGapPx
        : tile * 2.0;
    final floor = tile * 2.0;
    return reserved < floor ? floor : reserved;
  }

  static String heroInitial(String name) {
    final t = name.trim();
    if (t.isEmpty) return '';
    return t[0].toUpperCase();
  }

  static bool isMitigationWord(String text) {
    switch (text.trim().toUpperCase()) {
      case 'DODGE':
      case 'BLOCK':
      case 'PARRY':
      case 'MISS':
      case 'ICE BLOCK':
        return true;
      default:
        return false;
    }
  }

  static bool isAbsorbWord(String text) =>
      text.trim().toUpperCase().startsWith('ABSORB');

  static bool isHostileNumber(String text) {
    final t = text.trim();
    if (RegExp(r'^CRIT\b', caseSensitive: false).hasMatch(t)) return true;
    if (RegExp(r'^\-?\d+$').hasMatch(t)) return true;
    return false;
  }

  static bool isBeneficialNumber(String text, int argb, int healArgb) {
    if (argb != healArgb) return false;
    final t = text.trim();
    if (!t.startsWith('+')) return false;
    final body = t.substring(1);
    return int.tryParse(body) != null;
  }

  static bool isPayoffBannerWord(String text) {
    final t = text.trim().toUpperCase();
    return t == 'OVERKILL' ||
        t == 'TRIPLE' ||
        t == 'RAMPAGE' ||
        t.contains('ELITE DOWN') ||
        t.contains('LEVEL UP') ||
        t.contains('BOSS DOWN') ||
        t.contains('CHEST');
  }

  static bool isLootPayout(String text, int priority) {
    if (priority >= 3) return true;
    if (isPayoffBannerWord(text)) return true;
    final t = text.trim().toUpperCase();
    if (t.contains('CHEST') ||
        t.contains('BOSS DOWN') ||
        t.contains('LEVEL UP')) {
      return true;
    }
    if (text.contains('+') &&
        (text.contains('g') || text.contains('XP') || text.contains('xp'))) {
      return true;
    }
    if (RegExp(r'^\+?\d+g$', caseSensitive: false).hasMatch(t.trim())) {
      return true;
    }
    return false;
  }

  /// Party-side rewards and table events. These go left even when the
  /// spawn anchor is a corpse or chest tile.
  static bool isPartyRewardOrEvent(String text, int priority) {
    if (isLootPayout(text, priority) || isPayoffBannerWord(text)) {
      return true;
    }
    final t = text.trim().toUpperCase();
    if (t == 'FLASK' ||
        t == 'TRAP' ||
        t == 'ALTAR' ||
        t == 'OPEN' ||
        t == 'PATH OPENED' ||
        t.startsWith('BLESSED')) {
      return true;
    }
    return false;
  }

  /// Lane side: party events and hero-targeted combat go left; enemy-
  /// targeted combat goes right. Unknown heals default left, unknown
  /// damage defaults right.
  static bool onPartyLane({
    required CombatFloaterTarget target,
    required String text,
    required int priority,
    required int argb,
    required int healArgb,
  }) {
    if (isPartyRewardOrEvent(text, priority)) return true;
    switch (target) {
      case CombatFloaterTarget.party:
        return true;
      case CombatFloaterTarget.enemy:
        return false;
      case CombatFloaterTarget.unknown:
        return isBeneficialNumber(text, argb, healArgb);
    }
  }

  /// Cast / status names (not bare numbers).
  /// Shorter gutter bark when the lane cannot fit the authored line on one
  /// whole word at [GameTheme.hudPixel]. Never abbreviate inside a word.
  static String compactGutterShout(String text) {
    final t = text.trim();
    return switch (t) {
      'Running low!' => 'Low!',
      'Stay off my backline!' => 'Back!',
      "It's looking at me!" => 'On me!',
      "I've got you — fight!" => 'Got you!',
      'Light holds you!' => 'Light!',
      _ => t,
    };
  }

  static bool isAbilityOrStatusName(String text) {
    final t = text.trim();
    if (t.length < 3) return false;
    if (isMitigationWord(t) || isAbsorbWord(t)) return false;
    if (RegExp(r'^[+\-]?\d').hasMatch(t)) return false;
    if (RegExp(r'^CRIT\b', caseSensitive: false).hasMatch(t)) return false;
    if (t.contains('+') &&
        (t.contains('g') || t.contains('XP') || t.contains('xp'))) {
      return false;
    }
    return RegExp(r'[A-Za-z]{3,}').hasMatch(t);
  }

  static CombatFloaterPlacement classify({
    required String text,
    required int argb,
    required int priority,
    required int healArgb,
    required bool speech,
    CombatFloaterTarget target = CombatFloaterTarget.unknown,
  }) {
    // Combat numbers and DODGE/BLOCK/PARRY use side gutters (changelog).
    final combatNumber =
        isHostileNumber(text) ||
        isBeneficialNumber(text, argb, healArgb) ||
        isMitigationWord(text) ||
        isAbsorbWord(text);
    if (combatNumber &&
        !isPartyRewardOrEvent(text, priority) &&
        !isAbilityOrStatusName(text) &&
        !speech) {
      final party = onPartyLane(
        target: target,
        text: text,
        priority: priority,
        argb: argb,
        healArgb: healArgb,
      );
      return party
          ? CombatFloaterPlacement.gutterParty
          : CombatFloaterPlacement.gutterEnemy;
    }
    // Barks, loot, and ability names leave the scrum. The lane is
    // "who it happens to": party left, enemies right.
    final party = onPartyLane(
      target: target,
      text: text,
      priority: priority,
      argb: argb,
      healArgb: healArgb,
    );
    return party
        ? CombatFloaterPlacement.gutterParty
        : CombatFloaterPlacement.gutterEnemy;
  }

  static String formatLaneLabel({
    required CombatFloaterPlacement placement,
    required String text,
    required String sourceInitial,
    required bool isCrit,
    bool partyIncoming = false,
  }) {
    final raw = text.trim();
    // Ability names, mitigation words, and loot keep their authored text.
    if (isPartyRewardOrEvent(raw, 1) ||
        isMitigationWord(raw) ||
        isAbsorbWord(raw) ||
        isAbilityOrStatusName(raw)) {
      return raw;
    }
    // Hero tint is on [argb]. Gutters drop the leading initial so a pixel
    // word is not a stray glyph. The actor pill keeps it.
    final omitInitial =
        placement == CombatFloaterPlacement.gutterParty ||
        placement == CombatFloaterPlacement.gutterEnemy;
    final initial = omitInitial || sourceInitial.trim().isEmpty
        ? ''
        : '${sourceInitial.trim()} ';
    if (partyIncoming && isHostileNumber(raw)) {
      final crit = isCrit || isCritText(raw);
      var body = raw.replaceFirst(
        RegExp(r'^CRIT\s*', caseSensitive: false),
        '',
      );
      body = body.trim();
      if (body.isNotEmpty && !body.startsWith('-') && !body.startsWith('+')) {
        body = '-$body';
      }
      if (crit) {
        return initial.isEmpty
            ? 'CRIT $body'
            : '$initial'
                  'CRIT $body';
      }
      return '$initial$body'.trim();
    }
    if ((placement.isRightGutter ||
            placement == CombatFloaterPlacement.unitPill) &&
        isCrit) {
      if (isCritText(raw)) {
        return '$initial$raw'.trim();
      }
      return '$initial'
          'CRIT $raw';
    }
    if (placement.isLeftGutter && raw.startsWith('+')) {
      return '$initial$raw';
    }
    if (placement.isGutter) {
      return '$initial$raw'.trim();
    }
    return '$initial$raw'.trim();
  }

  /// Returns merged hostile/beneficial lane text, or null if not mergeable.
  static String? mergeLaneText(
    String existing,
    String incoming, {
    required bool hostile,
    bool signed = false,
  }) {
    if (hostile) {
      final wasCrit = RegExp(
        r'^(\w+ )?CRIT ',
        caseSensitive: false,
      ).hasMatch(existing);
      final incCrit = RegExp(
        r'^(\w+ )?CRIT ',
        caseSensitive: false,
      ).hasMatch(incoming);
      final existingSum = _sumHostile(existing);
      final incomingSum = _sumHostile(incoming);
      if (existingSum == null || incomingSum == null) return null;
      final sum = existingSum + incomingSum;
      final initial =
          _leadingInitial(existing) ?? _leadingInitial(incoming) ?? '';
      final useSigned =
          signed || existing.contains('-') || incoming.contains('-');
      final body = useSigned ? '-$sum' : '$sum';
      if (wasCrit || incCrit) {
        return initial.isEmpty ? 'CRIT $body' : '$initial CRIT $body';
      }
      return initial.isEmpty ? body : '$initial $body';
    }
    final e = _sumHeal(existing);
    final i = _sumHeal(incoming);
    if (e == null || i == null) return null;
    final initial =
        _leadingInitial(existing) ?? _leadingInitial(incoming) ?? '';
    final body = '+${e + i}';
    return initial.isEmpty ? body : '$initial $body';
  }

  static String? _leadingInitial(String text) {
    final m = RegExp(r'^([A-Za-z]) ').firstMatch(text.trim());
    return m?.group(1);
  }

  static int? _sumHostile(String text) {
    final t = text.trim();
    final crit = RegExp(
      r'^(?:\w+ )?CRIT -?(\d+)$',
      caseSensitive: false,
    ).firstMatch(t);
    if (crit != null) return int.tryParse(crit.group(1)!);
    final bare = RegExp(r'^(?:\w+ )?-?(\d+)$').firstMatch(t);
    if (bare != null) return int.tryParse(bare.group(1)!);
    return int.tryParse(t.replaceFirst('-', ''));
  }

  static int? _sumHeal(String text) {
    final t = text.trim();
    final m = RegExp(r'^(?:\w+ )?\+(\d+)$').firstMatch(t);
    if (m != null) return int.tryParse(m.group(1)!);
    if (t.startsWith('+')) return int.tryParse(t.substring(1));
    return null;
  }

  /// Lane-local identity for repeat coalescing (per side, not per actor).
  /// Display identity for gutter coalescing (label/kind per side, not actor).
  static String? gutterDisplayIdentity(String formatted) {
    final base = _stripRepeatCount(formatted.trim()).$1;
    if (base.isEmpty) return null;
    if (_goldXpLine.hasMatch(base)) return 'gold_xp';
    if (isMitigationWord(base) || isAbsorbWord(base)) {
      return base.toUpperCase();
    }
    if (RegExp(r'^(?:\w+ )?\+\d+$').hasMatch(base)) {
      return base.toUpperCase();
    }
    if (RegExp(
      r'^(?:\w+ )?(?:CRIT )?-?\d+$',
      caseSensitive: false,
    ).hasMatch(base)) {
      return null;
    }
    if (!RegExp(r'\d').hasMatch(base)) return base.toUpperCase();
    return null;
  }

  static String? laneMergeIdentity({
    required String rawText,
    required int argb,
    required int priority,
    required int healArgb,
    required bool hostileNumber,
    required bool healNumber,
    required bool mitigation,
  }) {
    final raw = rawText.trim();
    if (raw.isEmpty) return null;
    if (hostileNumber || healNumber) return null;
    if (mitigation || isMitigationWord(raw) || isAbsorbWord(raw)) {
      return raw.toUpperCase();
    }
    if (_goldXpLine.hasMatch(raw)) return 'gold_xp';
    if (isPayoffBannerWord(raw)) return raw.toUpperCase();
    // Pack shouts and cast names stay separate lines (awake + melee tell).
    if (isLootPayout(raw, priority) &&
        !hostileNumber &&
        !healNumber &&
        !isAbilityOrStatusName(raw)) {
      return raw.toUpperCase();
    }
    return null;
  }

  static final _goldXpLine = RegExp(
    r'^\+(\d+)g(?:\s*·\s*|\s+)\+(\d+)\s*(?:XP|xp)$',
    caseSensitive: false,
  );

  /// High-contrast gutter ink on dark cave backdrops (mitigation / heal / casts).
  static int gutterLabelArgb({required int argb, required String text}) {
    final t = text.trim();
    if (isMitigationWord(t) ||
        isAbsorbWord(t) ||
        t.toUpperCase().startsWith('ABSORB')) {
      return 0xFFF4E8D0;
    }
    if (RegExp(r'^([A-Za-z] )?\+').hasMatch(t)) {
      return 0xFF6AE878;
    }
    if (isAbilityOrStatusName(t) || RegExp(r' x\d+$').hasMatch(t)) {
      return 0xFFFFE4B5;
    }
    return argb;
  }

  static final _repeatCount = RegExp(r'^(.+?) x(\d+)$');

  static (String base, int count) _stripRepeatCount(String text) {
    final t = text.trim();
    final m = _repeatCount.firstMatch(t);
    if (m == null) return (t, 1);
    final n = int.tryParse(m.group(2)!);
    return (m.group(1)!.trim(), n == null || n < 1 ? 1 : n);
  }

  static String _withRepeatCount(String base, int count) =>
      count <= 1 ? base : '$base x$count';

  /// Merges two gutter labels on the same lane identity.
  static String? mergeGutterDisplay({
    required String existing,
    required String incoming,
    required String identity,
    required bool hostileNumber,
    required bool healNumber,
    required bool signedHostile,
  }) {
    if (hostileNumber || healNumber) {
      return mergeLaneText(
        existing,
        incoming,
        hostile: hostileNumber,
        signed: signedHostile,
      );
    }
    if (identity == 'gold_xp') {
      return _mergeGoldXp(existing, incoming);
    }
    final left = _stripRepeatCount(existing);
    final right = _stripRepeatCount(incoming);
    if (left.$1.toUpperCase() != right.$1.toUpperCase()) return null;
    return _withRepeatCount(left.$1, left.$2 + right.$2);
  }

  static String? _mergeGoldXp(String a, String b) {
    final pa = _parseGoldXp(a);
    final pb = _parseGoldXp(b);
    if (pa == null || pb == null) return null;
    return '+${pa.$1 + pb.$1}g +${pa.$2 + pb.$2}xp';
  }

  static (int gold, int xp)? _parseGoldXp(String text) {
    final t = _stripRepeatCount(text).$1;
    final m = _goldXpLine.firstMatch(t.trim());
    if (m == null) return null;
    final g = int.tryParse(m.group(1)!);
    final x = int.tryParse(m.group(2)!);
    if (g == null || x == null) return null;
    return (g, x);
  }

  /// Wall-clock merge window scales with fight pace (1× / 2× / 3×).
  static double mergeWindowForPace(double combatPace) {
    if (combatPace >= 3) return mergeWindowSec * 3.0;
    if (combatPace >= 2) return mergeWindowSec * 2.0;
    return mergeWindowSec;
  }

  /// Parses the combat value from spawn text **before** gutter initials are added.
  static int? parseSpawnAmount(
    String text, {
    required int argb,
    required int healArgb,
  }) {
    if (isBeneficialNumber(text, argb, healArgb)) {
      return _sumHeal(text);
    }
    if (isHostileNumber(text)) {
      return _sumHostile(text);
    }
    final t = text.trim();
    final crit = RegExp(r'^CRIT\s+(\d+)$', caseSensitive: false).firstMatch(t);
    if (crit != null) return int.tryParse(crit.group(1)!);
    final signed = RegExp(r'^-(\d+)$').firstMatch(t);
    if (signed != null) return int.tryParse(signed.group(1)!);
    final bare = int.tryParse(t);
    if (bare != null) return bare.abs();
    return _sumHostile(t);
  }

  static int _fewerCap({required int? targetMaxHp}) {
    final hpCap = ((targetMaxHp ?? 100) * fewerMaxHpFraction).round();
    return math.max(fewerAbsoluteCap, hpCap);
  }

  /// Same bar as [CombatNumbersDensity.fewer]: loud numbers and screen punch.
  static int bigHitDamageThreshold({int? targetMaxHp}) =>
      _fewerCap(targetMaxHp: targetMaxHp);

  static bool qualifiesForScreenPunch(int dealt, {required int targetMaxHp}) {
    if (dealt <= 0) return false;
    return dealt > bigHitDamageThreshold(targetMaxHp: targetMaxHp);
  }

  /// Whether [spawnFloater] should paint this gutter combat number.
  static bool visibleAtNumbersDensity({
    required CombatNumbersDensity density,
    required String text,
    required int argb,
    required int priority,
    required int healArgb,
    required bool mitigationPill,
    required bool isCrit,
    required int? targetMaxHp,
    required int? combatAmount,
  }) {
    if (mitigationPill) return true;
    if (isPartyRewardOrEvent(text, priority) || isPayoffBannerWord(text)) {
      return true;
    }
    if (isAbilityOrStatusName(text)) {
      if (density == CombatNumbersDensity.off) return false;
      if (density == CombatNumbersDensity.fewer) return priority >= 2;
      return priority >= 1;
    }
    if (density == CombatNumbersDensity.all) return true;
    if (density == CombatNumbersDensity.off) {
      return false;
    }
    if (isCrit || priority >= 2) return true;
    if (combatAmount == null) return true;
    return combatAmount > _fewerCap(targetMaxHp: targetMaxHp);
  }

  /// Paint scale for gutter numbers that barely cleared the fewer cap.
  static double fewerStyleScale({
    required CombatNumbersDensity density,
    required int priority,
    required bool isCrit,
    required int? targetMaxHp,
    required int? combatAmount,
  }) {
    if (density != CombatNumbersDensity.fewer || isCrit || priority >= 2) {
      return 1.0;
    }
    if (combatAmount == null) return 1.0;
    final cap = _fewerCap(targetMaxHp: targetMaxHp);
    if (combatAmount > cap) return 1.0;
    return 0.82;
  }

  /// Whether paint/sim should show this floater at [quality].
  static bool visibleAtQuality({
    required VfxQuality quality,
    required CombatFloaterPlacement placement,
    required int priority,
    required bool mitigationPill,
  }) {
    if (mitigationPill) return true;
    if (quality == VfxQuality.full) return true;
    if (quality == VfxQuality.minimal) {
      return priority >= 3 ||
          (placement == CombatFloaterPlacement.unitPill && priority >= 2);
    }
    // Lite: no routine gutter ticks; keep crits, party heals/incoming,
    // mitigation, and banners.
    return switch (placement) {
      CombatFloaterPlacement.gutterEnemy => priority >= 2,
      CombatFloaterPlacement.gutterParty => priority >= 1,
      CombatFloaterPlacement.unitPill => true,
      CombatFloaterPlacement.payoffBanner => true,
      CombatFloaterPlacement.payoff => priority >= 2,
      CombatFloaterPlacement.speech => true,
    };
  }

  static bool isCritText(String text) =>
      RegExp(r'^CRIT\b', caseSensitive: false).hasMatch(text.trim());

  /// Readable hero accent for outgoing combat numbers (F5).
  static int heroTintArgb(String name) {
    const colors = <int>[
      0xFF7EC8E3, // ice blue
      0xFFE8C35A, // gold
      0xFFE07A5F, // rust
      0xFF9BDB7A, // moss
      0xFFC9A0DC, // violet
    ];
    final t = name.trim();
    if (t.isEmpty) return colors.first;
    var h = 0;
    for (final c in t.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return colors[h % colors.length];
  }

  /// Crit punch: starts larger and eases down over the floater life (F6).
  static double critScale({required bool isCrit, double lifeFrac = 1}) {
    if (!isCrit) return 1.0;
    final punch = lifeFrac.clamp(0.0, 1.0);
    return 1.28 + 0.32 * punch;
  }

  /// Smallest combat-number glyph. One px above [GameTheme.hudPixel] so hits
  /// read on a phone; a long label still shrinks to fit its lane, never
  /// below [GameTheme.hudPixel].
  static const double floaterFloorPx = 10;

  /// Final glyph size: floor the plain size first, then grow a crit, so a
  /// crit is bigger than a hit even where both sit on the floor.
  static double floaterFontPx({
    required double plainPx,
    required bool isCrit,
    double lifeFrac = 1,
  }) {
    final base = plainPx < floaterFloorPx ? floaterFloorPx : plainPx;
    return base * critScale(isCrit: isCrit, lifeFrac: lifeFrac);
  }

  /// Pill font in pixels. [textScale] multiplies after the 9 px floor so
  /// clearance at [GameTheme.typeScaleMax] still covers the drawn glyph.
  static double unitPillFontPx({
    required double tilePx,
    required bool isCrit,
    double styleScale = 1,
    double lifeFrac = 1,
    double textScale = 1,
  }) {
    final base = floaterFontPx(
      plainPx: tilePx * unitPillFontTiles * styleScale,
      isCrit: isCrit,
      lifeFrac: lifeFrac,
    );
    final scale = textScale < 1 ? 1.0 : textScale;
    return base * scale;
  }

  static final Map<String, Size> _pillTextPx = <String, Size>{};

  static Size _pillTextSize({
    required String text,
    required double fontPx,
    required double maxWidthPx,
  }) {
    final key = '${fontPx.toStringAsFixed(2)}|'
        '${maxWidthPx.toStringAsFixed(1)}|$text';
    final hit = _pillTextPx[key];
    if (hit != null) return hit;
    // Spawn runs from sim tests that never start a binding. One em per
    // glyph is at least as wide as Press Start 2P, so the fallback still
    // clears. Paint and widget tests measure the real face.
    Size size;
    if (BindingBase.debugBindingType() == null) {
      final width = fontPx * text.length;
      size = Size(width > maxWidthPx ? maxWidthPx : width, fontPx * 1.4);
    } else {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: GameTheme.pixelCached(
            size: fontPx,
            color: const Color(0xFFFFFFFF),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxWidthPx);
      size = Size(painter.width, painter.height);
      painter.dispose();
    }
    if (_pillTextPx.length > 64) _pillTextPx.clear();
    _pillTextPx[key] = size;
    return size;
  }

  /// Drawn pill bubble in world tiles, matching [paintFloaterLabels].
  ///
  /// Width and height both count. [textScale] 1 is the paint size. 1.45
  /// grows the glyph so a stacked pair still clears at the text cap.
  static Rect unitPillDrawnRect({
    required double x,
    required double y,
    required String text,
    required bool isCrit,
    double styleScale = 1,
    double lifeFrac = 1,
    double tilePx = unitPillStackTilePx,
    double textScale = 1,
  }) {
    final font = unitPillFontPx(
      tilePx: tilePx,
      isCrit: isCrit,
      styleScale: styleScale,
      lifeFrac: lifeFrac,
      textScale: textScale,
    );
    final maxW = unitPillLabelMaxWidth(tile: tilePx, text: text) * textScale;
    final textPx = _pillTextSize(text: text, fontPx: font, maxWidthPx: maxW);
    final width = (textPx.width + 2 * tilePx * unitPillPadXTiles) / tilePx;
    final height = (textPx.height + 2 * tilePx * unitPillPadYTiles) / tilePx;
    return Rect.fromCenter(
      center: Offset(x, y + unitPillFootTiles),
      width: width,
      height: height,
    );
  }

  /// Drawn bubble at the normal fight tile, grown for text scale 1.45.
  /// Stacking separates these rects, so the scale-1 paint also clears.
  static Rect unitPillClearanceRect({
    required double x,
    required double y,
    required String text,
    required bool isCrit,
    double styleScale = 1,
  }) {
    final atScale = unitPillDrawnRect(
      x: x,
      y: y,
      text: text,
      isCrit: isCrit,
      styleScale: styleScale,
      textScale: GameTheme.typeScaleMax,
    );
    final atOne = unitPillDrawnRect(
      x: x,
      y: y,
      text: text,
      isCrit: isCrit,
      styleScale: styleScale,
    );
    return Rect.fromCenter(
      center: atScale.center,
      width: math.max(atScale.width, atOne.width),
      height: math.max(atScale.height, atOne.height),
    );
  }
}
