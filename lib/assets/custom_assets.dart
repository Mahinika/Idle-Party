import '../models/hero_spec.dart';
import '../spatial/tile_map.dart' show MapPropKind;

  /// Original Idle Party art (AI-generated pixel icons/portraits).
  /// World tiles, props, and chrome also live here (Kenney is reference-only).
abstract final class CustomAssets {
  static const String _root = 'assets/custom';

  // —— Pets ——
  static const String petEgg = '$_root/pets/egg.png';
  static const String petEmberPup = '$_root/pets/ember_pup.png';
  static const String petCaveBat = '$_root/pets/cave_bat.png';
  static const String petLootSprite = '$_root/pets/loot_sprite.png';
  static const String petWardenCub = '$_root/pets/warden_cub.png';
  static const String petAshFox = '$_root/pets/ash_fox.png';
  static const String petSparkPup = '$_root/pets/spark_pup.png';
  static const String petSpiritMoth = '$_root/pets/spirit_moth.png';
  static const String petXpWisp = '$_root/pets/xp_wisp.png';
  static const String petShrineOwl = '$_root/pets/shrine_owl.png';
  static const String petGoldGrub = '$_root/pets/gold_grub.png';
  static const String petCoinImp = '$_root/pets/coin_imp.png';
  static const String petVaultBeetle = '$_root/pets/vault_beetle.png';
  static const String petMireToad = '$_root/pets/mire_toad.png';

  // —— Combat-only pets (class / temp summons; not collectables) ——
  static const String petCombatWaterElemental =
      '$_root/pets/combat_water_elemental.png';
  static const String petCombatGhoul = '$_root/pets/combat_ghoul.png';
  static const String petCombatFelguard = '$_root/pets/combat_felguard.png';
  static const String petCombatHunterBeast =
      '$_root/pets/combat_hunter_beast.png';
  static const String petCombatTotem = '$_root/pets/combat_totem.png';
  static const String petCombatSpiritWolf =
      '$_root/pets/combat_spirit_wolf.png';

  /// Every collectable pet has its own art — a companion that is just a
  /// recolored dungeon enemy never reads as *yours*.
  static String petForTemplateId(String templateId) => switch (templateId) {
    'ember_pup' => petEmberPup,
    'cave_bat' => petCaveBat,
    'loot_sprite' => petLootSprite,
    'warden_cub' => petWardenCub,
    'ash_fox' => petAshFox,
    'spark_pup' => petSparkPup,
    'spirit_moth' => petSpiritMoth,
    'xp_wisp' => petXpWisp,
    'shrine_owl' => petShrineOwl,
    'gold_grub' => petGoldGrub,
    'coin_imp' => petCoinImp,
    'vault_beetle' => petVaultBeetle,
    'mire_toad' => petMireToad,
    _ => petEgg,
  };

  /// Unique portrait paths used by [petForTemplateId] (preload set).
  static List<String> get petPortraitPaths => const [
    petEmberPup,
    petCaveBat,
    petLootSprite,
    petWardenCub,
    petEgg,
    petAshFox,
    petSparkPup,
    petSpiritMoth,
    petXpWisp,
    petShrineOwl,
    petGoldGrub,
    petCoinImp,
    petVaultBeetle,
    petMireToad,
  ];

  /// Pet instance ids look like `ember_pup_12345`.
  /// Combat actors use `classpet_*` / `temppet_*` — map by name theme.
  static String petForInstanceId(String petId) {
    if (petId.startsWith('classpet_') || petId.startsWith('temppet_')) {
      return petForCombatActorId(petId);
    }
    for (final key in const [
      'ember_pup',
      'ash_fox',
      'spark_pup',
      'cave_bat',
      'spirit_moth',
      'xp_wisp',
      'shrine_owl',
      'loot_sprite',
      'gold_grub',
      'coin_imp',
      'vault_beetle',
      'warden_cub',
      'mire_toad',
    ]) {
      if (petId == key || petId.startsWith('${key}_')) {
        return petForTemplateId(key);
      }
    }
    return petEgg;
  }

  /// Class / temp combat pets (`classpet_*`, `temppet_water_*`, …).
  static String petForCombatActorId(String petId, [String? displayName]) {
    final key = '${petId}_${displayName ?? ''}'.toLowerCase();
    if (key.contains('water') || key.contains('elemental')) {
      return petCombatWaterElemental;
    }
    if (key.contains('wolf') ||
        key.contains('spirit') ||
        key.contains('feral')) {
      return petCombatSpiritWolf;
    }
    if (key.contains('ghoul') ||
        key.contains('army') ||
        key.contains('dead') ||
        key.contains('skel')) {
      return petCombatGhoul;
    }
    if (key.contains('demon') ||
        key.contains('imp') ||
        key.contains('fel') ||
        key.contains('felguard')) {
      return petCombatFelguard;
    }
    if (key.contains('beast') ||
        key.contains('pet') ||
        key.contains('hunter')) {
      return petCombatHunterBeast;
    }
    if (key.contains('totem') || key.contains('element')) {
      return petCombatTotem;
    }
    return petCombatHunterBeast;
  }

