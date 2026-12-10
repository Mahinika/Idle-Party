import 'dart:ui' as ui;

import '../../models/hero.dart';
import '../character_visual_pose.dart';
import '../hero_anim_state.dart';
import 'lpc_fight_painter.dart';

export 'lpc_fight_painter.dart' show LpcFightPainter;

@Deprecated('Use LpcFightPainter')
abstract final class LpcWarriorPainter {
  static bool paint(
    ui.Canvas canvas,
    ui.Offset center,
    double size, {
    required CharacterVisualPose pose,
    required Map<String, ui.Image> images,
    required PartyHero hero,
    double alpha = 1,
    bool dodging = false,
    bool parrying = false,
  }) =>
      LpcFightPainter.paint(
        canvas,
        center,
        size,
        pose: pose,
        images: images,
        hero: hero,
        alpha: alpha,
        dodging: dodging,
        parrying: parrying,
      );

  static Set<String> pathsForHero(PartyHero hero, HeroAnimPose anim) =>
      LpcFightPainter.pathsForHero(hero, anim);
}