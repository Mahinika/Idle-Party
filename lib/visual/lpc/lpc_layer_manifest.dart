import 'dart:convert';

import '../body_family.dart';

/// One recoloured LPC sheet in one material, as a strip with a cell per
/// output frame (`assets/custom/char/warrior/lpc/layers/<file>`).
///
/// Written by `tool/lpc_layers/export.py`.
class LpcLayerPart {
  const LpcLayerPart({
    required this.id,
    required this.variant,
    required this.file,
    required this.z,
    required this.order,
    required this.kind,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.present,
  });

  factory LpcLayerPart.fromJson(Map<String, dynamic> j) => LpcLayerPart(
    id: j['id'] as String,
    variant: j['variant'] as String,
    file: j['file'] as String,
    z: j['z'] as int,
    order: j['order'] as int,
    kind: j['kind'] as String,
    x: j['x'] as int,
    y: j['y'] as int,
    w: j['w'] as int,
    h: j['h'] as int,
    present: [for (final v in j['present'] as List) v == 1],
  );

  final String id;
  final String variant;
  final String file;
  final int z;

  /// Global insertion order; breaks z ties like the prototype stack.
  final int order;

  /// `body`, `weapon` or `shield`.
  final String kind;

  /// Where cell (0,0) sits on the 128×128 frame.
  final int x;
  final int y;
  final int w;
  final int h;

  /// Whether the part draws anything in each output frame.
  final List<bool> present;
}

/// Per output frame effects, applied after the stack is flattened.
class LpcLayerFrame {
  const LpcLayerFrame({
    this.dx = 0,
    this.dy = 0,
    this.lean = 0,
    this.fx,
    this.ghostDx = 0,
    this.sparkX = 52,
    this.sparkY = 66,
    this.raiseShield = false,
    this.weaponTail = false,
  });

  factory LpcLayerFrame.fromJson(Map<String, dynamic> j) {
    final spark = j['spark'] as List?;
    return LpcLayerFrame(
      dx: (j['dx'] as int?) ?? 0,
      dy: (j['dy'] as int?) ?? 0,
      lean: (j['lean'] as int?) ?? 0,
      fx: j['fx'] as String?,
      ghostDx: (j['ghost_dx'] as int?) ?? 0,
      sparkX: spark == null ? 52 : spark[0] as int,
      sparkY: spark == null ? 66 : spark[1] as int,
      raiseShield: (j['raise_shield'] as bool?) ?? false,
      weaponTail: (j['weapon_tail'] as bool?) ?? false,
    );
  }

  final int dx;
  final int dy;
  final int lean;

  /// `flash`, `ghost`, `spark` or null.
  final String? fx;
  final int ghostDx;
  final int sparkX;
  final int sparkY;

  /// Shield parts above the body (z > 50) draw over everything (block).
  final bool raiseShield;

  /// Weapon parts sort after other parts of the same z (borrowed grip).
  final bool weaponTail;
}

class LpcLayerManifest {
  const LpcLayerManifest({
    required this.cell,
    required this.outline,
    required this.palette,
    required this.stems,
    required this.frames,
    required this.parts,
    this.stemOverrides = const {},
  });

  factory LpcLayerManifest.parse(String source) {
    final j = jsonDecode(source) as Map<String, dynamic>;
    final outline = (j['outline'] as List).cast<int>();
    return LpcLayerManifest(
      cell: j['cell'] as int,
      outline: (outline[0] << 16) | (outline[1] << 8) | outline[2],
      palette: [
        for (final c in j['palette'] as List)
          ((c as List)[0] as int) << 16 | (c[1] as int) << 8 | (c[2] as int),
      ],
      stems: {
        for (final e in (j['stems'] as Map<String, dynamic>).entries)
          e.key: (e.value as List).cast<int>(),
      },
      frames: [
        for (final f in j['frames'] as List)
          LpcLayerFrame.fromJson(f as Map<String, dynamic>),
      ],
      parts: [
        for (final p in j['parts'] as List)
          LpcLayerPart.fromJson(p as Map<String, dynamic>),
      ],
      stemOverrides: {
        for (final e
            in ((j['stem_overrides'] as Map<String, dynamic>?) ?? const {})
                .entries)
          e.key: (e.value as Map<String, dynamic>).cast<String, String>(),
      },
    );
  }

  @Deprecated('Use rootFor(BodyFamily.warrior) or rootFor(family)')
  static const root = 'assets/custom/char/warrior/lpc/layers';

  @Deprecated('Use assetPathFor(BodyFamily.warrior) or assetPathFor(family)')
  static const assetPath = '$root/layers.json';

  static String rootFor(BodyFamily family) =>
      'assets/custom/char/${family.name}/lpc/layers';

  static String assetPathFor(BodyFamily family) =>
      '${rootFor(family)}/layers.json';

  final int cell;

  /// 0xRRGGBB.
  final int outline;

  /// 0xRRGGBB, sorted like the Python palette (first nearest wins).
  final List<int> palette;

  /// Clip stem → output frame indices.
  final Map<String, List<int>> stems;
  final List<LpcLayerFrame> frames;
  final List<LpcLayerPart> parts;

  /// Worn variant → (clip stem → clip to play instead), e.g. a bow turns
  /// `attack` into `attack_ranged`.
  final Map<String, Map<String, String>> stemOverrides;

  int get frameCount => frames.length;

  Set<String> get variants => {for (final p in parts) p.variant};

  List<LpcLayerPart> partsFor(Iterable<String> variants) {
    final want = variants.toSet();
    return [
      for (final p in parts)
        if (want.contains(p.variant)) p,
    ];
  }

  @Deprecated('Use pathIn(BodyFamily.warrior, part) or pathIn(family, part)')
  static String pathOf(LpcLayerPart part) => '$root/${part.file}';

  static String pathIn(BodyFamily family, LpcLayerPart part) =>
      '${rootFor(family)}/${part.file}';

  /// Whether any worn part is a weapon or shield.
  bool armed(Iterable<String> variants) {
    final want = variants.toSet();
    return parts.any(
      (p) =>
          want.contains(p.variant) &&
          (p.kind == 'weapon' || p.kind == 'shield'),
    );
  }

  /// The clip to play for [stem] given what is worn: weapon overrides
  /// first, then `<stem>_unarmed` when nothing is held, else [stem].
  String resolveStem(String stem, Iterable<String> variants, {bool? armed}) {
    for (final v in variants) {
      final to = stemOverrides[v]?[stem];
      if (to != null && stems.containsKey(to)) return to;
    }
    final isArmed = armed ?? this.armed(variants);
    if (!isArmed && stems.containsKey('${stem}_unarmed')) {
      return '${stem}_unarmed';
    }
    return stems.containsKey(stem) ? stem : 'idle';
  }
}
