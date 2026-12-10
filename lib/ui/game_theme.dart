import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Fonts are bundled under `assets/fonts/`. Never hit fonts.gstatic.com.
final bool bundledGoogleFonts = () {
  GoogleFonts.config.allowRuntimeFetching = false;
  return true;
}();

/// Shared Idle Party visual tokens. **Color literals live here** — other UI
/// files should use these names (combat VFX may still paint raw hex).
abstract final class GameTheme {
  // Button faces, chunky stone and buy-gold are IdlePalette colours
  // (lib/ui/idle_palette.dart); the rest moves over in later PRs.
  // —— Surfaces (cooler charcoal with warm torch accents) ——————————————
  static const Color ink = Color(0xFF0B0709);

  /// Android launch / system splash (`splash_ink` in colors.xml).
  static const Color systemSplashInk = Color(0xFF06080C);
  static const Color stoneDeep = Color(0xFF140D11);
  static const Color stone = Color(0xFF1C1318);
  static const Color stoneRaised = Color(0xFF291D23);
  static const Color panel = Color(0xFF22181D);
  static const Color panelInset = Color(0xFF170F14);

  /// Loot border colors (bag slots, gear rows).
  static const Color rarityCommon = Color(0xFF5A5040);
  static const Color rarityUncommon = Color(0xFF70C050);
  static const Color rarityRare = Color(0xFF5090E0);
  static const Color rarityLegendary = Color(0xFFFF8C40);

  /// Dark plate behind an epic or legendary name on the ground.
  static const Color lootNamePlate = Color(0xE6100C08);

  /// Floor pool for an epic drop, and the ground-name purple. Brighter
  /// than [tooltipEpic] so the pool reads on sand and the name clears
  /// 4.5:1 on [lootNamePlate]. The bag tooltip stays [tooltipEpic].
  static const Color lootGlowEpic = Color(0xFFCC77FF);

  /// Bag equip-chip fills (upgrade / blocked / neutral).
  static const Color equipChipBlocked = Color(0xFF2A241C);
  static const Color equipChipUpgrade = Color(0xFF2A3A1C);
  static const Color equipChipNeutral = Color(0xFF3A2A18);
  static const Color statDown = Color(0xFFE07060);

  /// WoW-style tooltip name colors (brighter than border tokens).
  static const Color tooltipCommon = Color(0xFFFFFFFF);
  static const Color tooltipUncommon = Color(0xFF1EFF00);
  static const Color tooltipRare = Color(0xFF0070DD);
  static const Color tooltipEpic = Color(0xFFA335EE);
  static const Color tooltipLegendary = Color(0xFFFF8000);
  static const Color tooltipBorderCommon = Color(0xFF9D9D9D);
  static const Color tooltipStatUp = Color(0xFF1EFF00);
  static const Color tooltipStatDown = Color(0xFFFF4040);
  static const Color tooltipGold = Color(0xFFFFD100);

  /// GEAR paper-doll backdrop.
  static const Color dollBackdropTop = Color(0xFF101820);
  static const Color dollBackdropBottom = Color(0xFF080C12);

  /// Combat HUD fills (bars, party rows, map captions).
  static const Color hudHpFill = Color(0xFF2A2218);
  static const Color hudManaFill = Color(0xFF1A2430);
  static const Color hudManaBright = Color(0xFF9AD0FF);
  static const Color hudCastOk = Color(0xFF009E73);
  static const Color hudHpLowCb = Color(0xFFD55E00);
  static const Color hudHpMidCb = Color(0xFFE69F00);
  static const Color hudHpDamage = Color(0xFFE05050);
  static const Color hudPartyRowHot = Color(0xFF4A3010);
  static const Color hudPartyRowWarm = Color(0xFF3A2A14);
  static const Color hudPartyRowIdle = Color(0xFF221810);
  static const Color hudSpiritText = Color(0xFFFFF0A8);
  static const Color hudManaText = Color(0xFF80C0FF);
  static const Color hudFarmGreen = Color(0xFF3A5018);