  /// Paths used by combat pet actors (preload with collectables).
  static List<String> get combatPetPortraitPaths => const [
    petCombatWaterElemental,
    petCombatGhoul,
    petCombatFelguard,
    petCombatHunterBeast,
    petCombatTotem,
    petCombatSpiritWolf,
  ];

  // —— Armor / jewelry slot icons ——
  static const String iconHelm = '$_root/icons/helm.png';
  static const String iconChest = '$_root/icons/chest.png';
  static const String iconCloak = '$_root/icons/cloak.png';
  static const String iconBoots = '$_root/icons/boots.png';
  static const String iconGloves = '$_root/icons/gloves.png';
  static const String iconRing = '$_root/icons/ring.png';
  static const String iconRingRunic = '$_root/icons/ring_runic.png';
  static const String iconShoulders = '$_root/icons/shoulders.png';
  static const String iconBelt = '$_root/icons/belt.png';
  static const String iconNeck = '$_root/icons/neck.png';
  static const String iconWrist = '$_root/icons/wrist.png';
  static const String iconLegs = '$_root/icons/legs.png';
  static const String iconTrinket = '$_root/icons/trinket.png';
  static const String iconTome = '$_root/icons/tome.png';

  // —— Weapons / off-hand / consumable ——
  static const String iconSword = '$_root/icons/sword.png';
  static const String iconSwordAlt = '$_root/icons/sword_alt.png';
  static const String iconDagger = '$_root/icons/dagger.png';
  static const String iconAxe = '$_root/icons/axe.png';
  static const String iconMace = '$_root/icons/mace.png';
  static const String iconStaff = '$_root/icons/staff.png';
  static const String iconStaffBlue = '$_root/icons/staff_blue.png';
  static const String iconSpear = '$_root/icons/spear.png';
  static const String iconBow = '$_root/icons/bow.png';
  static const String iconCrossbow = '$_root/icons/crossbow.png';
  static const String iconGun = '$_root/icons/gun.png';
  static const String iconWand = '$_root/icons/wand.png';
  static const String iconFist = '$_root/icons/fist.png';
  static const String iconThrown = '$_root/icons/thrown.png';
  static const String iconShield = '$_root/icons/shield.png';
  static const String iconShieldRound = '$_root/icons/shield_round.png';
  static const String iconFlask = '$_root/icons/flask.png';
  static const String iconFlaskGreen = '$_root/icons/flask_green.png';
  static const String iconFlaskBlue = '$_root/icons/flask_blue.png';
  static const String iconFlaskPurple = '$_root/icons/flask_purple.png';
  static const String iconEssence = '$_root/icons/essence.png';
  static const String iconFlaskGrey = '$_root/icons/flask_grey.png';
  static const String iconCoinGold = '$_root/icons/coin_gold.png';
  static const String iconBook = '$_root/icons/book.png';
  static const String iconRelicWarBanner = '$_root/icons/relic_war_banner.png';
  static const String iconRelicIronWard = '$_root/icons/relic_iron_ward.png';
  static const String iconRelicPhoenixEmber =
      '$_root/icons/relic_phoenix_ember.png';
  static const String iconCrown = '$_root/icons/crown.png';
  static const String iconCampfire = '$_root/icons/campfire.png';
  static const String iconTrophy = '$_root/icons/trophy.png';
  static const String iconDoor = '$_root/icons/door.png';
  static const String iconStar = '$_root/icons/star.png';
  static const String iconHeart = '$_root/icons/heart.png';
  static const String iconSkull = '$_root/icons/skull.png';
  static const String iconSettings = '$_root/icons/settings.png';
  static const String iconKey = '$_root/icons/key.png';
  static const String iconShop = '$_root/icons/icon_shop.png';
  static const String iconMap = '$_root/icons/icon_map.png';
  static const String iconMenu = '$_root/icons/icon_menu.png';
  static const String iconCloseTab = '$_root/icons/icon_close_tab.png';
  static const String iconForge = '$_root/icons/icon_forge.png';
  static const String iconCamp = '$_root/icons/icon_camp.png';
  static const String iconMarket = '$_root/icons/icon_market.png';
  static const String iconWatchAd = '$_root/icons/icon_watch_ad.png';
  static const String iconScroll = '$_root/icons/icon_scroll.png';
  static const String iconDaily = '$_root/icons/icon_daily.png';
  static const String iconTicket = '$_root/icons/icon_ticket.png';
  static const String iconEmbers = '$_root/icons/icon_embers.png';
  static const String iconCinders = '$_root/icons/icon_cinders.png';
  static const String iconUpdate = '$_root/icons/icon_update.png';
  static const String iconRedeem = '$_root/icons/icon_redeem.png';
  static const String iconFloors = '$_root/icons/icon_floors.png';
  static const String iconWispLantern = '$_root/icons/icon_wisp_lantern.png';

