import 'package:flutter_test/flutter_test.dart';
import 'package:idle_party/core/hero_identity.dart';
import 'package:idle_party/core/party_fit.dart';
import 'package:idle_party/models/hero_spec.dart';

void main() {
  test('every spec says what it brings', () {
    for (final id in HeroSpecId.values) {
      final line = PartyFit.bringsLine(id);
      expect(line, startsWith(PartyFit.bringsLead));
      expect(line, endsWith(HeroIdentity.fantasyLine(id)));
      expect(line.length, lessThan(70), reason: id.name);
    }
  });

  test('a tank and a healer read differently', () {
    expect(
      PartyFit.bringsLine(HeroSpecId.protection),
      isNot(PartyFit.bringsLine(HeroSpecId.holyPriest)),
    );
  });
}