  /// Fight strip role marks (shield / cross / bow).
  static const Color roleIconShieldSteel = Color(0xFF5A7A9A);
  static const Color roleIconShieldRim = Color(0xFF8CB4D8);
  static const Color roleIconCrossGold = Color(0xFFD4A83A);
  static const Color roleIconCrossGreen = Color(0xFF5A9A5A);
  static const Color roleIconBowWood = Color(0xFF8B5A2B);
  static const Color roleIconBowString = Color(0xFFC9A66B);
  static const Color roleIconBowArrow = Color(0xFF9A8060);

  /// RUN / TODAY / ACCOUNT scope tones (hub + POWER section headers).
  /// Run scope is dusk lavender: green stays reserved for "this goes up".
  static const Color scopeRun = levelAccent;
  static const Color scopeToday = accentWarn;

  /// Account-scope section labels (MENU, ROSTER, ACTIVE, SOUND): muted
  /// gold from the dusk palette, not the old off-theme blue (6.6:1 on panel).
  static const Color scopeAccount = statSpeed;
  static const Color moss = Color(0xFF2F4A3C);
  static const Color mossLit = Color(0xFF7DCF9A);
  static const Color torch = Color(0xFFE4B04A);
  static const Color torchHot = Color(0xFFFFE2A8);

  /// Wisp gift core. Same pixels the overlay used to paint inline.
  static const Color wispGlow = Color(0xFFFFF6D0);
  static const Color parchment = Color(0xFFECE8DF);
  static const Color parchmentDim = Color(0xFFC2B4A4);
  static const Color blood = Color(0xFF8B3A2A);
  static const Color bloodLit = Color(0xFFE07058);
  static const Color clear = Color(0xFF7DCF9A);
  static const Color border = Color(0xFF4E3C42);
  static const Color borderLit = Color(0xFFC9A24A);
  static const Color accentInfo = Color(0xFF6EB6FF);
  static const Color accentWarn = Color(0xFFFFB454);

  /// Drop shadows — use these instead of one-off `Color(0x88…)`.
  /// Drop shadow under dungeon loot lines so they read on the floor.
  static const Color lootInkShadow = Color(0xE0100C08);

  static const Color shadow = Color(0x99000000);
  static const Color shadowMid = Color(0x88000000);
  static const Color shadowSoft = Color(0x66000000);
  static const Color shadowFaint = Color(0x44000000);

  /// Menu sheet surfaces (alpha baked so overlays stay `const`).
  static const Color scrim = Color(0xE00B0709);
  static const Color card = Color(0xCC1C1318);
  static const Color cardRaised = Color(0xCC291D23);
  static const Color sheet = Color(0xF01C1318);
  static const Color tooltipSheet = Color(0xF0140C08);

  /// GameButton faces.
  static const Color buttonBrownTop = Color(0xFF74472A);
  static const Color buttonBrownBottom = Color(0xFF3F200E);
  static const Color buttonGreyTop = Color(0xFF3C3533);
  static const Color buttonGreyBottom = Color(0xFF26201F);
  static const Color buttonRedTop = Color(0xFFC03A22);
  static const Color buttonRedBottom = Color(0xFF7A1E14);
  static const Color buttonDisabledTop = Color(0xFF211A1E);
  static const Color buttonDisabledBottom = Color(0xFF120D10);
  // ≥ 4.5:1 on the disabled face: a dead button reads as dead, not absent.
  static const Color buttonDisabledText = Color(0xFF948789);
  static const Color buttonDisabledBorder = buttonGreyTop;

  /// Buy semantics (Brick-style layout). Few colors, one meaning each:
  /// gold = buy / can afford, grey = locked / cannot afford, rose = the
  /// picked toggle (×1 / ×10 / MAX), purple = level and progress, green =
  /// the gain a buy gives, red = leave / danger.
  static const Color buyGoldTop = Color(0xFFEAC054);
  static const Color buyGoldBottom = Color(0xFFC89632);
  static const Color buyGoldShine = Color(0xFFFCE28C);
  static const Color buyGoldEdge = Color(0xFF2A190B);
  static const Color buyGoldText = Color(0xFF24140A);