  /// 48×48 shell masters (Creative brief). Use [hires] to pick the hi-res
  /// version when painting at ≥24 dp (nav tabs, large chrome).
  static const String _icons48 = '$_root/icons/48';
  static const String iconShop48 = '$_icons48/icon_shop.png';
  static const String iconMap48 = '$_icons48/icon_map.png';
  static const String iconMenu48 = '$_icons48/icon_menu.png';
  static const String iconCloseTab48 = '$_icons48/icon_close_tab.png';
  static const String iconForge48 = '$_icons48/icon_forge.png';
  static const String iconCamp48 = '$_icons48/icon_camp.png';
  static const String iconMarket48 = '$_icons48/icon_market.png';
  static const String iconWatchAd48 = '$_icons48/icon_watch_ad.png';
  static const String iconScroll48 = '$_icons48/icon_scroll.png';
  static const String iconDaily48 = '$_icons48/icon_daily.png';
  static const String iconTicket48 = '$_icons48/icon_ticket.png';
  static const String iconEmbers48 = '$_icons48/icon_embers.png';
  static const String iconCinders48 = '$_icons48/icon_cinders.png';
  static const String iconCoinGold48 = '$_icons48/coin_gold.png';
  static const String iconFlaskPurple48 = '$_icons48/flask_purple.png';
  static const String iconEssence48 = '$_icons48/essence.png';
  static const String iconCrown48 = '$_icons48/crown.png';
  static const String iconHelm48 = '$_icons48/helm.png';
  static const String iconSword48 = '$_icons48/sword.png';
  static const String iconUpdate48 = '$_icons48/icon_update.png';
  static const String iconRedeem48 = '$_icons48/icon_redeem.png';
  static const String iconFloors48 = '$_icons48/icon_floors.png';
  static const String iconWispLantern48 = '$_icons48/icon_wisp_lantern.png';

  /// Map from standard 32×32 icon path to its 48×48 hi-res master.
  /// Used by [KenneySprite] for large chrome (≥24 dp).
  static const Map<String, String> _iconHiresMap = {
    iconShop: iconShop48,
    iconMap: iconMap48,
    iconMenu: iconMenu48,
    iconCloseTab: iconCloseTab48,
    iconForge: iconForge48,
    iconCamp: iconCamp48,
    iconMarket: iconMarket48,
    iconWatchAd: iconWatchAd48,
    iconScroll: iconScroll48,
    iconDaily: iconDaily48,
    iconTicket: iconTicket48,
    iconEmbers: iconEmbers48,
    iconCinders: iconCinders48,
    iconCoinGold: iconCoinGold48,
    iconFlaskPurple: iconFlaskPurple48,
    iconEssence: iconEssence48,
    iconCrown: iconCrown48,
    iconHelm: iconHelm48,
    iconSword: iconSword48,
    iconUpdate: iconUpdate48,
    iconRedeem: iconRedeem48,
    iconFloors: iconFloors48,
    iconWispLantern: iconWispLantern48,
  };

  /// Return 48px master for [path] when one exists, else [path] unchanged.
  static String hires(String path) => _iconHiresMap[path] ?? path;

  // —— Hub dungeon portraits ——
  static const String portraitSandy = '$_root/portraits/sandy.png';
  static const String portraitGoblin = '$_root/portraits/goblin.png';
  static const String portraitKing = '$_root/portraits/king.png';
  static const String portraitUnderworld = '$_root/portraits/underworld.png';
  static const String portraitDead = '$_root/portraits/dead.png';
  static const String portraitHell = '$_root/portraits/hell.png';
  static const String portraitCrystal = '$_root/portraits/crystal.png';
  static const String portraitTide = '$_root/portraits/tide.png';
  static const String portraitEmber = '$_root/portraits/ember.png';
  static const String portraitGrove = '$_root/portraits/grove.png';
  static const String portraitStorm = '$_root/portraits/storm.png';
  static const String portraitRime = '$_root/portraits/rime.png';
  static const String portraitFen = '$_root/portraits/fen.png';
  static const String portraitBrass = '$_root/portraits/brass.png';
  static const String portraitVeil = '$_root/portraits/veil.png';

