import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../models/hero.dart';
import '../character_visual_pose.dart';
import '../hero_anim_state.dart';
import '../rig/hero_rig_painter.dart';
import 'lpc_fight_painter.dart';
import 'lpc_frame_catalog.dart';
import 'lpc_warrior_flags.dart';

/// Single-frame LPC vs rig preview at fight map span (artifact / QA).
class LpcFightProbe extends StatelessWidget {
  const LpcFightProbe({
    super.key,
    required this.hero,
    required this.images,
    this.body,
    this.span = 96,
    this.flagOn = true,
  });

  final PartyHero hero;
  final Map<String, ui.Image> images;
  final ui.Image? body;
  final double span;
  final bool flagOn;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(span),
      painter: _LpcFightProbePainter(
        hero: hero,
        images: images,
        body: body,
        flagOn: flagOn,
      ),
    );
  }
}

class _LpcFightProbePainter extends CustomPainter {
  _LpcFightProbePainter({
    required this.hero,
    required this.images,
    required this.body,
    required this.flagOn,
  });

  final PartyHero hero;
  final Map<String, ui.Image> images;
  final ui.Image? body;
  final bool flagOn;

  @override
  void paint(Canvas canvas, Size size) {
    final pose = CharacterVisualPose.resolve(
      hero: hero,
      anim: const HeroAnimPose(kind: HeroAnimKind.idle, frame: 0),
      owned: true,
    );
    final center = Offset(size.width / 2, size.height / 2);
    final useLpc =
        flagOn &&
        LpcWarriorPaperdollFlags.fightEnabled &&
        LpcFrameCatalog.drawsHeroInFight(hero);
    if (useLpc &&
        LpcFightPainter.paint(
          canvas,
          center,
          size.shortestSide,
          pose: pose,
          images: images,
          hero: hero,
        )) {
      return;
    }
    if (!useLpc && body != null) {
      final imgs = Map<String, ui.Image>.of(images);
      final idle = pose.bodyIdleAsset;
      if (idle != null) imgs[idle] = body!;
      HeroRigPainter.paintOwned(
        canvas,
        center,
        size.shortestSide,
        body: body!,
        images: imgs,
        pose: pose,
        heroId: hero.id,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LpcFightProbePainter oldDelegate) =>
      !identical(hero, oldDelegate.hero) ||
      hero.equipped != oldDelegate.hero.equipped ||
      flagOn != oldDelegate.flagOn;
}