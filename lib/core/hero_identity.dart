import '../models/hero_spec.dart';
import '../assets/custom_assets.dart';

/// Spec fantasy identity — sprite remap + tint + unlock copy.
///
/// Tint is ARGB (`0xAARRGGBB`); UI converts with `Color(tint)`.
abstract final class HeroIdentity {
  /// Which class body to draw (some specs borrow a sibling fantasy).
  static HeroClassId spriteClassFor(HeroSpecId specId) {
    return switch (specId) {
      // Shadow keeps priest class art; purple tint sells void fantasy.
      HeroSpecId.shadow => HeroClassId.priest,
      _ => HeroSpecs.def(specId).classId,
    };
  }

  /// Soft recolor so specs in the same class don't look identical.
  /// Specs with unique sprites skip tint so paint reads clean.
  static int? tintArgb(HeroSpecId specId) {
    if (CustomAssets.hasUniqueHeroSprite(specId)) return null;
    return switch (specId) {
      // Warrior
      HeroSpecId.arms => 0xFFE8E0D0,
      HeroSpecId.fury => 0xFFFFB080,
      HeroSpecId.protection => 0xFFB0C8F0,
      // Paladin
      HeroSpecId.holyPaladin => 0xFFFFF0A8,
      HeroSpecId.protPaladin => 0xFFC0D0FF,
      HeroSpecId.retribution => 0xFFFFD070,
      // Hunter
      HeroSpecId.beastMastery => 0xFFB8E090,
      HeroSpecId.marksmanship => 0xFF90D0A8,
      HeroSpecId.survival => 0xFFD0B070,
      // Rogue
      HeroSpecId.assassination => 0xFFE090C0,
      HeroSpecId.combat => 0xFFE8C090,
      HeroSpecId.subtlety => 0xFFB090E0,
      // Priest
      HeroSpecId.discipline => 0xFFFFF8E0,
      HeroSpecId.holyPriest => 0xFFFFE8A0,
      // DK
      HeroSpecId.blood => 0xFFFF9090,
      HeroSpecId.frostDk => 0xFFA0D8FF,
      HeroSpecId.unholy => 0xFF90E0A0,
      // Shaman
      HeroSpecId.elemental => 0xFF90D0FF,
      HeroSpecId.enhancement => 0xFFFFB070,
      HeroSpecId.restorationShaman => 0xFF90E8C0,
      // Mage
      HeroSpecId.arcane => 0xFFD0A0FF,
      HeroSpecId.fire => 0xFFFFA060,
      HeroSpecId.frostMage => 0xFFA0E0FF,
      // Warlock
      HeroSpecId.affliction => 0xFFC080E0,
      HeroSpecId.demonology => 0xFFE08060,
      HeroSpecId.destruction => 0xFFFF8060,
      // Druid (feral/guardian/balance/resto use unique form sprites — tint skipped)
      HeroSpecId.balance => 0xFFE0C060,
      HeroSpecId.restorationDruid => 0xFF90E090,
      HeroSpecId.shadow => 0xFFB070E8,
      // Unique-sprite specs listed for exhaustiveness; early return above.
      HeroSpecId.feral || HeroSpecId.guardian => null,
    };
  }