  static String dungeonPortrait(String dungeonId) => switch (dungeonId) {
    'sandy' => portraitSandy,
    'goblin' => portraitGoblin,
    'king' => portraitKing,
    'underworld' => portraitUnderworld,
    'dead' => portraitDead,
    'hell' => portraitHell,
    'crystal' => portraitCrystal,
    'tide' => portraitTide,
    'ember' => portraitEmber,
    'grove' => portraitGrove,
    'storm' => portraitStorm,
    'rime' => portraitRime,
    'fen' => portraitFen,
    'brass' => portraitBrass,
    'veil' => portraitVeil,
    _ => portraitSandy,
  };

  // —— Town hub assets ——
  static const String _townRoot = '$_root/town';
  static const String townBackdrop = '$_townRoot/backdrop.png';
  static const String townGround = '$_townRoot/ground.png';
  static const String townPath = '$_townRoot/path.png';

  /// Second cobble course. Same size as [townPath]. Not in [townAssetPaths]
  /// so the shipped path count stays put; the folder is already bundled.
  static const String townPathAlt = '$_townRoot/path_b.png';
  static const String townApproach = '$_townRoot/approach.png';
  static const String townTreeRound = '$_townRoot/tree_round.png';
  static const String townTreeTall = '$_townRoot/tree_tall.png';
  static const String townShrub = '$_townRoot/shrub.png';
  static const String townWild = '$_townRoot/wild.png';
  static const String townHerbs = '$_townRoot/herbs.png';
  static const String townWorn = '$_townRoot/worn.png';
  static const String townMeadow = '$_townRoot/meadow.png';
  static const String townThicket = '$_townRoot/thicket.png';
  static const String townScuff = '$_townRoot/scuff.png';
  static const String townContact = '$_townRoot/contact.png';
  static const String townFolk = '$_townRoot/folk.png';
  static const String townYardProps = '$_townRoot/yard_props.png';

  /// Street lantern, crates, flower planter, bench. Rects in `TownCozyProps`.
  static const String townCozyProps = '$_townRoot/cozy_props.png';

  /// Plum-hood keeper at street scale, tending the cobble lane lamp.
  static const String townLanternKeeper = '$_townRoot/lantern_keeper.png';
  static const String townDecor = '$_townRoot/decor.png';
  static const String townDecorBig = '$_townRoot/decor_big.png';
  static const String townFolkStatic = '$_townRoot/townsfolk.png';
  static const String townAlert = '$_townRoot/alert.png';
  static const String townNameplate = '$_townRoot/nameplate.png';
  static const String townPennants = '$_townRoot/pennants.png';
  static const String townLanterns = '$_townRoot/lanterns.png';
  static const String townWell = '$_townRoot/well.png';
  static const String townVaultShut = '$_townRoot/vault_shut.png';
  static const String townVaultOpen = '$_townRoot/vault_open.png';

  static String townForge(int tier) =>
      '$_townRoot/forge_t${tier.clamp(0, 2)}.png';
  static String townMarket(int tier) =>
      '$_townRoot/market_t${tier.clamp(0, 2)}.png';
  static String townInn(int tier) =>
      '$_townRoot/inn_t${tier.clamp(0, 2)}.png';
  static String townGuild(int tier) =>
      '$_townRoot/guild_t${tier.clamp(0, 2)}.png';

  static List<String> get townAssetPaths => [
    townBackdrop,
    townGround,
    townPath,
    townApproach,
    townTreeRound,
    townTreeTall,
    townShrub,
    townWild,
    townHerbs,
    townWorn,
    townMeadow,
    townThicket,
    townScuff,
    townContact,
    townFolk,
    townYardProps,
    townCozyProps,
    townLanternKeeper,
    townDecor,
    townDecorBig,
    townFolkStatic,
    townAlert,
    townNameplate,
    townPennants,
    townLanterns,
    townWell,
    townVaultShut,
    townVaultOpen,
    for (var t = 0; t < 3; t++) ...[
      townForge(t),
      townMarket(t),
      townInn(t),
      townGuild(t),
    ],
  ];

  // —— Intro / hub / dungeon painted scenes ——
  static const String introLogo = '$_root/ui/intro_logo.png';

  /// Cognifox Studio mark (boot + loading). Brand lockup, not pixel art.
  static const String studioLogo = '$_root/ui/cognifox_studio.png';

  /// Full-bleed cold-start scene (party facing into the cave).
  static const String introScene = '$_root/ui/intro_scene.png';

  /// Optional RepoClip boot cinematic. Flip [introVideoBundled] when the MP4
  /// is in pubspec; until then the painted studio + cave intro plays.
  static const String introVideo = 'assets/video/boot_intro.mp4';
  static const bool introVideoBundled = false;

  /// Hub keep / gate plaza behind translucent chrome.
  static const String hubScene = '$_root/ui/hub_scene.png';

  /// Hub World Path continent atlas (fits the PATH board, no scroll).
  static const String worldPathMap = '$_root/ui/world_path_map.png';

