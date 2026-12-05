import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../models/hero.dart';
import '../body_family.dart';
import '../character_visual_pose.dart';
import '../hero_anim_state.dart';
import 'lpc_warrior_flags.dart';
import '../rig/hero_rig_painter.dart';
import 'lpc_warrior_painter.dart';

/// Single-frame LPC vs rig preview at fight map span (artifact / QA).
class LpcWarriorFightProbe extends StatelessWidget {
  const LpcWarriorFightProbe({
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
      painter: _LpcWarriorFightProbePainter(
        hero: hero,
        images: images,
        body: body,
        flagOn: flagOn,
      ),
    );
  }
}

class _LpcWarriorFightProbePainter extends CustomPainter {
  _LpcWarriorFightProbePainter({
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
        LpcWarriorPaperdollFlags.enabled &&
        BodyFamilyCatalog.familyFor(hero) == BodyFamily.warrior;
    if (useLpc &&
        LpcWarriorPainter.paint(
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
  bool shouldRepaint(covariant _LpcWarriorFightProbePainter oldDelegate) =>
      !identical(hero, oldDelegate.hero) ||
      hero.equipped != oldDelegate.hero.equipped ||
      flagOn != oldDelegate.flagOn;
}