  /// "Go" face (ENTER, START, CLAIM): warm amber, distinct from the muted
  /// gold that means buy / can afford.
  static const Color goTop = Color(0xFFE6A24C);
  static const Color goBottom = Color(0xFFC47C34);
  static const Color goShine = Color(0xFFF7D196);
  static const Color goText = Color(0xFF24140A);

  /// Essence spend face: the essence lavender, so an essence price never
  /// looks like a gold price.
  static const Color essenceBuyTop = Color(0xFF9C88CC);
  static const Color essenceBuyBottom = Color(0xFF8C78BC);
  static const Color essenceBuyShine = Color(0xFFC9BCEA);
  static const Color essenceBuyEdge = Color(0xFF1E1530);
  static const Color essenceBuyText = Color(0xFF160F22);

  static const Color buyGreyTop = Color(0xFF3D3337);
  static const Color buyGreyBottom = Color(0xFF2A2226);
  static const Color buyGreyShine = Color(0xFF52464B);
  static const Color buyGreyEdge = Color(0xFF110B0E);
  static const Color buyGreyText = Color(0xFFB3A69C);
  static const Color toggleOnTop = Color(0xFF7C4A70);
  static const Color toggleOnBottom = Color(0xFF55304C);
  static const Color toggleOnText = Color(0xFFF4D7A6);
  static const Color toggleOnShine = Color(0xFFA47896);

  /// Lantern-amber accent for the selected rim and text on stone
  /// (dusk theme "Skymning med hjältar"; 6.5:1 on chunkyStoneTop).
  static const Color toggleOnAccent = Color(0xFFE7A857);

  /// Selected row fill (plum, 33%) under a [toggleOnAccent] rim, for picks
  /// that are not buttons, such as the selected hero on the party line.
  static const Color selectedRowFill = Color(0x5555304C);

  // Stat accents for FORGE / CAMP rows (dusk theme, desaturated).
  static const Color statAttack = Color(0xFFB5523A); // brick
  static const Color statArmor = Color(0xFF5E6E96); // slate dusk
  // Dusk rose, not moss: the STA tile matches the brown/plum frames (F061).
  static const Color statVitality = Color(0xFF9A5A6E); // dusk rose
  static const Color statMove = Color(0xFFD9A45A); // lantern amber
  static const Color statSpeed = Color(0xFFC49A4E); // muted gold
  static const Color statCrit = Color(0xFFC8693A); // pumpkin
  static const Color statMastery = Color(0xFF8F74B8); // dusk violet
  static const Color chunkyStoneTop = Color(0xFF3C3533);
  static const Color chunkyStoneBottom = Color(0xFF26201F);
  static const Color boostOrangeTop = Color(0xFFD88238);
  static const Color boostOrangeBottom = Color(0xFFC47030);
  static const Color levelAccent = Color(0xFF9C88CC);
  static const Color levelAccentDeep = Color(0xFF3C2D57);

  /// Town square dusk. Static fills on the lawn card. Not a per-frame shader.
  /// The vignette is ink at the corners only; the yard center stays open.
  static const Color townVignette = Color(0x610B0709);

  /// Same ink as [townVignette] at alpha 0, so the radial fade has no second hue.
  static const Color townWashNone = Color(0x000B0709);

  /// Plum mist for the sky band (levelAccentDeep at low alpha).
  static const Color townFog = Color(0x383C2D57);

  /// [townFog] at alpha 0.
  static const Color townFogNone = Color(0x003C2D57);

  /// Hell's Gate only. Blood at 14%, over the square and under the name chips.
  static const Color townHellWash = Color(0x248B3A2A);

  /// Town foundation shadow ink (the sprites' contour colour).
  static const Color townShadowInk = Color(0xFF201612);

  /// Warm lamp light added onto the lawn under doors and street lamps.
  static const Color townLampLight = Color(0xFFFFB060);