  /// Generic combat stage backdrop (fallback).
  static const String dungeonBackdrop = '$_root/ui/dungeon_backdrop.png';

  static const String backdropSandy = '$_root/ui/backdrops/sandy.png';
  static const String backdropGoblin = '$_root/ui/backdrops/goblin.png';
  static const String backdropKing = '$_root/ui/backdrops/king.png';
  static const String backdropUnderworld = '$_root/ui/backdrops/underworld.png';
  static const String backdropDead = '$_root/ui/backdrops/dead.png';
  static const String backdropHell = '$_root/ui/backdrops/hell.png';
  static const String backdropCrystal = '$_root/ui/backdrops/crystal.png';

  /// Owned Tidehold chamber (teal pressure + silt — not Underworld twin).
  static const String backdropTide = '$_root/ui/backdrops/tide.png';

  /// Owned Ashen Vault chamber (cooled ember — not Dead/Hell twin).
  static const String backdropEmber = '$_root/ui/backdrops/ember.png';

  /// Owned Hollow Grove chamber (roots + moss — not Sandy twin).
  static const String backdropGrove = '$_root/ui/backdrops/grove.png';

  /// Owned Stormwake Hollow arena (violet storm).
  static const String backdropStorm = '$_root/ui/backdrops/storm.png';

  /// Owned Rimeglass Rift chamber (cyan ice — quiet after the gale).
  static const String backdropRime = '$_root/ui/backdrops/rime.png';

  /// Owned Blightfen Mire chamber (bile swamp — not Grove/Tide twin).
  static const String backdropFen = '$_root/ui/backdrops/fen.png';

  /// Owned Brassvault Deep chamber (gold clockwork — not Fen/Ember twin).
  static const String backdropBrass = '$_root/ui/backdrops/brass.png';

  /// Owned Mothveil Hollow chamber (lilac silk-dust — not Brass/Storm twin).
  static const String backdropVeil = '$_root/ui/backdrops/veil.png';

  static String dungeonBackdropFor(String dungeonId) => switch (dungeonId) {
    'sandy' => backdropSandy,
    'goblin' => backdropGoblin,
    'king' => backdropKing,
    'underworld' => backdropUnderworld,
    'dead' => backdropDead,
    'hell' => backdropHell,
    'crystal' => backdropCrystal,
    'tide' => backdropTide,
    'ember' => backdropEmber,
    'grove' => backdropGrove,
    'storm' => backdropStorm,
    'rime' => backdropRime,
    'fen' => backdropFen,
    'brass' => backdropBrass,
    'veil' => backdropVeil,
    _ => dungeonBackdrop,
  };

  // —— Party heroes (intro-matched pixel style) ——
  static const String heroKnight = '$_root/heroes/knight.png';
  static const String heroHealer = '$_root/heroes/healer.png';
  static const String heroWizard = '$_root/heroes/wizard.png';
  static const String heroRogue = '$_root/heroes/rogue.png';
  static const String heroPaladin = '$_root/heroes/paladin.png';
  static const String heroHunter = '$_root/heroes/hunter.png';
  static const String heroDeathKnight = '$_root/heroes/deathknight.png';
  static const String heroShaman = '$_root/heroes/shaman.png';
  static const String heroWarlock = '$_root/heroes/warlock.png';
  static const String heroDruid = '$_root/heroes/druid.png';
  static const String heroShadow = '$_root/heroes/shadow.png';
  static const String heroFeral = '$_root/heroes/feral.png';
  static const String heroGuardian = '$_root/heroes/guardian.png';
  static const String heroMoonkin = '$_root/heroes/moonkin.png';
  static const String heroTree = '$_root/heroes/tree.png';

  static String heroForClass(HeroClassId classId) => switch (classId) {
    HeroClassId.warrior => heroKnight,
    HeroClassId.paladin => heroPaladin,
    HeroClassId.hunter => heroHunter,
    HeroClassId.rogue => heroRogue,
    HeroClassId.priest => heroHealer,
    HeroClassId.deathKnight => heroDeathKnight,
    HeroClassId.shaman => heroShaman,
    HeroClassId.mage => heroWizard,
    HeroClassId.warlock => heroWarlock,
    HeroClassId.druid => heroDruid,
  };

  /// Specs with authored unique PNGs (order matches [uniqueHeroSpecPaths]).
  /// Shadow uses the priest paper doll with a purple cloth tint.
  static const List<HeroSpecId> uniqueHeroSpecs = [
    HeroSpecId.feral,
    HeroSpecId.guardian,
    HeroSpecId.balance,
    HeroSpecId.restorationDruid,
  ];

