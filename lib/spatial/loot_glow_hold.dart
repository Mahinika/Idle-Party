/// Screen-space epic and legendary glow that outlives the fight floor.
///
/// The picture is not saved. Credit stays on the loot grant. This only
/// remembers where to keep painting after the floor layer is torn down.
class LootGlowPicture {
  LootGlowPicture({
    required this.key,
    required this.rarityIndex,
    required this.label,
    required this.worldX,
    required this.worldY,
    required this.remain,
    this.carried = false,
  });

  final String key;
  final int rarityIndex;
  final String label;
  final double worldX;
  final double worldY;
  double remain;
  bool carried;
  double? screenX;
  double? screenY;
  double screenTile = 22;
}

abstract final class LootGlowHold {
  static final pictures = <LootGlowPicture>[];

  /// Tests compare credit with the layer off. Live play records.
  static bool record = true;

  /// The overlay starts its clock when a picture is carried off the floor.
  static void Function()? onCarry;

  static double _viewX = 0;
  static double _viewY = 0;
  static double _originX = 0;
  static double _originY = 0;
  static double _tile = 22;
  static bool _hasCamera = false;

  static void clear() {
    pictures.clear();
    _hasCamera = false;
  }

  static void adopt({
    required String key,
    required int rarityIndex,
    required String label,
    required double worldX,
    required double worldY,
    required double remain,
    required bool carried,
  }) {
    if (!record || key.isEmpty || remain <= 0.02) return;
    for (final picture in pictures) {
      if (picture.key != key) continue;
      if (remain > picture.remain) picture.remain = remain;
      if (carried) picture.carried = true;
      if (!picture.carried) _place(picture);
      if (picture.carried) onCarry?.call();
      return;
    }
    final picture = LootGlowPicture(
      key: key,
      rarityIndex: rarityIndex,
      label: label,
      worldX: worldX,
      worldY: worldY,
      remain: remain,
      carried: carried,
    );
    _place(picture);
    pictures.add(picture);
    if (picture.carried) onCarry?.call();
  }

  /// Last fight camera, in global pixels. Carried glows keep that spot.
  static void noteViewport({
    required double globalX,
    required double globalY,
    required double originX,
    required double originY,
    required double tile,
  }) {
    if (!tile.isFinite || tile <= 1) return;
    _viewX = globalX;
    _viewY = globalY;
    _originX = originX;
    _originY = originY;
    _tile = tile;
    _hasCamera = true;
    for (final picture in pictures) {
      if (picture.carried) continue;
      _place(picture);
    }
  }

  static void _place(LootGlowPicture picture) {
    if (!_hasCamera) return;
    picture.screenTile = _tile;
    picture.screenX = _viewX + _originX + picture.worldX * _tile;
    picture.screenY = _viewY + _originY + picture.worldY * _tile;
  }

  static void tick(double dt) {
    if (dt <= 0) return;
    pictures.removeWhere((picture) {
      if (!picture.carried) return false;
      picture.remain -= dt;
      return picture.remain <= 0;
    });
  }
}