  /// Forge chimney smoke, lit and shaded side.
  static const Color townSmokeLit = Color(0xFFCAC4CC);
  static const Color townSmokeShade = Color(0xFF948C9C);
  static const Color gainGreen = Color(0xFFAFCB8E);

  /// Dark rim under red (leave / danger) chunky buttons.
  static const Color chunkyRedEdge = Color(0xFF220A06);
  static const Color chunkyShadow = Color(0x99000000);

  /// Chunky face rim and drop depth. Light on purpose: the faces read as
  /// buttons without shouting over the town and the cave.
  static const double chunkyRim = 1;
  static const double chunkyDepth = 2;

  /// Visible face heights. The tap area around a face stays [minTouch] /
  /// [primaryTouch]; only the painted part is smaller.
  static const double chunkyFace = 36;
  static const double chunkyFaceDense = 32;

  /// GEAR doll wash + bag UP/BEST chip.
  static const Color dollGlow = Color(0x5540A090);
  static const Color mossChip = Color(0xEE1E4030);

  /// Dungeon stage dim when a menu or DPS meter sits on top.
  static const Color hudDimSoft = Color(0x4414100C);
  static const Color hudDim = Color(0x6614100C);

  /// Combat HUD wells (party strip, target chip, DPS meter).
  static const Color hudWell = Color(0xCC14110C);
  static const Color hudWellBorder = Color(0x665A5040);

  /// Farm / Ranked GR progress bar (Diablo 3 rift-style electric purple).
  static const Color riftBarFill = Color(0xFFB45CFF);
  static const Color riftBarFillHot = Color(0xFFE0A0FF);
  static const Color riftBarTrack = Color(0xFF1A1020);
  static const Color riftBarPace = Color(0xFF6EB6FF);
  static const Color hudFlaskUrgent = Color(0xEE4A2010);
  static const Color hudRowSelected = Color(0x331C1812);

  /// Feedback toast fills (celebrate / danger gradient ends).
  static const Color toastCelebrateTop = Color(0xEE1A2410);
  static const Color toastCelebrateBottom = Color(0xEE142018);
  static const Color toastDangerBottom = Color(0xEE3A1810);

  /// Tight HUD corners (not menu [radiusSm]).
  static const double radiusHud = 4;

  /// HUD currency capsules.
  static const double radiusPill = 12;

  /// Cross-platform comfort floor (Apple HIG / WCAG 2.5.5 AAA).
  static const double minTouch = 44;

  /// Primary CTAs (Material ~9mm / 48dp): ENTER, Ascend, MERGE.
  static const double primaryTouch = 48;

  /// Gap from screen / safe edge to HUD clusters.
  static const double edgeGap = 12;

  /// Gap between interactive clusters (Material ≥8dp).
  static const double clusterGap = 8;

  /// Bottom nav chrome height (minTouch + tight label pad).
  /// Dense so GEAR / dungeon keep room above the bar.
  static const double bottomNavHeight = minTouch + 8;

  /// Home and classic bars share this height so the label is not clipped.
  static double navBarExtent(double textScale) {
    final scale = textScale < 1 ? 1.0 : textScale;
    final capped = scale > typeScaleMax ? typeScaleMax : scale;
    return 64 * capped;
  }

  // —— Bottom nav slot fills (TT2-style color blocks) ————————————————
  static const Color navGear = Color(0xFF7A342C);
  static const Color navGold = Color(0xFF7A5528);
  static const Color navShop = Color(0xFF2E5578);
  static const Color navEssence = Color(0xFF3A4A62);
  static const Color navKey = Color(0xFF6A4420);
  static const Color navMore = Color(0xFF334050);
  static const Color navLeave = Color(0xFF8A3830);
  static const Color townLawnDusk = Color(0x593C2D57);
  static const Color townDollShadow = Color(0x66000000);

  /// Clearance above bottom nav for floating combat HUD.
  static const double hudAboveNav = clusterGap + 6;

  /// HUD pixel labels — keep readable on mobile chrome.
  static const double hudPixel = 9;
  static const double hudPixelComfort = 12;