  /// Spec-unique bodies when present; else class body ([HeroIdentity] tint).
  static String heroForSpec(HeroSpecId specId) => switch (specId) {
    HeroSpecId.feral => heroFeral,
    HeroSpecId.guardian => heroGuardian,
    HeroSpecId.balance => heroMoonkin,
    HeroSpecId.restorationDruid => heroTree,
    _ => heroForClass(HeroSpecs.def(specId).classId),
  };

  static bool hasUniqueHeroSprite(HeroSpecId specId) => switch (specId) {
    HeroSpecId.feral ||
    HeroSpecId.guardian ||
    HeroSpecId.balance ||
    HeroSpecId.restorationDruid => true,
    _ => false,
  };

  static List<String> get uniqueHeroSpecPaths => [
    for (final id in uniqueHeroSpecs) heroForSpec(id),
  ];

  // —— Combat enemies / bosses ——
  static const String enemySlime = '$_root/enemies/slime.png';
  static const String enemyRat = '$_root/enemies/rat.png';
  static const String enemyBat = '$_root/enemies/bat.png';
  static const String enemySpider = '$_root/enemies/spider.png';
  static const String enemySnake = '$_root/enemies/snake.png';
  static const String enemyGhost = '$_root/enemies/ghost.png';
  static const String enemyCultist = '$_root/enemies/cultist.png';
  static const String enemyCyclops = '$_root/enemies/cyclops.png';
  static const String enemyCrab = '$_root/enemies/crab.png';
  static const String enemyGolem = '$_root/enemies/golem.png';
  static const String enemyBossKing = '$_root/enemies/boss_king.png';
  static const String enemyBossHell = '$_root/enemies/boss_hell.png';
  static const String enemyCrystalBoss = '$_root/enemies/crystal_boss.png';
  static const String enemyCrystalWraith = '$_root/enemies/crystal_wraith.png';
  static const String enemyCrystalMite = '$_root/enemies/crystal_mite.png';
  static const String enemyBossStorm = '$_root/enemies/boss_storm.png';
  static const String enemyStormMite = '$_root/enemies/storm_mite.png';
  static const String enemyBossRime = '$_root/enemies/boss_rime.png';
  static const String enemyRimeMite = '$_root/enemies/rime_mite.png';
  static const String enemyBossFen = '$_root/enemies/boss_fen.png';
  static const String enemyFenMite = '$_root/enemies/fen_mite.png';
  static const String enemyBossBrass = '$_root/enemies/boss_brass.png';
  static const String enemyBrassMite = '$_root/enemies/brass_mite.png';
  static const String enemyBossVeil = '$_root/enemies/boss_veil.png';
  static const String enemyVeilMite = '$_root/enemies/veil_mite.png';
  static const String enemyBossSandy = '$_root/enemies/boss_sandy.png';
  static const String enemySandyMite = '$_root/enemies/sandy_mite.png';
  static const String enemyBossGoblin = '$_root/enemies/boss_goblin.png';
  static const String enemyGoblinMite = '$_root/enemies/goblin_mite.png';
  static const String enemyKingMite = '$_root/enemies/king_mite.png';
  static const String enemyBossUnderworld =
      '$_root/enemies/boss_underworld.png';
  static const String enemyUnderworldMite =
      '$_root/enemies/underworld_mite.png';
  static const String enemyBossDead = '$_root/enemies/boss_dead.png';
  static const String enemyDeadMite = '$_root/enemies/dead_mite.png';
  static const String enemyHellMite = '$_root/enemies/hell_mite.png';
  static const String enemySandyBrute = '$_root/enemies/sandy_brute.png';
  static const String enemySandyTank = '$_root/enemies/sandy_tank.png';
  static const String enemySandyRanged = '$_root/enemies/sandy_ranged.png';
  static const String enemyGoblinElite = '$_root/enemies/goblin_elite.png';
  static const String enemyGoblinTank = '$_root/enemies/goblin_tank.png';
  static const String enemyGoblinRanged = '$_root/enemies/goblin_ranged.png';
  static const String enemyKingGuard = '$_root/enemies/king_guard.png';
  static const String enemyKingTank = '$_root/enemies/king_tank.png';
  static const String enemyUnderworldElite =
      '$_root/enemies/underworld_elite.png';
  static const String enemyDeadSwarm = '$_root/enemies/dead_swarm.png';
  static const String enemyDeadSupport = '$_root/enemies/dead_support.png';
  static const String enemyHellElite = '$_root/enemies/hell_elite.png';
  static const String enemyUnderworldTank =
      '$_root/enemies/underworld_tank.png';
  static const String enemyDeadTank = '$_root/enemies/dead_tank.png';
  static const String enemyHellBrute = '$_root/enemies/hell_brute.png';
  static const String enemyCrystalBrute = '$_root/enemies/crystal_brute.png';
  static const String enemyBossTide = '$_root/enemies/boss_tide.png';
  static const String enemyTideMite = '$_root/enemies/tide_mite.png';
  static const String enemyBossEmber = '$_root/enemies/boss_ember.png';
  static const String enemyEmberMite = '$_root/enemies/ember_mite.png';
  static const String enemyBossGrove = '$_root/enemies/boss_grove.png';
  static const String enemyGroveMite = '$_root/enemies/grove_mite.png';
  static const String enemyGroveElite = '$_root/enemies/grove_elite.png';
  static const String enemyGroveBrute = '$_root/enemies/grove_brute.png';

