import 'game_state.dart';
import 'menu_router.dart';

/// "NEW!" flag on a bottom tab (ESSENCE, MAP, SHOP) that just unlocked.
/// It stays until the player opens the tab once. The "seen" mark is a tip
/// id in [GameState.seenTips], so it is saved with everything else.
abstract final class NewTabMark {
  static const Set<MenuRoute> routes = {
    MenuRoute.essence,
    MenuRoute.map,
    MenuRoute.shop,
  };

  static String tipId(MenuRoute route) => 'tab_seen:${route.name}';

  /// Call only for a tab that is unlocked. Players who already reborn have
  /// known these tabs for ages, so they never see the flag.
  static bool isNew(GameState s, MenuRoute route) =>
      routes.contains(route) &&
      s.ascensionLevel < 1 &&
      !s.seenTips.contains(tipId(route));
}