  /// Five-wide home party strip — smaller base so names still scale with
  /// the OS and fit ~6 chars at 360 dp / [typeScaleMax].
  static const double hudPixelPartyDense = 8;

  /// Modern menu radii.
  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 18;

  /// Dungeon HUD density — shipping product is phone-only; always compact.
  static bool isCompactWidth(BuildContext context) => isPhoneWidth(context);

  /// Shipping portrait phone width (Samsung A56 ≈ 360; band ~360–430).
  ///
  /// Idle Party is phone-only — menus and chrome always use this layout, even
  /// when a wide browser forgets device metrics. Do not reintroduce tablet /
  /// desktop menu branches.
  ///
  /// The `context` width check is intentionally a verified-not-real dead
  /// branch (always `true`). Portrait phone is the only shipping product.
  static bool isPhoneWidth(BuildContext context) {
    // Width ignored on purpose — product chrome is always the phone band.
    return true;
  }

  /// Short phone / landscape-short: hub CTAs must collapse.
  static bool isShortHeight(BuildContext context) {
    return MediaQuery.sizeOf(context).height < 720;
  }

  /// Bottom inset for [Positioned] combat HUD inside the dungeon stage.
  /// Nav floats over the map in dungeon — reserve bar + home-indicator height.
  static double combatHudBottom(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1.0);
    final gap = hudAboveNav + (scale > 1.05 ? 4.0 : 0.0);
    final inset = MediaQuery.paddingOf(context).bottom;
    // Tip line above tabs (~14) + tab row + OS inset.
    return gap + navBarExtent(scale) + inset + 14;
  }

  /// Compose OS Dynamic Type with in-game slider (do not replace OS alone).
  static TextScaler composeTextScaler({
    required TextScaler platform,
    required double gameScale,
  }) {
    final os = platform.scale(1.0);
    // Match the settings slider (kUiTextScaleMax). Do not cap below it.
    final combined = (os * gameScale).clamp(0.80, typeScaleMax);
    return TextScaler.linear(combined);
  }

  /// Highest combined text scale the slider can ask for. OS scale still
  /// multiplies; this is the ceiling, not a replacement for the OS scaler.
  static const double typeScaleMax = 1.45;

  /// Headers / titles (pixel — combat HUD + tiny tags).
  static final Map<int, TextStyle> _pixelCache = <int, TextStyle>{};
  static final Map<int, TextStyle> _bodyCache = <int, TextStyle>{};
  static final Map<int, TextStyle> _buttonCache = <int, TextStyle>{};
  static final Map<int, TextStyle> _titleCache = <int, TextStyle>{};

  static TextStyle pixel({
    double size = 11,
    Color color = torchHot,
    double height = 1.4,
  }) => pixelCached(size: size, color: color, height: height);

  /// Same as [pixel] — explicit name for hot paint paths.
  static TextStyle pixelCached({
    double size = 11,
    Color color = torchHot,
    double height = 1.4,
  }) {
    // Callers pass hudPixel or hudPixelComfort. Sub-9 requests are not
    // promoted; the type-ramp test rejects them in menu code.
    assert(size >= hudPixel, 'Pixel size $size is below hudPixel $hudPixel');
    final key = Object.hash(size, color.toARGB32(), height);
    return _pixelCache.putIfAbsent(
      key,
      () => GoogleFonts.pressStart2p(
        fontSize: size,
        color: color,
        height: height,
        shadows: const [
          Shadow(color: shadow, offset: Offset(1, 1), blurRadius: 0),
        ],
      ),
    );
  }

  /// VT323 and Cinzel have no arrows (U+2190..2193) or the small
  /// triangles, star and circle arrow some copy uses. Every text
  /// style falls back to [glyphFallbackFamily] for those, so copy can keep
  /// "→" without a hole in the line.
  static const String glyphFallbackFamily = 'IdleArrows';
  static const List<String> glyphFallback = [glyphFallbackFamily];
  static const String glyphFallbackAsset =
      'assets/fonts/IdleArrows-Regular.ttf';

  /// Registers [glyphFallbackFamily] from the bundle. The app gets it from
  /// the pubspec font list; tests (asset fonts off) call this.
  static Future<void> loadGlyphFallback() async {
    if (_glyphFallbackLoaded) return;
    _glyphFallbackLoaded = true;
    final loader = FontLoader(glyphFallbackFamily)
      ..addFont(rootBundle.load(glyphFallbackAsset));
    await loader.load();
  }

  static bool _glyphFallbackLoaded = false;

  /// Menu / sheet titles — premium forge display (not pixel glitter).
  static TextStyle menuTitle({double size = 18, Color color = parchment}) {
    final key = Object.hash(size, color.toARGB32());
    return _titleCache.putIfAbsent(
      key,
      () => GoogleFonts.cinzel(
        fontSize: size,
        color: color,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
        height: 1.15,
      ).copyWith(fontFamilyFallback: glyphFallback),
    );
  }

  /// Readable body / HUD copy.
  static TextStyle body({double size = 17, Color color = parchment}) {
    final key = Object.hash(size, color.toARGB32());
    return _bodyCache.putIfAbsent(
      key,
      () => GoogleFonts.vt323(
        fontSize: size,
        color: color,
        height: 1.2,
      ).copyWith(fontFamilyFallback: glyphFallback),
    );
  }

  /// Button labels — large VT323 so long words stay legible.
  static TextStyle button({double size = 20, Color color = parchment}) {
    final key = Object.hash(size, color.toARGB32());
    return _buttonCache.putIfAbsent(
      key,
      () => GoogleFonts.vt323(
        fontSize: size,
        color: color,
        height: 1.05,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.8,
      ).copyWith(fontFamilyFallback: glyphFallback),
    );
  }

  /// Semantic ramp. Menus use these. Do not pass a free size.
  static const double typeTitle = 18;

  /// Between the page title and body. Must stay above [typeBody].
  static const double typeSection = 16;
  static const double typeBody = 14;
  static const double typeHint = 12;
  static const double typeButton = 19;
  static const double typeButtonDense = 15;

  /// Icon steps: row, navigation, hero/showcase.
  static const double iconList = 18;
  static const double iconNav = 24;
  static const double iconShowcase = 32;

  static TextStyle title({Color color = parchment}) =>
      menuTitle(size: typeTitle, color: color);

  /// Settings → Readable text. Section, body and hint grow one step so
  /// menu copy is easier to read; titles, buttons and combat stay put.
  /// Mirrors `roi2.readableType`; `_LiveTextScale` in main.dart syncs it and
  /// rebuilds the tree when it flips.
  static bool readableType = false;

  /// Extra size added to the body roles while [readableType] is on.
  static const double readableBoost = 2;

  /// Live sizes for the body roles. Layout math that sizes a box for
  /// [readable] or [hint] text should use these, not the const ramp.
  static double get sectionSize => readableType ? typeSection + 1 : typeSection;
  static double get bodySize =>
      readableType ? typeBody + readableBoost : typeBody;
  static double get hintSize =>
      readableType ? typeHint + readableBoost : typeHint;

  static TextStyle section({Color color = parchment}) =>
      body(size: sectionSize, color: color);

  static TextStyle readable({Color color = parchment}) =>
      body(size: bodySize, color: color);

  static TextStyle hint({Color color = parchmentDim}) =>
      body(size: hintSize, color: color);

  /// Brief combat labels. [comfort] is the only larger combat step.
  static TextStyle combat({
    Color color = torchHot,
    bool comfort = false,
    double height = 1.4,
  }) => pixel(
    size: comfort ? hudPixelComfort : hudPixel,
    color: color,
    height: height,
  );

  /// Home fight strip when five heroes share one row (still uses [MediaQuery] scale).
  static TextStyle combatPartyStripDense({Color color = parchment}) =>
      GoogleFonts.pressStart2p(
        fontSize: hudPixelPartyDense,
        color: color,
        height: 1.15,
        shadows: const [
          Shadow(color: shadow, offset: Offset(1, 1), blurRadius: 0),
        ],
      ).copyWith(fontFamilyFallback: glyphFallback);
}