  /// Spec wash for the owned paper-doll body (dungeon / GEAR / party HUD).
  ///
  /// The doll has one body per family, so *every* spec needs a color here —
  /// unlike [tintArgb], which skips specs that own a unique class sprite.
  /// Tuned for phone readability: stronger hue separation within each family.
  static int ownedBodyTintArgb(HeroSpecId specId) => switch (specId) {
    // Warrior body — stronger hue split at phone scale
    HeroSpecId.arms => 0xFFF5F0E0,
    HeroSpecId.fury => 0xFFFF7030,
    HeroSpecId.protection => 0xFF90B8F0,
    HeroSpecId.retribution => 0xFFFFC040,
    HeroSpecId.blood => 0xFFFF3038,
    HeroSpecId.frostDk => 0xFF30C8FF,
    HeroSpecId.unholy => 0xFF70E090,
    HeroSpecId.enhancement => 0xFFFFA050,
    // Rogue / leather-mail body
    HeroSpecId.assassination => 0xFFFF70C0,
    HeroSpecId.combat => 0xFFFFC070,
    HeroSpecId.subtlety => 0xFFB070FF,
    HeroSpecId.beastMastery => 0xFF90E060,
    HeroSpecId.marksmanship => 0xFF60D8A0,
    HeroSpecId.survival => 0xFFE0A050,
    HeroSpecId.feral => 0xFFE09050,
    HeroSpecId.guardian => 0xFFC07840,
    // Mage / cloth casters
    HeroSpecId.arcane => 0xFFB020FF,
    HeroSpecId.fire => 0xFFFF4010,
    HeroSpecId.frostMage => 0xFF70E8FF,
    HeroSpecId.affliction => 0xFFC060F0,
    HeroSpecId.demonology => 0xFFFF7050,
    HeroSpecId.destruction => 0xFFFF6040,
    HeroSpecId.shadow => 0xFFB070E8,
    HeroSpecId.balance => 0xFFF0C040,
    // Healer body
    HeroSpecId.holyPaladin => 0xFFFFF080,
    HeroSpecId.protPaladin => 0xFF88B0FF,
    HeroSpecId.discipline => 0xFFFFF8E8,
    HeroSpecId.holyPriest => 0xFFFFE090,
    HeroSpecId.elemental => 0xFF70C8FF,
    HeroSpecId.restorationShaman => 0xFF60F0C0,
    HeroSpecId.restorationDruid => 0xFF70F070,
  };

  /// Warrior stances and death knight presences. The cloth tint alone did
  /// not read as a body at phone size.
  static bool hasStanceBody(HeroSpecId specId) => switch (specId) {
    HeroSpecId.arms ||
    HeroSpecId.fury ||
    HeroSpecId.protection ||
    HeroSpecId.blood ||
    HeroSpecId.frostDk ||
    HeroSpecId.unholy => true,
    _ => false,
  };

  /// Cloth tint. Colorblind play pushes green cloth toward cyan so it
  /// does not sit on the same brown as red specs.
  static int clothArgb(HeroSpecId specId, {required bool colorblind}) {
    final raw = ownedBodyTintArgb(specId);
    if (!colorblind) return raw;
    final r = (raw >> 16) & 0xFF;
    final g = (raw >> 8) & 0xFF;
    final b = raw & 0xFF;
    if (g > r + 18 && g >= b) {
      final nb = (b + 120).clamp(0, 255);
      final ng = (g * 0.7).round().clamp(0, 255);
      return 0xFF000000 | (r << 16) | (ng << 8) | nb;
    }
    return raw;
  }

  /// One-line fantasy for unlock toast / Meet card (GEAR/SYSTEMS meetBlurb).
  static String meetBlurb(HeroSpecId specId) => fantasyLine(specId);

  /// One-line fantasy for unlock toast / reveal card.
  static String fantasyLine(HeroSpecId specId) {
    return switch (specId) {
      HeroSpecId.arms => 'Sweeping arms — cleave the pack.',
      HeroSpecId.fury => 'Dual rage — hit hard, hit often.',
      HeroSpecId.protection => 'Shield wall — hold the line.',
      HeroSpecId.holyPaladin => 'Holy light — plate healer.',
      HeroSpecId.protPaladin => 'Consecrated tank — righteous fury.',
      HeroSpecId.retribution => 'Holy strike — melee crusader.',
      HeroSpecId.beastMastery => 'Pet power — the beast fights beside you.',
      HeroSpecId.marksmanship => 'Aimed shots — clean single-target.',
      HeroSpecId.survival => 'Traps and kite — messy survival.',
      HeroSpecId.assassination => 'Bleeds, then a combo finisher.',
      HeroSpecId.combat => 'Combat blades — combo pressure.',
      HeroSpecId.subtlety => 'Shadows and openers.',
      HeroSpecId.discipline => 'Shields and triage.',
      HeroSpecId.holyPriest => 'Holy waves — party heal.',
      HeroSpecId.shadow => 'DoTs from the void.',
      HeroSpecId.blood => 'Selfish tank — blood for blood.',
      HeroSpecId.frostDk => 'Frost and howls — icy pressure.',
      HeroSpecId.unholy => 'Disease and ghouls.',
      HeroSpecId.elemental => 'Lightning, lava, and Earthquake on packs.',
      HeroSpecId.enhancement => 'Stormstrike — melee and storm.',
      HeroSpecId.restorationShaman => 'Riptide and a party heal pulse.',
      HeroSpecId.arcane => 'Charge and dump — mana missiles.',
      HeroSpecId.fire => 'Hot Streak pyroblasts.',
      HeroSpecId.frostMage => 'Freeze and shatter.',
      HeroSpecId.affliction => 'Stack the curses.',
      HeroSpecId.demonology => 'Demons fight for you.',
      HeroSpecId.destruction => 'Chaos bolts — big nukes.',
      HeroSpecId.balance => 'Moonfire and stars.',
      HeroSpecId.feral => 'Bleeds and bites.',
      HeroSpecId.guardian => 'Bear form — swipe and thrash the pack.',
      HeroSpecId.restorationDruid => 'HoTs that keep ticking.',
    };
  }

