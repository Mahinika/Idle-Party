import 'dart:ui' show Color;

/// Idle Party shared palette: the one list of colours that tiles, button
/// faces, frames and icons are drawn from, so the whole game reads as one
/// set. 30 colours, built around the LPC heroes (warm ink, skin, leather,
/// gold) with one short dark-to-light ramp per zone tone: lava red, crypt
/// green, cave blue.
///
/// Mirror of `tool/idle_palette.py`, which `tool/palette_snap.py` uses to
/// snap PNG art offline. `test/idle_palette_test.dart` keeps the two lists
/// equal. Change both together.
///
/// Every entry is `const`: using the palette costs nothing at run time.
abstract final class IdlePalette {
  static const Color ink = Color(0xFF141012);
  static const Color night = Color(0xFF26201F);
  static const Color stone = Color(0xFF3C3533);
  static const Color slate = Color(0xFF5E5652);
  static const Color ash = Color(0xFF8F8478);
  static const Color parchment = Color(0xFFECE6D6);
  static const Color bark = Color(0xFF3F200E);
  static const Color wood = Color(0xFF74472A);
  static const Color leather = Color(0xFFA36E46);
  static const Color skin = Color(0xFFD2A670);
  static const Color brass = Color(0xFFC89632);
  static const Color gold = Color(0xFFEAC054);
  static const Color glow = Color(0xFFFCE28C);
  static const Color wine = Color(0xFF22090A);
  static const Color rust = Color(0xFF44120E);
  static const Color blood = Color(0xFF7A1E14);
  static const Color ember = Color(0xFFC03A22);
  static const Color flame = Color(0xFFF46A30);
  static const Color deepmoss = Color(0xFF0E1A14);
  static const Color moss = Color(0xFF1E3228);
  static const Color fern = Color(0xFF355A44);
  static const Color leaf = Color(0xFF5E8A6A);
  static const Color sage = Color(0xFF9CC0A0);
  static const Color abyss = Color(0xFF0E1424);
  static const Color navy = Color(0xFF1A2A48);
  static const Color deep = Color(0xFF2C4F80);
  static const Color sky = Color(0xFF3F8AC8);
  static const Color ice = Color(0xFF8CD0F4);
  static const Color plum = Color(0xFF3C2D57);
  static const Color lilac = Color(0xFF9C88CC);

  /// Every colour, in the same order as `tool/idle_palette.py`.
  static const List<Color> all = [
    ink,
    night,
    stone,
    slate,
    ash,
    parchment,
    bark,
    wood,
    leather,
    skin,
    brass,
    gold,
    glow,
    wine,
    rust,
    blood,
    ember,
    flame,
    deepmoss,
    moss,
    fern,
    leaf,
    sage,
    abyss,
    navy,
    deep,
    sky,
    ice,
    plum,
    lilac,
  ];

  /// Zone tone ramps, dark to light.
  static const List<Color> lavaRed = [wine, rust, blood, ember, flame];
  static const List<Color> cryptGreen = [deepmoss, moss, fern, leaf, sage];
  static const List<Color> caveBlue = [abyss, navy, deep, sky, ice];
}
