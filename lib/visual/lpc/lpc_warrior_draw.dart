import 'lpc_fight_draw.dart';

export 'lpc_fight_draw.dart' show LpcFightDraw;

@Deprecated('Use LpcFightDraw')
abstract final class LpcWarriorDraw {
  static const artPixels = LpcFightDraw.artPixels;

  static double drawSpan(double layoutSize) => LpcFightDraw.drawSpan(layoutSize);
}