  /// Visible kit hook for Meet / Ascend teasers (what to watch in combat).
  static String meetHook(HeroSpecId specId) {
    return switch (specId) {
      HeroSpecId.arms => 'Watch Sweeping Strikes cleave, then Bladestorm.',
      HeroSpecId.fury => 'Watch Bloodthirst rage and Reck windows.',
      HeroSpecId.protection => 'Watch Shield Slam + block fantasy.',
      HeroSpecId.holyPaladin => 'Watch Beacon peels and Holy Shock smite.',
      HeroSpecId.protPaladin => 'Watch Consecration and Holy Shield blocks.',
      HeroSpecId.retribution => 'Watch Crusader Strike pressure.',
      HeroSpecId.beastMastery => 'Watch the pet melt with you.',
      HeroSpecId.marksmanship => 'Watch Aimed Shot, then Volley the pack.',
      HeroSpecId.survival => 'Watch traps and Explosive Shot.',
      HeroSpecId.assassination =>
        'Watch Garrote bleed, then Envenom spends combo.',
      HeroSpecId.combat => 'Watch Sinister → Eviscerate chains.',
      HeroSpecId.subtlety => 'Watch openers from stealth.',
      HeroSpecId.discipline => 'Watch shields land before damage.',
      HeroSpecId.holyPriest => 'Watch Circle of Healing splashes.',
      HeroSpecId.shadow => 'Watch DoTs blanket the pack.',
      HeroSpecId.blood => 'Watch self-heals while tanking.',
      HeroSpecId.frostDk => 'Watch Hungering Cold freeze, then shatter.',
      HeroSpecId.unholy => 'Watch diseases and ghoul assists.',
      HeroSpecId.elemental =>
        'Watch Lightning, Lava Burst, and Earth Shock echo for about half.',
      HeroSpecId.enhancement => 'Watch Stormstrike melee swings.',
      HeroSpecId.restorationShaman => 'Watch Riptide / Chain Heal.',
      HeroSpecId.arcane => 'Watch charge stacks then missiles.',
      HeroSpecId.fire => 'Watch Hot Streak Pyroblasts.',
      HeroSpecId.frostMage => 'Watch freeze into shatter.',
      HeroSpecId.affliction => 'Watch curses stack and drain.',
      HeroSpecId.demonology => 'Watch demons join the fight.',
      HeroSpecId.destruction => 'Watch Chaos Bolt nukes.',
      HeroSpecId.balance => 'Watch Moonfire / Starfall.',
      HeroSpecId.feral => 'Watch bleeds, Swipe, and Thrash.',
      HeroSpecId.guardian => 'Watch Swipe / Thrash / bear threat.',
      HeroSpecId.restorationDruid => 'Watch Rejuvenation HoTs tick.',
    };
  }

  /// Meet card body: fantasy + combat hook.
  static String meetDetail(HeroSpecId specId) =>
      '${meetBlurb(specId)} ${meetHook(specId)}';

  static HeroSpecId? tryParseSpec(String name) {
    for (final id in HeroSpecId.values) {
      if (id.name == name) return id;
    }
    return null;
  }
}
