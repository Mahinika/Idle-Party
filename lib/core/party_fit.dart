import '../models/hero_spec.dart';
import 'hero_identity.dart';

/// D2: what a class brings to the party, said before the player picks it.
/// Copy only; stats and kits do not change.
abstract final class PartyFit {
  static const String bringsLead = 'Brings: ';

  /// "Brings: Shield wall — hold the line."
  static String bringsLine(HeroSpecId id) =>
      '$bringsLead${HeroIdentity.fantasyLine(id)}';
}
