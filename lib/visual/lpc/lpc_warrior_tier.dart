import '../../models/hero.dart';
import 'lpc_gear_tier.dart';

export 'lpc_gear_tier.dart' show LpcGearTier, LpcGearTierResolver;

@Deprecated('Use LpcGearTier')
typedef LpcWarriorGearTier = LpcGearTier;

@Deprecated('Use LpcGearTierResolver')
abstract final class LpcWarriorGearTierResolver {
  static LpcWarriorGearTier forHero(PartyHero hero) =>
      LpcGearTierResolver.forHero(hero);

  static String folder(LpcWarriorGearTier tier) =>
      LpcGearTierResolver.folder(tier);
}