/// How many floor tiles fit across the dungeon stage (phone “view scale”).
enum DungeonZoom {
  /// Larger sprites — less of the floor in view.
  close,

  /// Default ~16 tiles wide on phones (was 20 before 1.16: heroes read
  /// bigger; Robert-approved zoom change, camera taus untouched).
  normal,

  /// Smaller sprites — more of the floor in view.
  wide;

  double get targetCols => switch (this) {
    DungeonZoom.close => 13,
    DungeonZoom.normal => 16,
    DungeonZoom.wide => 20,
  };

  String get settingsLabel => switch (this) {
    DungeonZoom.close => 'Dungeon view · Close',
    DungeonZoom.normal => 'Dungeon view · Normal',
    DungeonZoom.wide => 'Dungeon view · Wide',
  };

  String get settingsHint => switch (this) {
    DungeonZoom.close => 'Bigger sprites · less floor in view',
    DungeonZoom.normal => 'Default dungeon framing',
    DungeonZoom.wide => 'See more of the floor at once',
  };

  /// Compact in-dungeon chip label.
  String get hudChipLabel => switch (this) {
    DungeonZoom.close => 'NEAR',
    DungeonZoom.normal => 'MID',
    DungeonZoom.wide => 'FAR',
  };

  /// Closest pinch (bigger sprites). Furthest still reads on a phone.
  static const double viewColsMin = 12;
  static const double viewColsMax = 36;

  static double clampCols(double cols) => cols.clamp(viewColsMin, viewColsMax);

  /// Settings row. Presets keep their names; a pinch in between shows the count.
  static String labelForCols(double cols) {
    for (final zoom in DungeonZoom.values) {
      if ((cols - zoom.targetCols).abs() < 0.35) return zoom.settingsLabel;
    }
    return 'Dungeon view · ${cols.round()}';
  }

  static const String pinchHint =
      'Pinch the dungeon with two fingers. Tap here for Close, Normal, or Wide.';

  DungeonZoom get next => switch (this) {
    DungeonZoom.close => DungeonZoom.normal,
    DungeonZoom.normal => DungeonZoom.wide,
    DungeonZoom.wide => DungeonZoom.close,
  };

  static DungeonZoom fromJson(Object? raw) {
    if (raw is String) {
      return switch (raw) {
        'close' => DungeonZoom.close,
        'wide' => DungeonZoom.wide,
        'normal' => DungeonZoom.normal,
        _ => DungeonZoom.normal,
      };
    }
    return DungeonZoom.normal;
  }
}