  // —— Late-zone unique elites / brutes (break shared golem/wraith) ——
  static const String enemyTideBrute = '$_root/enemies/tide_brute.png';
  static const String enemyEmberElite = '$_root/enemies/ember_elite.png';
  static const String enemyEmberBrute = '$_root/enemies/ember_brute.png';
  static const String enemyStormWraith = '$_root/enemies/storm_wraith.png';
  static const String enemyStormBrute = '$_root/enemies/storm_brute.png';
  static const String enemyRimeWraith = '$_root/enemies/rime_wraith.png';
  static const String enemyRimeBrute = '$_root/enemies/rime_brute.png';
  static const String enemyFenElite = '$_root/enemies/fen_elite.png';
  static const String enemyFenBrute = '$_root/enemies/fen_brute.png';
  static const String enemyBrassElite = '$_root/enemies/brass_elite.png';
  static const String enemyBrassBrute = '$_root/enemies/brass_brute.png';
  static const String enemyVeilElite = '$_root/enemies/veil_elite.png';
  static const String enemyVeilBrute = '$_root/enemies/veil_brute.png';

  // —— Custom dungeon interiors (docs/DUNGEON_ART.md) ——
  static const String _dungeonRoot = '$_root/dungeon';
  static const String _fallback = '$_dungeonRoot/fallback';

  static const String floorDirt = '$_fallback/tiles/floor_dirt.png';
  static const String floorDirtDetail = '$_fallback/tiles/floor_dirt_detail.png';
  static const String floorSand = '$_fallback/tiles/floor_sand.png';
  static const String floorSandWorn = '$_fallback/tiles/floor_sand_worn.png';
  static const String floorStone = '$_fallback/tiles/floor_stone.png';
  static const String wallStone = '$_fallback/tiles/wall_stone.png';
  static const String wallBanner = '$_fallback/tiles/wall_banner.png';
  static const String tileStairs = '$_fallback/tiles/stairs.png';
  static const String tileStairsBoss = '$_fallback/tiles/stairs_boss.png';
  static const String tileDoorClosed = '$_fallback/tiles/door_closed.png';
  static const String tileDoorOpen = '$_fallback/tiles/door_open.png';
  static const String tileDoorArch = '$_fallback/tiles/door_arch.png';
  static const String tileFxTarget = '$_fallback/tiles/fx_target.png';
  static const String tileFxSlash = '$_fallback/tiles/fx_slash.png';
  static const String tileFxClaw = '$_fallback/tiles/fx_claw.png';
  static const String propBarrel = '$_fallback/props/barrel.png';
  static const String propCrate = '$_fallback/props/crate.png';
  static const String propTable = '$_fallback/props/table.png';
  static const String propStool = '$_fallback/props/stool.png';
  static const String propTorch = '$_fallback/props/torch.png';
  static const String propTorchAlt = '$_fallback/props/torch_alt.png';
  static const String propGravestone = '$_fallback/props/gravestone.png';
  static const String propFountain = '$_fallback/props/fountain.png';
  static const String propTrap = '$_fallback/props/trap.png';
  static const String propPot = '$_fallback/props/pot.png';
  static const String propBones = '$_fallback/props/bones.png';
  static const String propSkull = '$_fallback/props/skull.png';
  static const String propHatch = '$_fallback/props/hatch.png';
  static const String propWater = '$_fallback/props/water.png';
  static const String propLava = '$_fallback/props/lava.png';
  static const String propAnvil = '$_fallback/props/anvil.png';
  static const String propShelf = '$_fallback/props/shelf.png';
  static const String propFence = '$_fallback/props/fence.png';
  static const String propPillar = '$_fallback/props/pillar.png';
  static const String propRubble = '$_fallback/props/rubble.png';
  static const String propChest = '$_fallback/props/chest.png';
  static const String propChestOpen = '$_fallback/props/chest_open.png';
  static const String propChestMimic = '$_fallback/props/chest_mimic.png';
  static const String propAltar = '$_fallback/props/altar.png';
  static const String propStatue = '$_fallback/props/statue.png';
  static const String propBookshelf = '$_fallback/props/bookshelf.png';
  static const String propBanner = '$_fallback/props/banner.png';
  static const String propCrystalCluster =
      '$_fallback/props/crystal_cluster.png';
  static const String propCauldron = '$_fallback/props/cauldron.png';
  static const String propSacks = '$_fallback/props/sacks.png';
  static const String propChains = '$_fallback/props/chains.png';
  static const String propSignatureA = '$_fallback/props/signature_a.png';
  static const String propSignatureB = '$_fallback/props/signature_b.png';
  static const String uiPanelBrown = '$_root/ui/chrome/panel_brown.png';
  static const String uiProgressGreen = '$_root/ui/chrome/progress_green.png';
  static const String uiBarBackMid = '$_root/ui/chrome/bar_back_mid.png';

