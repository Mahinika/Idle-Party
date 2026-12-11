import 'dart:math' as math;

import '../../models/hero.dart';
import '../../models/hero_spec.dart';

/// Where the mage Ball picture leaves the body.
///
/// The ready staff is vertical in the right hand. On the cast that hand is
/// raised beside the hood. The sim bolt still starts on the body. This only
/// moves the drawn fireball so the bright end sits out from that hand and
/// the tail does not cross the hood. It fades out as the bolt flies.
abstract final class LpcMageCastGrip {
  /// Specs that wear the mage LPC body. Shadow keeps the healer body.
  static bool mageBody(HeroSpecId? spec) {
    if (spec == null || spec == HeroSpecId.shadow) return false;
    return HeroSpecs.def(spec).gearAffinity == HeroRole.mage;
  }

  /// Picture shift in tiles, and how much of the trail to keep (1 = full).
  static ({double dx, double dy, double trailScale}) fireLead({
    required double vx,
    required double vy,
    required double distTiles,
  }) {
    final speed = math.sqrt(vx * vx + vy * vy);
    if (speed < 0.01) {
      return (dx: 0, dy: 0, trailScale: 1);
    }
    final fade = (1 - distTiles / 1.6).clamp(0.0, 1.0);
    if (fade <= 0) {
      return (dx: 0, dy: 0, trailScale: 1);
    }
    final ux = vx / speed;
    final uy = vy / speed;
    // Image-right staff. A bolt going left mirrors with the body.
    final tipX = vx < 0 ? -0.34 : 0.34;
    const tipY = -0.16;
    const along = 0.18;
    return (
      dx: (tipX + ux * along) * fade,
      dy: (tipY + uy * along) * fade,
      trailScale: 1 - 0.55 * fade,
    );
  }
}
