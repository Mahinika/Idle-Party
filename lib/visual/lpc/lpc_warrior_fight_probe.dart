import 'dart:ui' as ui;

import '../../models/hero.dart';
import 'lpc_fight_probe.dart';

export 'lpc_fight_probe.dart' show LpcFightProbe;

@Deprecated('Use LpcFightProbe')
class LpcWarriorFightProbe extends LpcFightProbe {
  const LpcWarriorFightProbe({
    super.key,
    required PartyHero hero,
    required Map<String, ui.Image> images,
    super.body,
    super.span,
    super.flagOn,
  }) : super(hero: hero, images: images);
}