import 'dart:ui' as ui;

import '../../models/hero.dart';
import 'lpc_fight_body_art.dart';

export 'lpc_fight_body_art.dart' show LpcFightBodyArt;

@Deprecated('Use LpcFightBodyArt')
abstract final class LpcWarriorBodyArt {
  static List<String> partyFramePaths(Iterable<PartyHero> heroes) =>
      LpcFightBodyArt.partyFramePaths(heroes);

  static List<String> idlePathsForParty(Iterable<PartyHero> heroes) =>
      LpcFightBodyArt.idlePathsForParty(heroes);

  static List<String> pathsMissingFrom(
    Map<String, ui.Image> loaded,
    Iterable<PartyHero> heroes, {
    bool idleOnly = false,
  }) =>
      LpcFightBodyArt.pathsMissingFrom(
        loaded,
        heroes,
        idleOnly: idleOnly,
      );

  static Future<int> loadMissingInto(
    Map<String, ui.Image> target,
    Iterable<PartyHero> heroes, {
    required Future<ui.Image?> Function(String path, {int targetWidth}) load,
    int targetWidth = 128,
    bool idleOnly = false,
  }) =>
      LpcFightBodyArt.loadMissingInto(
        target,
        heroes,
        load: load,
        targetWidth: targetWidth,
        idleOnly: idleOnly,
      );

  static bool partyNeedsLpc(Iterable<PartyHero> heroes) =>
      LpcFightBodyArt.partyNeedsLpc(heroes);
}