  /// Shipped zones with owned floor/wall/prop art.
  static const Set<String> customDungeonZones = {
    'sandy',
    'goblin',
    'king',
    'underworld',
    'dead',
    'hell',
    'crystal',
    'tide',
    'ember',
    'grove',
    'storm',
    'rime',
    'fen',
    'brass',
    'veil',
  };

  static const List<String> _dungeonCoreTiles = [
    'floor_a',
    'floor_b',
    'wall_a',
    'wall_b',
    'stairs',
    'stairs_boss',
    'door_closed',
    'door_open',
  ];

  static const List<String> _dungeonPropFiles = [
    'barrel',
    'crate',
    'table',
    'stool',
    'torch',
    'torch_alt',
    'gravestone',
    'fountain',
    'trap',
    'pot',
    'bones',
    'skull',
    'hatch',
    'water',
    'lava',
    'anvil',
    'shelf',
    'fence',
    'pillar',
    'rubble',
    'chest',
    'chest_open',
    'altar',
    'statue',
    'bookshelf',
    'banner',
    'crystal_cluster',
    'cauldron',
    'sacks',
    'chains',
    'signature_a',
    'signature_b',
  ];

  static bool usesCustomDungeonArt(String dungeonId) =>
      customDungeonZones.contains(dungeonId);

  static Iterable<String> get customDungeonAssetPaths sync* {
    for (final zoneId in customDungeonZones) {
      yield* dungeonAssetPathsFor(zoneId);
    }
  }

  static String dungeonZoneRoot(String zoneId) => '$_dungeonRoot/$zoneId';

  static String dungeonTile(String zoneId, String name) =>
      '${dungeonZoneRoot(zoneId)}/tiles/$name.png';

  static String dungeonHubIcon(String zoneId) =>
      '${dungeonZoneRoot(zoneId)}/hub_icon.png';

  static List<String> dungeonFloorVariants(String zoneId) => [
    dungeonTile(zoneId, 'floor_a'),
    dungeonTile(zoneId, 'floor_b'),
    dungeonTile(zoneId, 'floor_a'),
  ];

  static List<String> dungeonWallVariants(String zoneId) => [
    dungeonTile(zoneId, 'wall_a'),
    dungeonTile(zoneId, 'wall_b'),
    dungeonTile(zoneId, 'wall_a'),
  ];

  static String dungeonPropFile(MapPropKind kind) => switch (kind) {
    MapPropKind.torchAlt => 'torch_alt.png',
    MapPropKind.crystalCluster => 'crystal_cluster.png',
    MapPropKind.signatureA => 'signature_a.png',
    MapPropKind.signatureB => 'signature_b.png',
    MapPropKind.chestOpen => 'chest_open.png',
    _ => '${kind.name}.png',
  };

  static List<String> dungeonAssetPathsFor(String zoneId) {
    if (!customDungeonZones.contains(zoneId)) return const [];
    final root = dungeonZoneRoot(zoneId);
    return [
      for (final name in _dungeonCoreTiles) '$root/tiles/$name.png',
      '$root/hub_icon.png',
      for (final file in _dungeonPropFiles) '$root/props/$file.png',
    ];
  }

  static String get tidePropWater =>
      '${dungeonZoneRoot('tide')}/props/water.png';

  /// Owned prop sprite for [dungeonId], or null → Kenney fallback.
  static String? dungeonPropPath(String dungeonId, MapPropKind kind) {
    if (!usesCustomDungeonArt(dungeonId)) return null;
    return '${dungeonZoneRoot(dungeonId)}/props/${dungeonPropFile(kind)}';
  }

  static String? dungeonExitPath(String dungeonId, {required bool boss}) {
    if (!usesCustomDungeonArt(dungeonId)) return null;
    return dungeonTile(dungeonId, boss ? 'stairs_boss' : 'stairs');
  }

  static String? dungeonGatePath(String dungeonId, {required bool open}) {
    if (!usesCustomDungeonArt(dungeonId)) return null;
    return dungeonTile(dungeonId, open ? 'door_open' : 'door_closed');
  }

  static String? dungeonHubIconPath(String dungeonId) {
    if (!usesCustomDungeonArt(dungeonId)) return null;
    return dungeonHubIcon(dungeonId);
  }
}
