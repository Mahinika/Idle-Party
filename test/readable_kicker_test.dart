import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/ui/shell/dungeon_top_hud.dart';

void main() {
  test('readable text keeps the door count, not the pack job', () {
    expect(readableKicker('swarm · 6 to the door'), '6 to the door');
    expect(readableKicker('hall · 6 to the door'), '6 to the door');
    expect(readableKicker('ranged back'), 'ranged back');
    expect(readableKicker('BOSS NEXT'), 'BOSS NEXT');
  });
}
