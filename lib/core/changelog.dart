/// One versioned patch note (newest first in [ChangelogCatalog.releases]).
///
/// New releases use [summary] plus the sections below. Empty sections stay
/// hidden. Older releases may still be a flat [bullets] list.
class ChangelogRelease {
  const ChangelogRelease({
    required this.version,
    this.date,
    this.summary,
    List<String> bullets = const <String>[],
    this.added = const <String>[],
    this.changed = const <String>[],
    this.fixed = const <String>[],
    this.technical = const <String>[],
    this.known = const <String>[],
  }) : _notes = bullets;

  final String version;

  /// Player-facing date, e.g. `Sep 28, 2026`. Omitted on older notes.
  final String? date;

  /// One or two sentences: what this patch is for.
  final String? summary;

  /// New systems, features, areas, bosses, or UI.
  final List<String> added;

  /// Tweaks to systems that already exist, including balance and UI.
  final List<String> changed;

  /// Bugs, stability, and performance.
  final List<String> fixed;

  /// Refactors and tools. Hidden when empty.
  final List<String> technical;

  /// Known broken or watched behavior. Hidden when empty.
  final List<String> known;

  final List<String> _notes;

  /// Unsectioned lines. Empty when this note uses [summary] and sections.
  List<String> get notes => _notes;

  bool get hasSections =>
      added.isNotEmpty ||
      changed.isNotEmpty ||
      fixed.isNotEmpty ||
      technical.isNotEmpty ||
      known.isNotEmpty;

  /// Flat lines for tests and the first-hour lead. Summary comes first.
  List<String> get bullets {
    if (!hasSections && summary == null) return _notes;
    return <String>[
      if (summary != null && summary!.isNotEmpty) summary!,
      ...added,
      ...changed,
      ...fixed,
      ...technical,
      ...known,
      ..._notes,
    ];
  }

  /// `VERSION 1.12.188` or `VERSION 1.12.188 — Sep 28, 2026`.
  String get versionLine {
    final when = date;
    if (when == null || when.isEmpty) return 'VERSION $version';
    return 'VERSION $version — $when';
  }

  /// In-app notes hide refactors. The full [releases] list is unchanged.
  ChangelogRelease get playerFacing {
    if (technical.isEmpty) return this;
    return ChangelogRelease(
      version: version,
      date: date,
      summary: summary,
      bullets: _notes,
      added: added,
      changed: changed,
      fixed: fixed,
      known: known,
    );
  }

  /// First hour: the new-player lead, not KEY / endgame recap.
  ChangelogRelease get leadOnly {
    final lines = bullets;
    if (lines.length <= 1) return this;
    return ChangelogRelease(version: version, date: date, summary: lines.first);
  }
}

/// Patch notes catalog. A version bump edits this file and pubspec.yaml.
abstract final class ChangelogCatalog {
  /// Current build's changelog version. Keep in sync with pubspec version.
  static const String currentVersion = '1.17.0';

  /// Last three player-facing versions. Dev-only bullets stay in [releases].
  static List<ChangelogRelease> get playerNotes {
    final out = <ChangelogRelease>[];
    for (final release in releases) {
      final face = release.playerFacing;
      final hasPlayer =
          (face.summary != null && face.summary!.isNotEmpty) ||
          face.added.isNotEmpty ||
          face.changed.isNotEmpty ||
          face.fixed.isNotEmpty ||
          face.known.isNotEmpty ||
          face.notes.isNotEmpty;
      if (!hasPlayer) continue;
      out.add(face);
      if (out.length == 3) break;
    }
    return out;
  }

  /// Structured releases, newest first. Older highlights are condensed.
  static const List<ChangelogRelease> releases = <ChangelogRelease>[
    ChangelogRelease(
      version: currentVersion,
      date: 'Dec 13, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON from town. Town is home. '
          'This update sharpens the first hour, makes comebacks clearer, and polishes fight feel, saves, and the shop — with clearer names across town and the cave.',
      added: <String>[
        'Paragon after AL20 Grand Rebirth: each Grand Rebirth grants 1 Paragon point (max 20, kept on later Grand Rebirths). MENU → essence keep → PARAGON spends a point on +1% gold find or +1% essence. No combat stats.',
        'Daily Vault streak: claim the vault on consecutive days for extra essence from day 2 up through day 7; skip a day and the streak restarts. Welcome Back and the vault line show today’s bonus and tomorrow’s reminder.',
        'Daily quest variety (after floor 6 or any Rebirth): besides kill counts, quests can ask you to open chests, use flasks in the cave, clear PUSH floors with nobody down, or wear bag upgrades. Rerolls skip the current job type.',
        'MENU → TODAY (after the first boss): Daily Vault, Daily Run, and quests on one card with status and buttons (CLAIM, VAULT, RUN, QUESTS).',
        'Leave card: backing out at town or the cave offers STAY / EXIT with what waits next time (unclaimed vault, tomorrow’s check-in, or the first boss).',
        'Rank line on launch: when signed in to Play Games, a short line can show how your KEY or PARTY rank moved since last time; tap opens RANKS.',
        'Epic / legendary drop plate: a short rarity plate with the item name (legendary always; epic at most once every 25 seconds). Reduced effects skip the edge light.',
        'EQUIP BEST on the fight screen when the bag has a clear upgrade; gear rows show green ▲ / red ▼ and +N% strength.',
        'POWER / STRONGER pulse: a brief line when the party gets stronger (gear, level, TRAIN).',
        'Chest opening show: chests shake, glow, burst into sparks; legendary drops get a tall light beam. Battery saver keeps a calm glow only.',
        'First climb boss tease: on floor 1 of a new game, a breathing silhouette past the stairs is labelled BOSS · F2 (presentation only; gone after the first boss or any Rebirth).',
        'Live gold events: when a Remote Config event is on, a strip under the top bar shows the event name, multiplier, and time left (town and cave).',
      ],
      changed: <String>[
        'Clearer names: MARKET → STORE, WISP → LANTERN, CRAFT label → FORGE, Ascend → Rebirth (Ascension Level → Rebirth Level; AL unchanged), Reborn → Grand Rebirth, CAMP tracks Attack / Health / Defense / XP Well, HEROES tab → PARTY. Tutorial tips say what each place is for.',
        'Guided tour: numbered Step 1 of 4 through Step 4 of 4, ending at your first TRAIN buy; God Hand is a tip, not a fifth step. First TRAIN stays in the cave and targets TRAIN under the fight. TRAIN copy says it strengthens the whole party; rows read +2 AP for the whole party.',
        'Goal line under TRAIN fills toward the next TRAIN buy and can read Buy TRAIN … when gold covers it.',
        'Shared dusk palette on button faces, four caves (Sandy, Crypt of the Dead, Hell’s Gate, Crystal Spire), and menu icons — same art, recoloured to read as one game.',
        'HOME chrome: gold NEW! on ESSENCE, MAP, and SHOP until opened; larger alert dots; slightly larger combat titles.',
        'Welcome Back rolls rare gear out one piece at a time (up to five, rarest first) and shows today’s Daily quest progress and pay.',
        'Fight feel: boss name card adds a short shake; boss kill finale (slow motion, shake, gold rain) respects Battery saver; mid-fight level-ups get rings and sparks for every hero; upgrade drops read UPGRADE · name with a longer callout; damage numbers slightly larger, crits punch harder. Rank climbs add a short gold flash on the launch rank line (Battery saver skips the flash).',
        'Level-up fanfare: LEVEL UP! banner with gold flash (~2.5 s) on home; battery saver keeps the banner, skips the flash.',
        'After a boss: WATCH chip can read WATCH +1 TICKET for a few seconds; party waits briefly on the cleared floor so it can be tapped.',
        'SETTINGS → DISPLAY: Readable text enlarges menu body and hints (titles, buttons, and combat numbers keep their size). COMBAT LOOK → Battery saver turns off drifting snow, embers, and dust over the cave (fights unchanged). RESET DISPLAY DEFAULTS clears both.',
        'Class picker copy: new-game and roster pickers say what a class brings before the armor and resource lines.',
        'The town GUILD still carries a QUESTS sign, and the daily chest is still at the VAULT.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MENU → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. TRAIN under the fight does not buff monsters.',
        'Rebirth still says Rebuild your bag. At AL 20, BLESSING still has optional Grand Rebirth.',
      ],
      fixed: <String>[
        'Saves & cloud: reinstall can offer Android Auto Backup before a new game overwrites it; Play Games backup after midnight; safer RESTORE PREVIOUS with confirm and undo; clipboard import no longer blocks the save queue behind billing replay; clipboard import keeps pasted Cinders.',
        'Fair play: device clock set back no longer re-earns offline gold or re-fills daily counters; Comeback Chest opens after a real 3+ day absence, not from clock tricks.',
        'Purchases: VIP grants even if Remote Config has not listed it yet; empty grants are not acknowledged; cloud replace and clipboard import keep paid VIP; clipboard import does not grant VIP perks from pasted saves.',
        'Apex FORGE: fast double-tap no longer double-spends; bag Apex listed under VAULT with Equip; NEXT RANK row matches NOW for legacy stats.',
        'Ads: rewarded load retries back off (30 s up to 10 min) instead of hammering every screen; load failures report AdMob error code.',
        'Readable text: fight target strip second line keeps “6 to the door” readable on narrow phones with DPS pill and quest chip.',
        'Consent / analytics: collection waits for the UMP answer again so new installs count in GA4; EEA/UK consent shows before the guided tour like 1.14.',
        'Many fight, town, and menu fixes from the 1.16 test pass and tutorial QA.',
      ],
    ),
    ChangelogRelease(
      version: '1.16.0',
      date: 'Dec 6, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON from town. Town is home.',
      added: <String>[
        'A guided tour walks you through town and the cave: four spotlight steps on a new save (Step 1–4, ending at your first TRAIN buy), SKIP when you like, plus SHOP and CRAFT tips afterward. Coach steps can pay a little gold straight to your wallet; SKIP forfeits the rest.',
        'Town looks warmer and busier: new building art, cozy street props, chimney smoke, more decor and townsfolk, and walking smith and gardener folk.',
      ],
      changed: <String>[
        'The fight view zooms closer so heroes read larger. DISPLAY adds Combat numbers: All, Fewer, or Off (default Fewer on new saves). Labels sit in the side gutters; with Off you still see DODGE, BLOCK, and PARRY.',
        'Epic and legendary drops stay on the ground for about 1.5 seconds with a colored pool, pillar, and name chip before they jump to your bag. Common through rare still vacuum right away.',
        'Locked buildings keep their colours with a light dim and a lock badge, and name plates show the full building name.',
        'Main buttons use the green go style, buttons and tabs play a soft tap, and several auto-equips within a few seconds merge into one toast.',
        'On short phones the FARM/PUSH dock stays on one row. In live fights the first awake pack walks in from ahead so a foe is on screen at once (away sim unchanged).',
        'Clearer copy across the title screen, town, shop, and invites (INVITE A FRIEND, Back in the fight, and plain words instead of tilde shortcuts).',
        'The town GUILD still carries a QUESTS sign, and the daily chest is still at the VAULT.',
        'Tutorial cards use OK, sit off the spotlight target, and defer patch notes and ad consent during fights and coach steps.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MENU → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. TRAIN under the fight does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
      fixed: <String>[
        'The wipe retry panel is reachable again after a party wipe.',
        'Locked INN art no longer floods the town in flat beige grey-out.',
        'Side gutter combat text aligns to the screen edge and stacks without overlapping.',
        'Tutorial no longer asks you to close a sheet that is not open, and God Hand training completes on fist tap or after a short fight watch.',
        'Many fight, town, and menu fixes from the 1.16 test pass.',
      ],
    ),
    ChangelogRelease(
      version: '1.15.0',
      date: 'Nov 30, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON from town. Town is home.',
      added: <String>[
        '61 new abilities: every hero spec now has 11, each with its own spell look in the fight.',
      ],
      changed: <String>[
        'Combat text sits beside the fight: your party on the left, enemies on the right. Damage your party takes is red with a minus sign.',
        'Melee heroes stand in a short arc around the target, and ranged heroes keep their distance.',
        'A WISP watch pays at least 2 hours of gold. Welcome Back triples your loot when you watch. Ad-free pays the same without a video.',
        'Apex max rank follows Ascend: rank 3 through AL4, then one more rank every 5 Ascend levels, up to rank 7 at AL20. CRAFT shows when the next rank opens.',
        'A boss kill pauses the fight for a moment and throws sparks over the drop. Minimal VFX and fast speeds skip the pause.',
        'The town square is calmer: soft lawn, shrubs, buildings, and townsfolk at hero size.',
        'The town GUILD now carries a QUESTS sign, and the forge reads CRAFT. The daily chest is still at the VAULT.',
        'Clearer words across the title screen, town, FORGE, CRAFT, SHOP, and Welcome Back.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MENU → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. TRAIN under the fight does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
      fixed: <String>[
        'A save from a newer version stays on the phone and in the cloud, and asks you to update the app.',
        'A second tap while an ad is open no longer pays twice, and an old ad reloads before it plays.',
        'The ad privacy form is no longer cut off on a slow start.',
        'Leaving the app saves your current gold and essence first.',
        'Many fight, wipe, and menu fixes from the November audits.',
      ],
    ),
    ChangelogRelease(
      version: '1.14.0',
      date: 'Nov 21, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON from town. Town is home.',
      added: <String>[
        'INN roster uses fixed role slots: TANK, HEALER, and DPS. Tap a slot to swap within that role; class and spec names are clearer on pickers.',
      ],
      changed: <String>[
        'Fight party strip: tank, healer, and DPS show as small icons so hero names fit on phone, including at large text.',
        'Bag upgrades read Better +score on the tile. Daily Run uses one name everywhere (Daily Vault stays separate). Town headers use a clear dash between tier and cave.',
        'In town, QUESTS open at the GUILD and the daily chest at the VAULT. Scrolls, Daily Run, and the pouch sit in MENU. In a fight they stay on the fight rail.',
        'TRAIN, CAMP, and MARKET sit under the fight. Town always offers ENTER DUNGEON beside claims.',
        'Welcome Back and first-climb guidance are clearer. Upgrade previews explain why a piece is better. SCROLLS stay one tap away.',
        'A new game starts in Sandy Caverns.',
        'Clearer words: FARM repeats a floor for loot, and PUSH goes deeper.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MENU → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. TRAIN under the fight does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
      fixed: <String>[
        'Fixed a display crash in dungeons when many combat numbers appear at once.',
        'ELITE DOWN, LEVEL UP, and ABSORB banners no longer overlap.',
        'With one save, the game skips the intro when the phone closed it in the background.',
        'Menus fit large text without cut words, and each sheet has one clear main button.',
        'After a background resume, the cave no longer comes back empty.',
      ],
    ),
    ChangelogRelease(
      version: '1.13.18',
      date: 'Nov 19, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON from town. Town is home.',
      fixed: <String>[
        'Fixed a display crash in dungeons when many combat numbers appear at once.',
        'ELITE DOWN, LEVEL UP, and ABSORB banners no longer overlap.',
        'With one save, the game skips the intro when the phone closed it in the background.',
        'Menus fit large text without cut words, and each sheet has one clear main button.',
      ],
      changed: <String>[
        'In town, QUESTS open at the GUILD and the daily chest at the VAULT. Scrolls, Daily, and the pouch sit in MENU. In a fight they stay on the fight rail.',
        'FORGE, CAMP, and MARKET sit under the fight. A new game starts in Sandy Caverns.',
        'Clearer words: FARM repeats a floor for loot, and PUSH goes deeper.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MENU → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. FORGE under the fight does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.13.17',
      date: 'Nov 3, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON from town. Town is home.',
      changed: <String>[
        'New look: HEROES, ESSENCE, FIGHT, MAP, and SHOP along the bottom, MENU at the top.',
        'In town, QUESTS open at the GUILD and the daily chest at the VAULT. Scrolls, Daily, and the pouch sit in MENU. In a fight they stay on the fight rail.',
        'TRAIN, CAMP, and MARKET sit under the fight. Town always offers ENTER DUNGEON beside claims.',
        'A new game starts in Sandy Caverns.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MENU → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. TRAIN under the fight does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.13.16',
      date: 'Nov 2, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON. After reinstall, RESTORE CLOUD or a one-time starter pouch can bring you back.',
      fixed: <String>[
        'Playtest UI dumps no longer skip straight to semantics (fewer accidental CLAIM taps).',
      ],
      added: <String>[
        'Empty title: RESTORE CLOUD pulls your Play Games backup. A line appears when that backup exists.',
        'Fresh install: one WATCH AD starter gold pile on the hub when there was no save on the phone.',
      ],
      changed: <String>[
        'Play Games sign-in on an empty phone restores cloud before uploading a new party.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.13.15',
      date: 'Nov 2, 2026',
      bullets: <String>[
        'Your party fights on its own. Tap ENTER DUNGEON. After the first boss the gold lantern stays until you tap it.',
        'After the first boss, the gold lantern stays in the cave with Tap for gold until you tap it.',
        'The morning ping names today\'s job.',
        'The quiet ping ask is two lines: morning job, evening prize, and quiet hours. Turn it off in SETTINGS.',
        'When today\'s vault is already claimed, the hub button says ENTER DUNGEON.',
        'The SHOP dot shows only when Play lists a pack.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.13.13',
      date: 'Nov 1, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON. SHOP Cinder + season pass rows, wipe WISP hint, MIGHT RUSH.',
      added: <String>[
        'Gauntlet MIGHT: RUSH squeeze (denser swarms than SWARM) and its own Spire trophy cell.',
        'PARTY WIPED in story caves: line for the next gold lantern when WISP is unlocked.',
        'SHOP shelf: Cinder pouch and Season pass premium rows (Play price when Console lists them).',
      ],
      changed: <String>[
        'Play Console checklist in docs for activating cinder_pouch and season_pass_premium.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.13.12',
      date: 'Nov 1, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON. Spellcraft, FARM 2×/4×, SHOP offers, and pet eggs.',
      added: <String>[
        'Spellcraft: ability casts raise party-wide ability damage (MORE → SETTINGS line).',
        'FARM on cleared floors: 1× / 2× / 4× packs and matching gold and XP; TRY once if locked.',
        'ESSENCE · PETS: EGG hatch for 10 Cinders (same gacha as essence hatch).',
        'SHOP: 24h hub badge, Prospector\'s Bundle → Delver\'s Kit chain, Cinder pouch ×2 first buy, season pass premium row when Play lists it.',
      ],
      changed: <String>[
        'Month-pass claim pays +50% essence and +5 Cinders when season pass premium is owned.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.13.11',
      date: 'Nov 1, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON. Expand your bag or send pets on daily errands.',
      added: <String>[
        'GEAR · BAG: buy +5 stash slots twice with gold, or +10 once with 25 Cinders (kept on Ascend).',
        'ESSENCE · PETS: 3 errand shipments per UTC day; Bigger Shipment (+1/day, up to 5/day) costs 12 Cinders each.',
      ],
      changed: <String>[
        'SHOP blurb says bag and pet errands are gold/Cinders in GEAR and ESSENCE — not real money here.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.13.10',
      date: 'Nov 1, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON. Wipes explain damage sources; revive with Cinders or reroll quests.',
      added: <String>[
        'PARTY WIPED · Why? shows melee vs ranged/tell damage taken on that floor.',
        'REVIVE · 15 CINDERS on wipe (same rules as the ad revive). Ad-free can revive without ads when you have Cinders.',
        'MORE · QUESTS: REROLL on Daily and Side (2 per UTC day). F2P watches an ad; Ad-free rerolls without ads.',
      ],
      changed: <String>[
        'QUESTS intro says progress survives wipes.',
        'Hub SCROLLS · THE WELL still grants 1 free ticket and 2 ad steps each UTC day.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.13.9',
      date: 'Nov 1, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON. SCROLLS now has a daily Well for tickets.',
      added: <String>[
        'Hub SCROLLS · THE WELL: 1 free Ad Ticket and 2 ad steps each UTC day, then extra WATCH ads still grant tickets. Ad-free keeps its separate daily claim.',
        'SCROLLS shows WISP taps left today for the cave lantern.',
      ],
      changed: <String>[
        'PARTY WIPED still offers REVIVE — WATCH AD once per cave run.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.13.8',
      date: 'Nov 1, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON. After a wipe you can watch an ad to revive once per run.',
      added: <String>[
        'PARTY WIPED offers REVIVE — WATCH AD: 50% HP on the same floor, once per cave run. Wipe streak does not increase. Not in Ranked GR, Rift, or Daily Echo.',
      ],
      changed: <String>[
        'WATCH AD · +1 ticket still sits under REVIVE for an optional Ad Ticket.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.13.7',
      date: 'Nov 1, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON. Launch reaches the loading screen faster.',
      fixed: <String>[
        'Cold start no longer freezes with "not responding" before the loading screen.',
        'Firebase and Crashlytics start after the first frame so the Play icon clears quickly.',
      ],
      changed: <String>[
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.13.6',
      date: 'Nov 1, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON. Welcome Back scrolls, so a long drop name and Check-in stay on screen.',
      added: <String>[
        'Welcome Back can offer Watch ad: 2× offline loot. The ad doubles that trip\'s gold and essence. It stays optional.',
        'Between fights, WATCH can grant 1 Ad Ticket when no Powerup scroll is active.',
      ],
      changed: <String>[
        'After a wipe, WATCH AD · +1 ticket sits under HUB. A skip or a missed load arms the retry again.',
        'Away from the hub for 5 minutes, the last cave can keep fighting. Hub essence for that absence is not paid twice. The 12h and 24h chest still caps.',
        'A chosen Full VFX stays on after a restart. A slow fight can ease an unchosen Full down to Lite.',
        'Ascend names what this run loses: gold, regular gear, market listings, loadouts, GOLD tracks, and this run\'s floors.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
      fixed: <String>[
        'The keystone sheet lists each affix once.',
        'The fight level is the loaded level on the first frame.',
        'The mage spell on the bar reads Frost Rain.',
      ],
    ),
    ChangelogRelease(
      version: '1.13.5',
      date: 'Oct 25, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON. Race is the hero\'s look. Music stays on in the hub and in a cave.',
      changed: <String>[
        'On New Game, RACE says look only. Specialization sets the abilities.',
        'Race still locks after New Game START.',
        'Music stays on in the hub and in a cave. The next song starts when one ends. It rises for a boss and marks a cleared floor.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.13.4',
      date: 'Oct 24, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON. The party stands apart, so you can see who is swinging.',
      changed: <String>[
        'Heroes keep a body of space in the hall and in the fight, so a weapon stays visible.',
        'Ranked GR finish time on the KEY card matches the clear line. Farm Rift names the best drop from this run, or that nothing dropped.',
        'A missed Ranked GR says the seconds over par. A clear says the finish time. Only a faster clear replaces the best time.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.13.3',
      date: 'Oct 23, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON. The party stands in a line, so you can see who is swinging.',
      changed: <String>[
        'Heroes in a fight stand in a short line, so a swing is easy to follow.',
        'A cleared floor leaves one line. An item name fades before it covers a hero.',
        'A missed Ranked GR says the seconds over par. A clear says the finish time. Only a faster clear replaces the best time, and the card names that month.',
        'A Farm Rift in Stormwake ends by naming the best drop, or that nothing dropped. Gold and essence are their own sentences.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.13.2',
      date: 'Oct 22, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON. Extra gold power still buys, and each buy past the early ones adds less.',
      changed: <String>[
        'GOLD → FORGE still buys attack, armor, stamina, and mastery. Past 40 buys each one adds less on the sheet. Move, haste, and crit already did.',
        'Heroes in a fight are smaller, so the party fits the hall.',
        'A late frame takes one fight step, so a hitch does not run the fight twice.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.13.1',
      date: 'Oct 14, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON. The next fight fits on the phone.',
      changed: <String>[
        'The walk to the next pack fits on one screen. The gate still fills the opening. When the next pack does not fit, that closed gate stays on screen.',
        'The hub header keeps gold, essence, and Settings on the screen.',
        'A shrine sits on the hall the party already walks, and that fight is blessed.',
        'A chest floor opens on the chest. After two wipes, that safe floor shows the chest instead of an empty hall.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.13.0',
      date: 'Oct 13, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON. After a wipe they stand back up, and better gear goes on while they fight.',
      added: <String>[
        'AUTO EQUIP in GEAR wears a stronger piece during the fight, and while the app is closed.',
        'Spire Trophies sit on the Gauntlet card. Each squeeze under each pact pays essence the first time. A full row grants a title. All 12 grant 1 STAR.',
      ],
      changed: <String>[
        'After a wipe the party counts down and fights again. Two misses on a new floor farm the floor below, then push that floor.',
        'While the app is closed, a wipe farms the safe floor instead of stopping.',
        'Welcome Back lists floors, kills, levels, the best drop, and why the catch-up stopped.',
        'Welcome Back\'s main button goes back into the cave. On the hub it enters the dungeon. In the cave it continues the fight.',
        'After Ascend, the toast and the hub say the next run is faster. Blessing stays on that run.',
        'Between each Gauntlet boss, four squeezes change the floor: tight rooms, a swarm, one echoed tell, or extra gates. The order rotates after each boss.',
        'After an Ashen clear, the game says PRACTICE is free on that cave.',
        'A missed KEY says how far the clock ran over par.',
        'AUTO EQUIP names the piece it wore.',
        'Ranked GR shows the time left in the fight, and the card shows the best clear time beside the rank.',
        'Farm Rift names the next tier and the gold and essence it pays. Drops still land in the room during the run.',
        'The Gauntlet card names the essence on boss floors 5, 10, and 15. A Spire row one squeeze short names that squeeze.',
        'BLESSING shows what the next Ascend adds beside the stacks you have.',
        'Welcome Back says when the party farmed the safe floor. A failed push returns to that floor.',
        'A cleared floor names who leveled. A cleared boss names the next floor or the next cave.',
        'Cave gold and hub gold stay in separate sentences.',
        'A shrine blesses the party for that fight. A choke slows them.',
        'At AL2 the fifth slot shows an empty chair and 80 essence before the buy.',
        'A relic short on Embers or Cinders says which pile is missing.',
        'The hub says when a pet on an errand comes home.',
        'Craft Trial names the Apex it counts before you start.',
        'PATH follows the cave TODAY names. Locked lands stay quiet.',
        'A neighbor cave does not reuse the cultist picture from the cave beside it.',
        'The quiet ping asks after the first cleared floor. A closed cave pings once if it hits the time cap.',
        'A cleared floor shows a short line with gold, XP, and the best drop. Loot is sucked in once.',
        'Crits say CRIT. A boss room plays its sound when it opens.',
        'Screen shake has its own switch. Enemy health bars hide until that foe is hurt.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
      fixed: <String>[
        'The party row on a phone no longer clips names.',
        'Boss warnings stay on top of other fight text.',
        'A full bag says Bag full.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.195',
      date: 'Oct 11, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON. Gold and essence menus stay hidden until you beat the first boss.',
      changed: <String>[
        'The first boss, on floor 2, is a fight a new party can finish.',
        'On the first floor the party fights on its own. Repeat, Next, and the fist wait until that floor is clear.',
        'The second Ascend pays more essence than the first. The reward it shows is triple the first one.',
        'Each Ascend after that shows at least half again the essence of the one before.',
        'After KEY, the hub names the next Gauntlet boss. The floor 25 prize stays on the card.',
        'Ranked GR and Farm Rift name the next rank. The rank 5 prize stays on the card.',
        'After Gauntlet floor 100, the hub moves on to Ranked GR. Later Spire floors stay a personal best.',
        'The first Gauntlet run is four floors, then a boss: tight corridors, a swarm, a borrowed boss tell, and extra gates. Later floors repeat one of those squeezes, on F8, F13, and so on. Wipe or leave still returns to the hub.',
        'Ranked GR in the fight says no gear and a clock. Farm Rift says loot and no fail timer.',
        'Ashen Crown shows the week\'s telegraph on the fight line before the boss shouts it.',
        'Standing in a choke says CHOKE, a treasure room says CHEST, and a shrine says SHRINE.',
        'The party row in a cave shows each hero\'s name.',
        'Gauntlet asks you to pick a climb: MIGHT hits harder, WARD takes less, GREED pays double essence and the party is softer.',
        'After that boss, if today\'s reward is already claimed, the hub says tomorrow is one cave until the first Ascend.',
        'Welcome Back says one cave fills an empty vault. It says the prize is waiting only when CLAIM is ready.',
        'Before the first Ascend, a boss that falls while you are away does not tell you to Ascend.',
        'Welcome Back says the party kept fighting when they were in the cave. Hub gold is only the hub.',
        'An unclaimed vault prize does not wait until tomorrow. The line says to claim it before the day ends.',
        'CLAIM sits on the cave while the vault is ready, so the prize is not stuck on the hub.',
        'After the first boss, the quiet ping asks once when a floor is clear, not only back on the hub.',
        'In the cave, a line says the party keeps fighting if you close the app. On the hub, gold gathers.',
        'A minute in the cave with nothing finished still opens Welcome Back.',
        'Goblin brutes fight as goblins. Spitters in Hollow Grove, Blightfen, Brassvault, and Mothveil are that cave\'s mite. Ashen colossi are ash brutes.',
        'Goblin\'s Hideout, Sunken Tidehold, Ashen Vault, Hollow Grove, and Blightfen keep their own floors.',
        'Sandy Caverns can show a buried hall.',
        'The boot screen says the party keeps fighting when you leave.',
        'Coming back inside a cave opens Welcome Back as one card.',
        'When Welcome Back and the chase both claim a prize, one button claims it and the other says CLOSE.',
        'The first-boss hint stays on the fight line.',
        'Cave gold shrinks so the vault claim still fits.',
        'Relics say 1 Ember and 1 Cinder.',
        'An achievement that pays essence shows that amount on the toast.',
        'Guides name the vault with the same line as Welcome Back.',
        'Leaving Gauntlet, Ranked GR, Farm Rift, or Ashen Crown names that hunt.',
        'Area spells land on the enemy group they can cover. A hero finishes a badly hurt foe before switching.',
        'Heroes enter the cave already moving. The still picture stays off the fight.',
        'Before the first boss the bottom bar is GEAR and MORE only, even after the first coins.',
        'The first wipe before that boss wears better bag gear and fights the same floor again.',
        'A wipe that names a menu has a button that opens that menu. A flask tip opens GOLD.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
      fixed: <String>[
        'A wipe hides the line that says the party keeps fighting.',
        'OPEN BAG on a wipe opens the bag, even when a new hero is waiting.',
        'A wipe you reopen still shows that fight\'s damage, not zeros.',
        'BLESSING keeps that name. Permanent buys say they stay after Ascend.',
        'With no pets, PETS starts at the hatch, not the fight rules.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.194',
      date: 'Oct 4, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON, then tap the fight — swords, bows, and spells now sound like the weapons they are.',
      changed: <String>[
        'Sound overhaul: real weapon, bow and spell sounds, more music.',
        'A bowstring plays when an arrow leaves, and a spell plays when it is cast.',
        'Hub and caves rotate songs, with a quiet stretch between them.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.193',
      date: 'Oct 1, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON, then tap the fight — this patch makes heroes move their arms and legs, and makes armor look like armor.',
      changed: <String>[
        'Warrior, rogue, mage, and healer move their arms and legs in a fight.',
        'A walk or run lifts a foot and swings the opposite arm. The weapon stays in the hand.',
        'Mages and healers take a shorter step so the robe stays down.',
        'Warrior strikes and spells play their own pose while they fire.',
        'Mail, leather, and holy plate read as armor. Bows are a stave, and both daggers show.',
        'Weapons, shields, shoulders, and short gloves sit on the body. Armor covers the cloth underneath.',
        'The blue ring around warriors and the white ring over the healer helm are gone.',
        'The hub shows how many bosses are left until the next Ascend, and keeps an Ascend button when the run is ready.',
        'Hunters hold a bow, crossbow, or gun in the main hand.',
        'Pets keep up when MOVE is forged.',
        'Rimeglass and Brassvault have their own monsters. King\'s Fort and Blightfen no longer copy another cave.',
        'The first room of a floor marks who is walking.',
        'RANKS can show the whole season, not only the first 25. A month with no public boards still shows your party.',
        'CAMP keeps the essence levels you already bought.',
        'Kit names, quest pay, the vault, and enemy tells match what the game does.',
        'Longshot and Glacecast hit closer to the rest of the party.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
      fixed: <String>[
        'Shots, swings, and bolts stop at walls, including a diagonal corner.',
        'The party no longer sticks on a diagonal corner. Blink and charge stop at the wall.',
        'Shop rows Play has not listed stay hidden.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.192',
      date: 'Sep 29, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON, then tap the fight — this patch gives each cave its own music and a clearer hit, spell, and button sound.',
      added: <String>[
        'Five cave songs: warm, dark, ice, wet, and storm. Sandy and Goblin share the warm one. King\'s Fort and Blightfen use the dark song.',
      ],
      changed: <String>[
        'Hits, spells, loot, level-up, and boss landings are fuller. A hurt hero, a heal, a shield, and a boss wind-up each have their own sound.',
        'Buttons differ: a tap, a tab, a yes, a back, and a no. Buying and forging have their own sounds too.',
        'Music rests for a shorter gap, then comes back. Hub song is unchanged.',
        'Fight rooms hold more enemies. Threat and rewards stay the same.',
        'RANKS shows a public party power list.',
        'Spell sparks still show when visuals are set to Lite.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
      fixed: <String>[
        'Tip a friend still pays 10 Ad Tickets when the first install check missed.',
        'Claiming a quest still lists the reward on TODAY.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.191',
      date: 'Sep 29, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON, then tap the fight — this patch lets you tip a friend for Ad Tickets.',
      added: <String>[
        'SCROLLS → TIP A FRIEND shares a Play link. You get 10 Ad Tickets when a friend installs and opens the app, up to 30 friends.',
      ],
      changed: <String>[
        'The gold lantern shows in caves. Tap for a small pile. WATCH AD pays a bigger pile that grows with how far the save has come.',
        'Daily Run scales from yesterday\'s PUSH clear so it stays a stretch.',
        'Pinch with two fingers to zoom the cave.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.190',
      date: 'Sep 29, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON, then tap the fight — this patch makes every floor a place worth watching.',
      added: <String>[
        'Each floor has a mood, like Frozen Halls or Flooded Halls. Its name shows at the top between fights.',
        'Every cave has its own signature room right before the stairs: a throne in King\'s Fort, a big gear in Brassvault, an ice spire in Rimeglass.',
        'Quiet shrine rooms with a glowing altar. They are only for looking; they give no power.',
        'Rare wonder rooms, about one floor in twelve: a hoard, a giant skeleton, or starlight through a broken roof. Also only for looking.',
        'New owned props in every cave: altars, statues, bookshelves, banners, crystals, cauldrons, sacks, chains, and two pieces only that cave has.',
        'Snow, embers, spores, bubbles, sparks, or moths drift through each cave. Minimal VFX turns them off.',
      ],
      changed: <String>[
        'Rooms are built around one lit centrepiece. Props stand in groups like camps, crypts, and forges instead of a random scatter.',
        'Walls have a visible front, torches light the floor, and rooms you have not reached stay dim until the party walks in.',
        'Room chests open once you loot them. The stairs light up when they unlock.',
        'Enemy counts and fights are the same as before.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'Race still locks after New Game START.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.189',
      date: 'Sep 28, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON, then tap the fight — this patch adds a WISP gold gift with an optional ad for a bigger pile and 1 hour ×2 gold on hub.',
      added: <String>[
        'After your first dungeon, a gold lantern can appear in a cave. '
            'Tap for a small pile. WATCH a short ad for a bigger gold pile.',
      ],
      changed: <String>[
        'Worn gear shows its real item level.',
        'CLEAN says when it would sell an upgrade.',
        'A piece you take off stays in the bag.',
        'ENTER KEY uses the dial you set. At Lv100, KEY is one night\'s job.',
        'The hub, shop, and bag use one main button.',
        'Race still locks after New Game START.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.188',
      date: 'Sep 28, 2026',
      summary:
          'Your party fights on its own. Tap ENTER DUNGEON, then tap the fight — this patch adds a party name, real item level on worn gear, and one main button on the hub, shop, and bag.',
      added: <String>[
        'Name your party on New Game. Season ranks show that name.',
        'Racist, Nazi, and political names are turned away.',
      ],
      changed: <String>[
        'Worn gear shows its real item level.',
        'CLEAN says when it would sell an upgrade.',
        'A piece you take off stays in the bag.',
        'ENTER KEY uses the dial you set. At Lv100, KEY is one night\'s job.',
        'The hub, shop, and bag use one main button.',
        'Race still locks after New Game START.',
        'PATH still runs Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
        'At party Lv100, MORE → CRAFT still runs a monthly Craft Trial.',
        'KEY waits until every active hero is Lv100.',
        'Ranked GR packs still scale with rank only. GOLD → FORGE does not buff monsters.',
        'Ascend still says Rebuild your bag. At AL 20, BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.187',
      bullets: <String>[
        'Your party fights on its own. Tap ENTER DUNGEON, then tap the fight.',
        'Worn gear shows its real item level, and CLEAN says when it would sell an upgrade. A piece you take off stays in the bag. ENTER KEY uses the dial you set. At Lv100, KEY is one night\'s job. The hub, shop, and bag use one main button.',
        'Race still locks after New Game START. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). At party Lv100, MORE → CRAFT still runs a monthly Craft Trial. KEY waits until every active hero is Lv100. Ranked GR packs still scale with rank only — GOLD → FORGE does not buff monsters. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.186',
      bullets: <String>[
        'Your party fights on its own. Tap ENTER DUNGEON, then tap the fight. ESSENCE → RELICS are unique finds: Embers from bosses and Ascend discover and level them. Cinders are a slow glow — one from the Daily Vault, two Ad Tickets, or a cheap pouch — used to salvage or trade a few Embers each week. At party Lv100, MORE → CRAFT still runs a monthly Craft Trial (Apex gear only).',
        'Race still locks after New Game START. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). KEY waits until every active hero is Lv100. Ranked GR packs still scale with rank only — GOLD → FORGE does not buff monsters. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.185',
      bullets: <String>[
        'Your party fights on its own. After the first floor, the hub hunt names the next floor so you know what to push before the boss.',
        'After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100. Caves stay snappier in crowded fights, and stacked mobs unstick instead of gluing together. Race still locks after New Game START. KEY waits until every active hero is Lv100. Ranked GR packs still scale with rank only — GOLD → FORGE does not buff monsters. After GR20 each rank multiplies toughness so GR239 is not GR25. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.184',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'Caves stay snappier in crowded fights, and stacked mobs unstick instead of gluing together. Race still locks after New Game START. KEY waits until every active hero is Lv100. Ranked GR packs still scale with rank only — GOLD → FORGE does not buff monsters. After GR20 each rank multiplies toughness so GR239 is not GR25. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.183',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'Caves fight differently: Sandy piles up front, Tide nets the mid room, Brass stacks elites. Pack jobs shout their own tells, and bosses telegraph that tell — Tide WAVE, Fen SPIT, Brass still WIND-UP then SLAM. Race still locks after New Game START. KEY waits until every active hero is Lv100. Ranked GR packs still scale with rank only — GOLD → FORGE does not buff monsters. After GR20 each rank multiplies toughness so GR239 is not GR25. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.182',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'GEAR and the cave now show loot on the doll: uncommon steel, rare bulk, epic gold, and more distinct weapons. Race still locks after New Game START. Sandy packs spit and crash; the first boss winds up then SLAM. Form kits keep their silhouette. KEY waits until every active hero is Lv100. Ranked GR packs still scale with rank only — GOLD → FORGE does not buff monsters. After GR20 each rank multiplies toughness so GR239 is not GR25. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.181',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'Sandy packs spit and crash; the first boss winds up then SLAM. New Game LOOK picks a race (Human through Goblin) per hero — it stays locked after START. Form kits keep their silhouette. KEY waits until every active hero is Lv100. Ranked GR packs still scale with rank only — GOLD → FORGE does not buff monsters. After GR20 each rank multiplies toughness so GR239 is not GR25. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.180',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'Sandy packs spit and crash; the first boss winds up then SLAM. New Game and GEAR LOOK pick a race (Human through Goblin) per hero. Form kits keep their silhouette. KEY waits until every active hero is Lv100. Ranked GR packs still scale with rank only — GOLD → FORGE does not buff monsters. After GR20 each rank multiplies toughness so GR239 is not GR25. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.179',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'New Game and GEAR LOOK pick a race (Human through Goblin) per hero. Form kits keep their silhouette. KEY waits until every active hero is Lv100. Ranked GR packs still scale with rank only — GOLD → FORGE does not buff monsters. After GR20 each rank multiplies toughness so GR239 is not GR25. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.178',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'Ranked GR packs scale with rank only — GOLD → FORGE does not buff monsters. After GR20 each rank multiplies toughness so GR239 is not GR25. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.177',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'Ranked GR1–20 follow rank only — a fat GOLD → FORGE no longer walls the first step. After GR20 packs climb with rank and ATK/HASTE so GR239 is not GR25. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.176',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'Ranked GR packs now scale with rank and with a fat GOLD → FORGE (ATK + HASTE) — GR200 is not GR25. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.175',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'Ranked GR past 20 still uses the 90s clock, but packs keep getting tougher — GR250 is no longer GR25. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.174',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'Hub hunt now says why that job is next. SETTINGS can hide heal numbers, compact combat digits, and toggle enemy HP bars. KEY affixes and Gauntlet next-boss / treasure sit on the existing dungeon strip. MORE · QUESTS / CRAFT stay off the ENDGAME map. SHOP forever SCROLLS are convenience power, not BiS-for-cash. Gauntlet floors between bosses can still squeeze, swarm, echo a tell, or add gates. Ranked GR is still on hub ENDGAME. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.173',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'Gauntlet floors between bosses can squeeze, swarm, echo a past boss tell, or add extra gates (same fight). Hub PATH is a continent map (no scroll strip). Floors grow with KEY and AL; rooms are not just boxes. PUSH pays a little essence (farm does not). SHOP sells forever SCROLLS; redeem a code in SHOP or SETTINGS. MORE → CRAFT still has a monthly Craft Trial at party Lv100. Ranked GR is still on hub ENDGAME. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). KEY and Farm Rift keep going past 20. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.171',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'Hub PATH is a continent map (no scroll strip). Floors grow with KEY and AL; rooms are not just boxes. PUSH pays a little essence (farm does not). SHOP sells forever SCROLLS; redeem a code in SHOP or SETTINGS. MORE → CRAFT still has a monthly Craft Trial at party Lv100. Ranked GR is still on hub ENDGAME. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). KEY and Farm Rift keep going past 20. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.170',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'MORE → CRAFT has a monthly Craft Trial at party Lv100 (Apex gear only). At AL 20, BLESSING keeps STAR NODES points from Ashen, Craft Trial, and REBORN until you spend them. Farm Rift (Stormwake) and Ranked GR (Mothveil) still fill a progress bar to a Rift Guardian. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). KEY and Farm Rift keep going past 20. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.169',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'Farm Rift (Stormwake) and Ranked GR (Mothveil) now match a Diablo 3 pair: kills fill a progress bar, then a Rift Guardian. Farm has no fail timer and still drops gear mid-run; Ranked GR keeps the par clock, no mid-run gear, and Play PB. KEY this week still borrows another cave’s pack jobs and boss tell. Gauntlet bosses still cycle tells every 5 floors. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). KEY and Farm Rift keep going past 20. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.168',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'KEY this week borrows another cave’s pack jobs and boss tell (PATH art stays). Farm Rift is still a Stormwake kill quota. Gauntlet bosses still cycle tells every 5 floors. Ranked GR: gold mid-run, no gear; Play board on a Play install + sign-in (local PB still on hub). PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). KEY and Farm Rift keep going past 20. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.167',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'KEY this week borrows another cave’s pack jobs and boss tell (PATH art stays). Farm Rift is still a Stormwake kill quota. Gauntlet bosses still cycle tells every 5 floors. Ranked GR: gold mid-run, no gear; local PB until a Play board ID exists. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). KEY and Farm Rift keep going past 20. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.166',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'Gauntlet bosses cycle a different tell every 5 floors (SHARD, WAVE, WIND-UP, …). Ranked GR: gold mid-run, no gear; local PB until a Play board ID exists. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). KEY and Farm Rift keep going past 20. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.165',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'Ranked GR on hub ENDGAME is the next rank after your best (GR34 → GR35) — no KEY dial. Ashen Crown still visits a different shipped cave each week. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). KEY and Farm Rift keep going past 20. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.164',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'Ashen Crown visits a different shipped cave each week — same tickets, not a 16th dungeon. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). KEY, Farm Rift, and Ranked GR keep going past 20. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.163',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). KEY, Farm Rift, and Ranked GR keep going past 20 — packs get harder, the hunt does not stop. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.162',
      bullets: <String>[
        'Your party fights on its own. After the first cave, keep leveling the party — the extra hunts wait until everyone is Lv100.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). The hub hunt still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.161',
      bullets: <String>[
        'Your party fights on its own. Pack kits dump their storms even when combo, a DoT, or empty mana would have locked a single-target nuke.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). The hub hunt still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.160',
      bullets: <String>[
        'Your party fights on its own. Pack damage is closer together — Destruction rains fire on the clump instead of Chaos Bolt, Combat Flurry still hits one extra foe.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). The hub hunt still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.159',
      bullets: <String>[
        'Your party fights on its own. Damage kits now hit packs in the same band — Arms Sweeping and Combat Flurry stay one extra foe, casters drop storms on the clump.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). The hub hunt still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.158',
      bullets: <String>[
        'Your party fights on its own. Pack kits share the same pack tools: Earthquake, Flamestrike, Death and Decay, Thrash. Combat Rogue Blade Flurry hits one extra foe; Fan of Knives waits for a big pack.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). The hub hunt still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.156',
      bullets: <String>[
        'Your party fights on its own. GEAR uses EQUIP; BAG keeps FILTERS on the sheet; compare leads with ATK / DEF / STA.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). The hub hunt still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.155',
      bullets: <String>[
        'Your party fights on its own. Cold start opens on Cognifox Studio, then one cave beat the first time — tap the fight to help.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). The hub hunt still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.154',
      bullets: <String>[
        'Your party fights on its own. Tap ENTER, then tap the fight — combat is on screen in about a minute.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). The hub hunt still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.153',
      bullets: <String>[
        'New drops sit under the 75% crit cap — Crit on gear is smaller, Mastery at level 100 actually matters. GOLD adds a MASTERY track; ESSENCE CAMP adds Aegis (DEF). Relics upgrade to T6.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). The hub hunt still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.152',
      bullets: <String>[
        'Endgame fights read clearer: KEY affix banners in the dungeon, Ashen Crown CROWN → SLAM → IGNITE, Gauntlet SHARD scales past F100. Gauntlet milestones now F150 and F200.',
        'Ashen Crown enter builds the floor immediately — no stuck Loading floor… after CROWN.',
        'ENDGAME map blurbs split Ranked GR (no gear) from Farm Rift (loot). Week goals mix KEY, Spire, GR, and Ashen Crown — not only KEY +2. TODAY adds roster hints for the weekly affix.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.151',
      bullets: <String>[
        'Zone packs have jobs: swarm, then backline, then elites. Each boss has its own tell — Tide WAVE, Brass WIND-UP, Fen SPIT. Trash names match the zone.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). The hub hunt still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.149',
      bullets: <String>[
        'Floor clear says gold once — no +240g then +240 g again. Hub POWERUPS camera is a side-view camera on the PATH.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). The hub hunt still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.148',
      bullets: <String>[
        'Hub POWERUPS is a camera on the PATH — tap for Ad Tickets and timed boosts. Settings stays in the header.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). The hub hunt still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.147',
      bullets: <String>[
        'Ranked GR20 keeps about a minute on the clock — more kills and tougher packs, not a 46s fuse. Elemental Chain Lightning sits closer to the party.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). The hub hunt still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.146',
      bullets: <String>[
        'Combat Rogue hits with the melee pack again — Sinister Strike, energy, Blade Flurry, and Killing Spree. BM and Elemental stay in band.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). The hub hunt still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.145',
      bullets: <String>[
        'Hub KEY / Vault / Week crumbs hide when the hunt is already KEY, Gauntlet, Ranked GR, Farm Rift, or Ashen. One job on the card.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). The hub hunt still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.144',
      bullets: <String>[
        'Wipe panel stays quiet unless the fight proved a gap (GOLD / BAG / KEY). No guess after two wipes.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). The hub hunt still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.143',
      bullets: <String>[
        'The hub hunt line dropped the TODAY stamp. READY / ALMOST and the job stay. Same PATH | ENDGAME map.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). The hub hunt still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.142',
      bullets: <String>[
        'Wearing a two-hander and tapping a one-hand or off-hand now swaps the full 1H + off-hand set. TODAY counts that as one better item, not two.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.141',
      bullets: <String>[
        'CRAFT is hero → slot → one CRAFT / UPGRADE button. Farm meter sits on the recipe; vault stays folded. Same MORE → CRAFT door.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.140',
      bullets: <String>[
        'Party Lv100 opens a hub ENDGAME tab with its own map — Gauntlet, Ranked GR, Farm Rift, and Ashen Crown. Not under the 15 zones; KEY still holds the dials.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.139',
      bullets: <String>[
        'Party Lv100 opens an ENDGAME act on the PATH past Mothveil — tap Gauntlet, Ranked GR, Farm Rift, or Ashen Crown to enter. Same 15 zones; KEY still holds the dials.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.138',
      bullets: <String>[
        'TODAY chase is clearer: vault payday without season jargon, EQUIP N with slot, plain rebuild-bag tips, and READY detail kept on short phones.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.137',
      bullets: <String>[
        'Elemental Shamans can Overload: Lightning Bolt, Lava Burst, and Earth Shock sometimes echo a free second bolt.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.136',
      bullets: <String>[
        'Dungeon floors branch more: hub chambers open side elite alcoves, decoy dead-ends add clutter, corridors wind instead of straight L-turns.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.135',
      bullets: <String>[
        'Subtlety Shadow Dance vanishes into shadow with haste openers. Combat / Fury / Ret / Frost DK share tuned up; Demonology pet lean trimmed for fairness.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.134',
      bullets: <String>[
        'Druid forms show on dungeon / GEAR / HUD (owlkin, cat, bear, tree). Balance gains Insect Swarm + Solar/Lunar Eclipse; Feral builds combo into Ferocious Bite.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.133',
      bullets: <String>[
        'SETTINGS splits into Sound · Display · Bag · Account. Loading splash cycles dungeon stills. Clearer leather/mail helms on the paper doll.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.132',
      bullets: <String>[
        'Wipe soft tip after 2 same-floor wipes when no proven POWER deficit. Week goal ALMOST/READY beats Done for today. Play BOARDS hide dead leaderboards without Play install + sign-in.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.131',
      bullets: <String>[
        'Kit HUD: capped chips keep identity CDs (PROT Block/Slam, Disc Penance, Fire Pyro/Combustion, Combat Blades/Spree) — no more catalog-order bury.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.130',
      bullets: <String>[
        'Welcome Back says where you were: hub sanctuary gold only, or mid-dungeon fight with AFK assist — combat gold is never labeled sanctuary.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.129',
      bullets: <String>[
        'Clearer dailies: MORE · INFO pins Vault · Daily Run · Quests as three different buttons; new THREE DAILIES guide; TODAY crumbs say what tonight is not.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.128',
      bullets: <String>[
        'Smoother hub: PATH no longer rebuilds every torch flicker — only the HERE ring pulses, after the first paint.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.127',
      bullets: <String>[
        'AL 20 hub header teases the next hunt (party levels / KEY / Gauntlet) — no more MAX that looks like game over.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.126',
      bullets: <String>[
        'Fairness: Arms / Frost DK / Fury / Ret / Subtlety lifted out of soft LOW — Sweeping Strikes and frost shatter carry the identity.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.125',
      bullets: <String>[
        'Faster cold start: hub ambience loads first; combat SFX and Play ads/shop warm after the first hub paint.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.124',
      bullets: <String>[
        'Fairness pass: Destruction Chaos Bolt / Rain / fillers trimmed so live DPS share stays in band.',
        'Melee lean: Arms / Fury / Combat / Frost DK / Ret get a small kitOut bump so plate and rogue kits feel closer to casters.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.123',
      bullets: <String>[
        'VFX audit fixes: Lite spawns ground discs and buff aura rings again; nature heals read green not poison; Chaos Bolt flame burst; Vendetta red shadow tint; enemy specials get themed rings (HEX, CLEAVE, PULSE).',
        'Kit VFX: explicit cast tints on thin kits — Fireball, Frostbolt, Mortal Strike, Aimed Shot, Crusader Strike, Healing Wave, Mind Flay, Arcane Blast, and more.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.122',
      bullets: <String>[
        'Sound cleanup: spells no longer layer a meaty material chirp under the school clip; unused generic hit bank removed; Kenney reference audio no longer ships in the APK.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.121',
      bullets: <String>[
        'Combat audio: variation banks — six spell clips per school plus weighted pitch/volume pick; weapon hits keep five variants with the same mixer. Crits bias toward heavier clips.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.120',
      bullets: <String>[
        'Spell SFX: each school is a short 5-layer chirp (fire / frost / holy / shadow / arcane / nature / lightning) plus new demon and poison hits for Demo and toxin kits. Physical stays on weapon hit + swish layers.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.119',
      bullets: <String>[
        'Sound: free CC0 hub music (Heavenly Loop), warmer soft SFX + ambience pads — no paid pack needed. Dungeon music and unlock chime stay as owned loops.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.118',
      bullets: <String>[
        'Sound: softer owned SFX replace the arcade Kenney clips; lower default SFX/music mix; combat/loot/unlock rate limits; big unlock chime only on zone/Ascend/relic/pet hatch/achievement — everyday buys use a quiet UI tick.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.117',
      bullets: <String>[
        'Hub TODAY: chase owns the big button (Gauntlet / Ranked GR / Farm Rift / claims) — not a plain ENTER with the hunt buried as a grey chip. READY claims dropped the double “ready” progress echo.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.116',
      bullets: <String>[
        'QUESTS polish: Week and Contract never roll the same goal, and titles drop the clunky “Week: Hard: …” stacking.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.115',
      bullets: <String>[
        'QUESTS rebuild: five slots now — Daily, Bounty, Side, Week, and Contract. Week refreshes each ISO week; Contract hunts KEY / Gauntlet / Farm Rift / Ranked GR / Ashen Crown once your party is all Lv100.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.114',
      bullets: <String>[
        'Dungeon floors are bigger: halls instead of closets, the path snakes instead of a straight tunnel, and treasure sits in a side vault off the stairs.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.113',
      bullets: <String>[
        'SHOP buys are live on Play installs: cheap Full Boost packs, ad-free, and a small supporter pack — same boost power as POWERUPS tickets. RESTORE PURCHASES brings back one-time packs after reinstall.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.112',
      bullets: <String>[
        'CRAFT upgrades are easier to finish: any zone shard pays the recipe (KEY / Rift / late floors count), R2/R3 costs are shorter, and the craft screen shows the real upgrade bill — not the R1 price.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.111',
      bullets: <String>[
        'Heroes read as their spec: each spec now washes its own color onto the doll in the dungeon, GEAR and the party bar — a Frost DK no longer looks like a Warrior in the same plate.',
        'Movement feel: heroes bob per step and swing the held weapon while walking, and getting hit is a short recoil instead of a phantom step. Weapons and shields now sit in the hand — ten of them were anchored to empty air, so swords, staves, bows, maces and axes hung beside the fist.',
        'Dungeons open faster: floor art no longer decodes ~97 bag icons that are never drawn in a fight.',
        'Music no longer restarts from the top when you tap hub/menu buttons — it keeps looping.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.110',
      bullets: <String>[
        'Floor feel: rooms have jobs now — choke = tight killbox + narrow door, treasure = quiet alcove with the chest. Late zones (Crystal, Storm, Rime, Fen…) are multi-chamber again instead of one open pit.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.109',
      bullets: <String>[
        'Dungeon feel: camera shakes on crits, kills, and God Hand. God Hand smash is louder (style-colored rings). Cleared chamber doors flash OPEN → with a gold rim so the next room is obvious.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.108',
      bullets: <String>[
        'Dungeon combat look: enemies flash when hit, casters show a cast ring, bosses are bigger with a wind-up telegraph. Frost DK / Unholy / Elemental / Enhancement spells read clearer. Lite VFX still shows crits, big heals, and BLOCK.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.107',
      bullets: <String>[
        'Background music in hub and dungeon — soft loops that sit under ambience and combat SFX. MORE → SETTINGS has Music volume (Off / Low / Med / High) separate from Ambience.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.106',
      bullets: <String>[
        'Dungeon resume paints the floor fast (no stuck Loading floor…). Wipe panel is one clear sheet. Bag auto-clean toasts are throttled. Hub QUIETS vault/KEY/WATCH duplicate chrome; GEAR row says Ranged · Trinkets · Flask.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.105',
      bullets: <String>[
        'POWERUPS: watch an ad for Ad Tickets, then spend on Sharp Edge / Gold Rush / Full Boost / Away Bonus. Same strength as before (+25% ATK · ×2 gold).',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.104',
      bullets: <String>[
        'Gold and Essence are back at the top — hub, dungeon HUD, and every menu sheet (GEAR / GOLD / ESSENCE / …).',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.103',
      bullets: <String>[
        'Clearer dailies: Daily Vault, Daily Run, and Quests are named apart on TODAY / guides. KEEP says Ascend Blessing vs Star Nodes; old heirloom marked legacy (Apex is keep-gear).',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.102',
      bullets: <String>[
        'One notice system: tips, floor celebrate, and wipe danger share one slot (no separate clear banner fighting toast).',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.101',
      bullets: <String>[
        'Floor clear popups: one payoff banner when the floor finishes (F1 CLEAR · gold/loot) — no double congrats on last kill, no GO floater, HOLD stays quiet.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.100',
      bullets: <String>[
        'Dungeon map no longer sticks on Loading floor… after clear / resume — tiles paint as soon as floors load.',
        'Sheets close for CLAIM / ENTER / LEAVE; MORE opens QUESTS when TODAY is a claim; Apex Slag farm text stays honest before Gauntlet; gate-locked HUD stays quiet mid-fight.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.99',
      bullets: <String>[
        'Clear floor polish: one CLEAR banner (no double stairs toast), faster walk to stairs, brown HOLD to skip the walk, target corner says CLEAR instead of a leftover elite.',
        'Hub/KEY: Discord welcome stays quiet at endgame / READY chase; TODAY has TalkBack label; KEY sheet opens on today’s hunt tab; BAG sheet says real upgrade count.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.98',
      bullets: <String>[
        'AL 20 hub polish: Done for today opens KEY · BOARDS as the big button; KEY chase shows +iLvl · affixes · par for the chase key; AL pill names the hunt; READY claimables drop double READY chrome.',
        'Dungeon feel: KEY timer stays visible; bigger God Hand; wipe tips cover fast melts (POWER); LEAVE copy knows clear vs KEY; clear loot banner lasts longer; kit tap shows identity line; market UPGRADE badge before buy.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.97',
      bullets: <String>[
        'Combat SFX: weapon hits (blade / axe / blunt / dagger / fist / bow) and spell schools (fire / frost / holy / shadow / arcane / nature / lightning). Each combat clip waits ~3s before it can play again — no more haste sword spam.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.96',
      bullets: <String>[
        'SHOP buttons say Coming later (Play Billing not live yet) — prices are the planned catalog only. Wipe tips say POWER for ATK/DEF/STA; OPEN POWER opens GOLD tracks.',
        'Play production polish backlog + billing fields on the save (ad-free / starter / bag slots) ready for the post-launch Billing wave. Endgame TODAY can say Fallback · Push Gauntlet PB when the ladder is quiet.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.95',
      bullets: <String>[
        'Menus follow currency: GOLD = forge tracks + market (flasks/listings); ESSENCE = tracks, essence shop, relics, pets; SHOP = real-money convenience (boosts / ad-free — billing soon). POWERUPS ads stay on the hub.',
        'Relics moved off MORE into ESSENCE. Wipe / TODAY market tips open GOLD → MARKET.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.94',
      bullets: <String>[
        'Bottom bar now puts ESSENCE upgrades up front: GEAR · GOLD · SHOP · ESSENCE · MORE (KEY is a sixth hub tab after MORE at party max level). Same five tabs in dungeon; LEAVE is the sixth slot there. QUESTS moved into MORE so lasting tracks are one tap away.',
        'Claim ready quests from TODAY or MORE · QUESTS (dungeon CLAIM chip unchanged). Relics and Craft stay as MORE rows.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.93',
      bullets: <String>[
        'Bottom bar is TT2-style color blocks: GEAR · GOLD · SHOP · QUESTS · MORE (KEY joins as a sixth hub tab at party max level — SHOP stays). Dungeon always shows six slots with LEAVE; no overflow collapse. Each open sheet has a one-line job hint under the title.',
        'Relics / Craft / Essence stay as MORE rows. Badges sit on the tab corner; a tip line above the bar names what waits. Set KEY from the hub before a run; dungeon top menu still opens KEY mid-floor.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.92',
      bullets: <String>[
        'Bottom bar is one shared row for hub and dungeon (always visible under sheets). Tabs: GEAR · GOLD · SHOP · QUESTS · MORE. When the party is max level, KEY replaces SHOP on the hub bar (SHOP moves into MORE).',
        'POWER is gone as a tab: GOLD is run tracks, SHOP is flasks/listings, Relics/Craft/Essence open as MORE rows. Wipe tips say OPEN GOLD / OPEN SHOP.',
        'Dungeon HUD is thinner: status line (zone · floor · KEY timer) plus FARM/PUSH and God Hand. Zoom stays in SETTINGS. Party strip is narrower and dims more.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.91',
      bullets: <String>[
        'Endgame modes look different: Gauntlet stays Crystal Spire climb; Farm Rift runs Stormwake (loot mid-run); Ranked GR runs Mothveil ranked (no mid-run gear). KEY copy / HUD say CLIMB · FARM · RANK.',
        'Dungeon HUD keeps a steady size mid-run (no shrink when timers tick); zoom NEAR/MID/FAR is long-press only so God Hand taps do not change scale.',
        'Gear dolls: thicker mage/rogue capes (attack cape moves); rare chest/cloak/hands thicker+gold; boots BAG uses foot icons; shield_aegis / frill_prism; gloves t2; authored cape masters stay read-only.',
        'Android Back closes open menus (GEAR/POWER/…) instead of leaving play. Leaving the app mid-dungeon freezes combat and flushes a save.',
        'Menus share one pixel icon set — settings cog and KEY are gold PNG like GEAR/POWER. Settings toggles/sliders and Apex folds use MenuChrome (no Material Switch/ExpansionTile). TODAY buttons say ENTER KEY / GAUNTLET / RIFT without emoji.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.90',
      bullets: <String>[
        'KEY nights keep map HERE on the hunt zone; caption shows KEY +N · affixes. Header hides gold/min on endgame nights (Tonight · hunt). First Spire chase names boss-every-5 / wipe→hub. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'Wipe dial tips open KEY as primary CTA; Bag · wipe 1 / POWER · wipe 2 chips. KEY TIMED vs depleted owns the clear banner. Welcome Back notes AFK assist when the party fought. Mastery chip on GEAR + party HUD; Arms Execute + Ret Seal stay on kit chips.',
        'Hollow Grove uses canopy arenas (not cave crawl) with grove-only silhouettes. Cast wind-up on more signature spells. KEEP lists God Hand mastery progress. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.89',
      bullets: <String>[
        'TODAY can say Done for today when Vault · Daily · KEY dial are settled (Spire/Boards optional). Header names tonight’s hunt; week ALMOST can own the night. Will points at CODEX.',
        'Shop shows worn compare on UPGRADE. Wipe: Gauntlet/Rift dial tips; timing footnote only with advice. Leave warns FARM loop loss. PUSH boss → ZONE DONE. Ability chips clearer (Guard/Block/Slice/LBomb).',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). TODAY still owns Gauntlet / Ranked GR / KEY hunts. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.88',
      bullets: <String>[
        'TODAY: KEY detail shows affixes + par; Shop / Month ALMOST no longer steal KEY or Spire nights. Gauntlet keeps a PB push after F100. Rebuild bag shows kit-pressure progress. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'Dungeon: FARM/PUSH use loop/climb marks; mid-floor jump asks first (KEY timer note). Ability long-press opens the tip on phone. Floor clear lists loot names, not only gold.',
        'KEY tab uses Keystone / Spire / Rift / GR / Boards sections. Instant melts can still tip DEF. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.87',
      bullets: <String>[
        'TODAY buttons match the hunt: vault halfway / week / month KEY cliffs open ENTER KEY (not bare ENTER DUNGEON). Month ALMOST claims only when READY.',
        'Wipe panel can OPEN GOLD / BAG / Shop when the tip names that fix. Equip-bag chase says BAG.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.86',
      bullets: <String>[
        'GEAR and dungeon dolls match: undertunic follows the character (not boxy limbs), and helms sit on the head instead of a full-canvas icon.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.85',
      bullets: <String>[
        'Menus say GEAR not PARTY, Craft not Forge, and Shop never tap-sells. Guides dropped LOADOUTS ghosts. Wipe and Welcome Back point at the live tabs.',
        'KEY +0 is a dial, not a bug. Gauntlet HUD says there is no FARM loop. KEY tab splits Keystone / Gauntlet / Rift farm / Greater prestige.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.84',
      bullets: <String>[
        'Sound: real combat/UI SFX (Kenney CC0) plus soft hub/dungeon ambience. MORE → SETTINGS has Mute, SFX, and Ambience volume. Each combat clip (weapon / spell / crit / kill) waits ~3s before it can play again.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault). Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.83',
      bullets: <String>[
        'Hub and dungeon chrome: Shop no longer goes dark; TODAY quest claim is one CLAIM QUESTS tap; MORE INFO is Guide / Codex / Trophies so lists don’t overlap.',
        'POWER third tab is Essence (was Forever) — lasting sanctuary tracks and Beast. Gold · Shop · Relics · Craft · Essence.',
        'POWER Gold and Essence use dense upgrade rows. Relics and Craft are their own tabs (was under Gold KEEP / APEX). Craft is goal-first: party goals → recipe → CRAFT; materials bag stays collapsed.',
        'Fight loot pops one short word (Mace, Chest) instead of stacked names. Gear waiting is the GEAR badge (and one line). Zoom chip reads NEAR / MID / FAR.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault) — rings only say HERE or NEXT. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
      ],
    ),
    ChangelogRelease(
      version: '1.12.82',
      bullets: <String>[
        'POWER tabs are everyday words: Gold · Shop · Forever (same names the whole game). Gold is one scroll; Shop is flasks and gear; Forever is lasting upgrades.',
        'Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.81',
      bullets: <String>[
        'POWER is one tab row: FORGE · MARKET · CAMP. Forge is one scroll (gold, then KEEP, then APEX) — no ACCOUNT/RUN boxes or GOLD/KEEP/APEX second tabs.',
        'Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.80',
      bullets: <String>[
        'Hub PATH is always the scrollable map — tap a zone ring to pick; no Other areas card in front.',
        'Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.79',
      bullets: <String>[
        'Flat menus: bottom tabs are GEAR · POWER · QUESTS · MORE (KEY appears when jargon unlocks). POWER uses Forge | Market | Camp segments (Shop in Market, Beast in Camp). MORE is INFO / Settings / Credits only. Dungeon bar is GEAR · POWER · QUESTS · LEAVE; MORE and KEY open from the floor HUD gear.',
        'Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.78',
      bullets: <String>[
        'First-hour calm: Too weak waits for a real stumble; bag upgrades say open GEAR · EQUIP (toast when 8+ pile up on Next). Wipe tips say POWER not FORGE. Spend-% hides until you can afford a buy. GUIDE titled GUIDES with early topics only; hub Boss on F#; leave skips double confirm after wipe.',
        'Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.77',
      bullets: <String>[
        'First hour: TODAY ignores vault/quest claims until the first boss so Grow the party stays primary. Fist reads Tap the fight (not God Hand). POWER tabs drop the duplicate GOLD tag.',
        'Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.76',
      bullets: <String>[
        'First-hour honesty: vault claim says Permanent (matches the hub bar, not +e). POWER gold page hides spend-% noise at 0 gold and drops Ascend jargon until later.',
        'Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.75',
      bullets: <String>[
        'First-hour POWER: only Gold upgrades + Buy supplies (no Permanent / KEEP / APEX until Ascend). Forge gold page uses short copy — tap BEST when unsure.',
        'Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.74',
      bullets: <String>[
        'First hour clearer: Discord wait until the TODAY tip is done; TODAY progress says Boss 0/1 (not Ascend); POWERUPS ads hide until first boss; zone card says Other areas. Dungeon: Too weak → POWER (not FORGE), plain door/room lines, Leave dialog drops FARM jargon.',
        'Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.73',
      bullets: <String>[
        'Endgame hub: TODAY skips Meet-kit backlog when the party is max level so Gauntlet / KEY / Ranked GR / vault stay the chase. META → KEY adds ENTER GAUNTLET; Play ranks read KEY / GAUNTLET / GR BOARD. Week goal shows Done · best F# when past the target. Dungeon top bar no longer overflows on phone.',
        'Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.72',
      bullets: <String>[
        'First-hour plain English: hub hides AL jargon, shows Income ▸, one compact zone card, OPEN PARTY chase, and quieter bottom badges until TODAY owns the step. PARTY/dungeon roles read Shield / Healer / Damage instead of PROT / DISC / FIRE.',
        'Dungeon early chrome: Repeat / Next mode chips with after-clear hint; fist reads Tap the fight; DPS meter and zoom/BAL chips stay hidden. POWER shows Gold vs Permanent buckets with plain tab names (Gold upgrades / Buy supplies).',
        'Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.71',
      bullets: <String>[
        'Dungeon chrome: party kit stays folded until you tap a hero; bottom nav is LEAVE (not HUB) and only badges bag upgrades mid-fight. Mode chips stay FARM / PUSH (LOOP/CLIMB tips). Hub gold rates fold behind a tap so TODAY sits higher. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.70',
      bullets: <String>[
        'Endgame feel: hub KEY DIAL button (shows +N); quieter chrome on Spire/KEY nights; KEY habit no longer waits on unpaid Daily; Will/week ALMOST yield to the ladder. Ashen Crown returns the ticket if you wipe or leave before a clear. Ranked GR Play board copy stays honest until Console ID is set. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.69',
      bullets: <String>[
        'Loot stays in BAG after floor clears — no auto-equip mid-fight or on stairs. PARTY badge still counts upgrades; equip with AUTO EQUIP when you want. Hub TODAY can suggest Ascend / Meet / Equip, but ENTER DUNGEON stays available so you are never forced. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.68',
      bullets: <String>[
        'Menu consolidation: POWER drops INCOME — hub gold/min and Gold Find live on CAMP only (FORGE / MARKET / CAMP / SHOP). MARKET is buy-only with a BAG link; sell and CLEAN stay in PARTY → BAG.',
        'Endgame META opens on KEY first when every active hero is Lv100; META badge nudges KEY dial below cap. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.66',
      bullets: <String>[
        'Clear HOLD chip pauses stairs walk ~8s; BM/Unholy/Demo show companion line; DK RUNIC as RRRRRR pips. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'Hub: hide DAILY done row; dim g/min on endgame chase. KEY Soft/Hard/Brutal chips; BAG one EQUIP CTA; SETTINGS sell vs scrap + RESET in DANGER. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.65',
      bullets: <String>[
        'Feel polish: God Hand only via fist / long-press (map idle taps safe); loot vacuum names drops; zoom chip in dungeon; party HUD stays bright in fight and lifts on stairs. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'META KEY vault Today vs Season; FORGE KEEP Ascend + God Hand Mastery; MARKET bag-full toast; GEAR shield/flask/min iLvl; auto-sell preview. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.64',
      bullets: <String>[
        'Dungeon HUD: compact top shows zone + floor + KEY timer; God Hand ring uses real CD; LOOP/CLIMB labels; floor-hop confirms mid-fight; Execute/Living Bomb gates on chips; kit priority not A–Z. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'Forge BEST shorter + toast when track moves; CLAIM QUESTS synced; Trap Mastery / DK / Fire chip labels clearer. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.63',
      bullets: <String>[
        'Hub TODAY: week goals can CLAIM WEEK; equip chase names the bag item; PATH farms the open road; Gauntlet leads Greater when that is the hunt; vault/Ascend no longer double-shout. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'Phone hub: TODAY wraps long titles and shows READY why; map HERE syncs with KEY enter; META → KEY stays visible; endgame buttons carry icons; month/week progress stays on the card. Dungeon: pin target, stairs hint, chamber dots, ability long-press, PARTY pause toast. Zones: ember/storm wash + landmarks. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),

    ChangelogRelease(
      version: '1.12.62',
      bullets: <String>[
        'Feel audit pass: hub week affix + POWERUPS under ENTER, tap map to pin target mid-fight, floor jump list, clearer wipe tips, kit HUD labels, zone packs less copy-paste. Ascend still Rebuild your bag; AL 20 BLESSING still has optional REBORN. TODAY still owns Gauntlet / Ranked GR / KEY hunts.',
        'Guides/tips honesty (no sell-junk / loadouts ghosts). MARKET upgrade badges, FORGE STA wording, KEY affix risk words. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.61',
      bullets: <String>[
        'Hub feel: TODAY endgame hunts (Gauntlet / Rift / Ranked GR / Ashen / KEY) drive the big button; READY shows why; Ashen has confirm + PRACTICE; tickets stop after the paid weekly clear. Ascend still Rebuild your bag until you loot; AL 20 BLESSING still has optional REBORN.',
        'Guides honesty + MARKET tap-sell stash hidden (BAG CLEAN / SETTINGS auto-sell). Dungeon: zone/floor/KEY in compact top, FARM/PUSH tips, God Hand CD seconds, kit chips open, GO stairs on top.',
        'Hell packs less King-like; Stormwake elites less bat-heavy. Shadow keeps priest art. Eviscerate shows in HUD. PATH still Sandy through Mothveil (Tidehold, Ashen Vault, Hollow Grove, Stormwake, Rimeglass, Blightfen, Brassvault).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.60',
      bullets: <String>[
        'Ascend is prestige again: your party stays (levels, open zones, Apex, Blessing) but gold, forge, bag drops, market, and floors reset. TODAY says Rebuild your bag — not ENTER KEY — until you loot real gear. AL 20 BLESSING has optional REBORN (same wipe, no extra Blessing).',
        'KEY / Gauntlet / Ranked GR still unlock when every active hero is Lv100. PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.59',
      bullets: <String>[
        'Was briefly claim-only (kept gold/gear/floors); 1.12.60 restored prestige '
            'Ascend bag wipe — keep levels/zones/Apex, rebuild the bag. (superseded)',
        'KEY / Gauntlet / Ranked GR still unlock when every active hero is Lv100. PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.58',
      bullets: <String>[
        'Combat XP: harder kills (enemy above your hero level) pay more XP; heroes behind the party catch up faster. Push deeper floors to level quicker.',
        'KEY / Gauntlet / Ranked GR still unlock when every active hero is Lv100. PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.57',
      bullets: <String>[
        'Ascend Blessing packs are stronger: each Ascend keeps +5 ATK · +20 DEF · +60 STA · +8% gold (was +2/+8/+24/+3%). Existing Blessing stacks use the new rates. KEY / Gauntlet / Ranked GR still unlock when every active hero is Lv100.',
        'First Ascend on a new save is optional - TODAY leads Daily / farming after the first boss; Ascend stays on the hub as a side button.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.56',
      bullets: <String>[
        'AL 20 TODAY: after KEY at dial cap, chase Gauntlet -> Ranked GR -> Rift -> Ashen Crown (ticket week) before Daily - one hunt, not a meta shuffle. Endgame unlock is party Lv100 (not AL alone).',
        'Endgame fallback is a single Time KEY / push GR line - no multi-stat dump on the hub card.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.55',
      bullets: <String>[
        'Endgame honesty: Tiny only shrinks the fight party (not your saved roster). Ticket World Boss no longer soft-clears on AFK — use PRACTICE to learn the fight.',
        'Blessing Constellation points are earned (AL 20 starter + boss/trial), not double-dipped from Blessing stacks. Crit / gold / block / loot / KEY par / boss ATK nodes actually apply.',
        'Month pass tracks Ranked GR progress this month; Craft Trial resets each month; TODAY only CLAIM MONTH when ready; mirror month picks the featured zone when unlocked.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.54',
      bullets: <String>[
        'Endgame pack: month season pass, extended QUESTS bounty (to 25k kills), Tiny challenge, Party Power score, Ashen Crown world boss, Blessing Constellation (AL 20), Craft Trial, God Hand mastery, and Full Bench roster exhibition.',
        'Mirror weeks reuse season affix + layout seed on existing zones — no separate mode. KEY / Gauntlet / farm Rifts / Ranked GR still unlock when every active hero is Lv100.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.53',
      bullets: <String>[
        'Hero level cap is 100 — combat XP only (no gold Train). KEY, Gauntlet, farm Rifts, and Ranked GR unlock when every active hero is Lv100.',
        'AL 20 stays the Ascension cap (kits / Blessing). Endgame content is no longer gated on AL alone.',
        'PATH unlocks by party mean level in even steps (Sandy from Lv1 … Mothveil at Lv100), or by clearing the previous zone — still Sandy through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.52',
      bullets: <String>[
        'Ranked GR at party Lv100: harder timed kill ladder, no mid-run gear, big clear payouts — KEY/Gauntlet on META → KEY · BOARDS (Play Games); GR board when Console ID is set.',
        'Farm Rifts stay loot-friendly and unranked; hub shows both Farm Rift and Ranked GR.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.51',
      bullets: <String>[
        'Endgame: KEY and Gauntlet unlock when the active party is all Lv100 — mid-game chases Ascend, zones, Daily, and vault clears. AL 20 is the Ascend cap.',
        'Rifts at party Lv100: timed kill challenges with escalating tiers, essence/gold payouts, and hub + META → KEY entry.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.50',
      bullets: <String>[
        'Gauntlet unlocks at party Lv100 — endgame climb, not mid-progress. AL 20 remains Ascend cap.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.49',
      bullets: <String>[
        'AL 20 is now the Ascension cap — endgame lives here (KEY +20, Gauntlet, vault, boards). Hub and Forge say MAX at AL 20.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.48',
      bullets: <String>[
        'Season boards live under META → KEY (Timed KEY + Gauntlet). SETTINGS keeps Play Games sign-in and cloud backup.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.47',
      bullets: <String>[
        'Economy tune: stacked gold-find soft-caps near AL 20 so KEY runs stay rich without infinite wallet gold.',
        'FORGE gold costs scale with Ascension Level — late runs spend gold on upgrades, not just MARKET.',
        'Daily vault pays a bit more essence at high KEY; hub AFK essence ticks slightly faster.',
        'MARKET paid refresh costs a little more at high AL (still one floor or two, not a tax).',
        'MARKET gap listings re-roll for UPGRADE or show GAP FILL; bag hint when backups fill the stash.',
        'Auto Equip swaps 1H + off-hand without leaving an empty weapon slot.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.46',
      bullets: <String>[
        'Play installs: cold start blocks until you update when Google Play has a newer build.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.45',
      bullets: <String>[
        'Title screen: first launch shows one Start button; restore a clipboard save from the title.',
        'Name your party on New Game (blocked swears, slurs, and political slogans).',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.43',
      bullets: <String>[
        'Hub welcome: thank-you message with JOIN DISCORD (once per save).',
        'CLEAN BAG now sells/scraps everything matching your auto-sell filters — no silent keeps.',
        'TODAY chases MARKET when an affordable listing beats your gear; BAG equip wins first.',
        'Wipe advice points at POWER → MARKET when listings fix the same gap as FORGE.',
        'MARKET listings refresh when you reach the hub; UPGRADE badge only when you can afford it.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.42',
      bullets: <String>[
        'Combat pass: tanks can DODGE / PARRY / BLOCK melee — mastery block trims blocked hits.',
        'Casters roll Spell Power; melee kits use Physical Attack — spells and swings read separately on the sheet.',
        'Spec mastery hooks (Deep Healing, Ignite-style fire, tank block value, and more) shape kit identity in fights.',
        'Spirit regen slows in combat after you take damage; CC roots shorten when spammed on the same pack.',
        'Loot uses zone drop tables; gear can roll Mastery as a secondary stat.',
        'POWER → MARKET gear listings: browse slot filters when drops miss your upgrade (AH-style, run-only; refreshes every 6h).',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.41',
      bullets: <String>[
        'All 15 dungeons use owned custom floor/wall/prop art — each zone has its own palette (Hell bloodstone vs Ember forge, Sandy sand, Tide silt, and more).',
        'UI architecture pass: one primary brown per screen (BAG, CAMP, SETTINGS); scoped labels on SETTINGS/APEX/META.',
        'Gear rarity + tooltip stats + combat HUD bars use shared GameTheme tokens — fewer stray hex colors.',
        'Hub cards use hubPanel; GEAR/META menus use body text instead of pixel glitter on labels.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.40',
      bullets: <String>[
        'UI theme audit: POWER tabs and FORGE sections show RUN / ACCOUNT scope chips.',
        'Hub ALMOST claims use one brown CTA; META → KEY is a text link under TODAY.',
        'Hub banners use hubPanel (not menu sheet boxes); bag colors and tooltips use GameTheme tokens.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.39',
      bullets: <String>[
        'BAG → FILTERS jumps to META → SETTINGS bag cleanup (auto-sell / disassemble).',
        'Menu buttons and +/- steppers use the same Kenney chrome — fewer stray Material buttons.',
        'POWER INCOME section headers show ACCOUNT scope chips (RUN / TODAY / ACCOUNT pattern).',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.38',
      bullets: <String>[
        'Hub READY: one big button for TODAY (claim or enter) — ENTER drops to grey when a claim is ready.',
        'KEY / vault live in META → KEY; hub shows META → KEY instead of a second KEY panel.',
        'META claim hints only on JOBS (and What\'s New on GUIDE) — no stale yellow row on CODEX/KEY.',
        'CODEX layout fixed on phone (no overflow stripe). SETTINGS tab renamed; hub gear opens the same META screen.',
        'POWER copy labels RUN vs ACCOUNT; hub header shows AL instead of Ascend.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault, Hollow Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.37',
      bullets: <String>[
        'Two wipes on the same floor: dungeon names God Hand as a steer + smash nudge (ring highlights when ready).',
        'Ashen Vault, Hollow Grove, and Stormwake layouts read more distinct — lava choke, root fences, trap corridors.',
        'Hub TODAY stays one primary CTA when READY; wipe help lands sooner when the fight proves it.',
        'Optional SETTINGS session log (local only) for chase, wipes, and God Hand taps.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.36',
      bullets: <String>[
        'Hub TODAY stays one primary CTA when READY — KEY/vault crumbs and extra claim rows hide so ENTER / CLAIM owns the strip.',
        'Dungeon wipe help lands sooner when the fight proves it: bag upgrades, “floor too far”, and early melts on wipe 1; FORGE ATK/DEF/STA after two wipes on the same floor (was three).',
        'Dead chrome cleanup: item tooltips no longer tease Sell/Scrap; guides call LOADOUTS hidden presets.',
        'Optional SETTINGS session log (local only) — chase kind, wipes, God Hand taps for your own play notes.',
        'Zone identity pass on Sunken Tidehold, Brassvault Deep, and Mothveil Hollow — wet chokes, treasure vaults, silk-trap corridors.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Stormwake, Rimeglass, Blightfen, Brassvault, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.35',
      bullets: <String>[
        'SETTINGS: text presets S/M/L/XL (wider slider), dungeon zoom Close / Normal / Wide, haptics on/off, keep screen on in dungeon, and RESET DISPLAY DEFAULTS — phone comfort without changing OS resolution.',
        'GOLD → FORGE tracks still have ×1 / 5% / 25% / 50% / 100% spend and SPEND ALL · EVEN.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.34',
      bullets: <String>[
        'GOLD → FORGE tracks: pick ×1 / 5% / 25% / 50% / 100% of wallet gold when buying ATK / DEF / STA / MOVE / HASTE / CRIT, or SPEND ALL · EVEN to split gold round-robin across every track.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.33',
      bullets: <String>[
        'Spells look like the spell: Fireball flames, Frost shards, Lightning zigzags, Holy crosses, Shadow coils, nature drips, rain for Frost Rain, Hurricane, and Healing Rain, and Consecration/Bladestorm ground that matches the kit — not a generic colored ring.',
        'Combat reads cleaner on phone: fewer hit/crit numbers (crits still pop), no cleave spam, and chamber doors shout OPEN once — not a stuck stack of labels.',
        'Dungeon pathing is lighter on phone: faster soft-lock unlocks, less frame hitching on big packs and busy bolt fights.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.32',
      bullets: <String>[
        'POWER → SHOP no longer sells Loadout Folio — LOADOUTS stays hidden. Extra slots you already bought still sit on the save.',
        'Safer title screen: sitting there will not overwrite a real save with a blank one if boot hiccups.',
        'Party fights feel less robotic: soft run-up and turn, idle breathe, Fire kites farther, Arcane sidesteps, and low-HP DPS limp toward the healer. Combat barks sit in small bubbles.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.30',
      bullets: <String>[
        'Dense-pack fairness (big pulls): Arms Sweeping / Bladestorm and Combat Flurry / Spree are trimmed; caster spell tax and soft casters (Balance, Shadow, Ele, Arcane, Aff/Destro, Frost) are lifted so AoE share sits closer.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.29',
      bullets: <String>[
        'Combat Rogue pack damage was stomping peers — Blade Flurry cleave, Killing Spree haste/hits, and execute whites are trimmed so AoE sits with other DPS.',
        'Caster kits were paying a heavy spell tax, and Arms / Ret / Frost DK / Balance sat soft — passives and key hits are lifted so the field feels closer without anyone going HIGH.',
        'Three wipes on the same floor: the dungeon names a real fix when the fight proves it — equip bag upgrades, drop a floor, or FORGE ATK / DEF / STA after two same-floor wipes (high-confidence tips on wipe 1). PUSH retreats keep that streak (clearing a lower floor does not erase it). No guessed tips.',
        'BAG/GEAR dropped SELL JUNK, SCRAP, GEAR Sell, and LOADOUTS. CLEAN BAG + FILTERS + MARKET still clear junk.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.28',
      bullets: <String>[
        'Healers open a floor with mana, and Spirit actually refills it — Disc can heal on the pull instead of waiting half the fight.',
        'Hub gold/min at the keep is a real overnight trickle (enough to buy forge), not a 2g/min joke next to a dungeon run.',
        'KEY gold now tracks the harder packs. KEY +10 shows gold ×5.5 next to the +20 iLvl jump — not a gold tax.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.27',
      bullets: <String>[
        'Hub POWERUPS: watch an optional ad for 3 hours of double gold and +25% attack. Watch again to add another 3 hours (up to 24h). Ads never interrupt a fight.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.26',
      bullets: <String>[
        'Play installs can see a hub notice when a newer Idle Party is ready on Google Play (sideload APKs stay quiet). SETTINGS has GET UPDATE when that notice is up.',
        'Warrior, Paladin, and Shaman can wear shields — Protection Paladin (and Resto/Ele Shaman) no longer get stuck on a two-hander that blocked the off-hand.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.25',
      bullets: <String>[
        'Companions read as yours: bigger pet sprites, ally rings, cyan pet hits. MERGE RESULT shows the SCORE jump. Charms always drop with a real on-item effect.',
        'KEEP relics spell the next tier (and CAMP lists what you already own). TODAY names the essence on Will, Gauntlet, and the week goal.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.23',
      bullets: <String>[
        'Healer drops lean Mp5 and Crit — Haste was sitting unused (heals do not haste). Rogue-family Auto Equip stops chasing Crit once you are near the 75% cap.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.22',
      bullets: <String>[
        'ESSENCE → BLESSING prestige buys: Apothecary Writ, Junk Magnifier, and Away Ledger — permanent QoL that survives Ascend. (Loadout Folio delisted; LOADOUTS presets removed.)',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.21',
      bullets: <String>[
        "Goblin's Hideout: stolen-stash chests (richer pouches + Stolen Coin) wake Stash Guard / Loot Snatcher ambushes — more alcoves, choke dens, and a distinct raider pack.",
        'Hideout identity polish: dirt floors, boarded door rims, spider/crab/ghost mid-pack (not King twins). Codex slingers match combat bats.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.20',
      bullets: <String>[
        'Apex target meter resets when you change craft goal or locked mat — no free carry into the next shortage.',
        'Safer Continue: corrupt v2 tries legacy v1 before wipe. Soft enemy save parse. META SET closes cleanly (incl. DEV Gauntlet).',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.19',
      bullets: <String>[
        'Floor clear: when the last enemy dies, loot banks instantly and the party walks straight to the stairs — no more idle shuffle waiting for vacuum.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.18',
      bullets: <String>[
        'Apex is the forever gear. Heirloom soulbind (fragments / bind / refine) is retired — FORGE → APEX is the keep path.',
        'Older saves still keep a bound heirloom’s party bonus. New runs do not earn soulbind fragments.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.17',
      bullets: <String>[
        'FORGE → APEX: one station — party craft goals, target material meter, vault cards, and Auto Equip All.',
        'Boss clears now build a guaranteed mat toward your craft goal (PUSH fills the meter faster than FARM). Craft tries to equip on the matching hero automatically.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.16',
      bullets: <String>[
        'POWER → INCOME: Hub and Run gold/min, gold % multipliers, and Gold Find as your keep generator — one tab for the incremental loop.',
        'Gold Find: buy one level or up to five at once when you can afford them; affordable upgrades glow on INCOME and CAMP.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.15',
      bullets: <String>[
        'Dungeon gold/min is real loot from the last couple of minutes — Hub and Run sit on the floor HUD and POWER → FORGE GOLD.',
        'Gold Find and Blessing preview +g/min on both rates. ATK / HASTE / MOVE say faster clears (and last floor time) instead of fake gold.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.14',
      bullets: <String>[
        'The keep pays gold while you sit there — hub gold/min is on the header, and it ticks live (same rate as sanctuary AFK).',
        'POWER → CAMP shows that rate plus AL / CAMP / Blessing gold %. Gold Find preview is +g/min, and buying it bumps the keep rate immediately.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.13',
      bullets: <String>[
        'Crits thump in your hand, and LEVEL UP stays on screen instead of hiding behind damage numbers.',
        'Kills pop on the map. Gold, XP, and gear names stay bigger than damage ticks so pickups read on a phone.',
        'Clearing a chamber shouts OPEN on the door so the next pack is obvious.',
        'When the pack is down, stairs shout GO so the next floor is obvious.',
        'On a phone the party strip shows level and XP, and the dungeon HUD shows gold ticking up.',
        'Kit chips flash when a dump fires. Flasks shout FLASK, and loot streaks into the party.',
        'Tapping God Hand slams when it fires — waiting on cooldown stays quiet.',
        'Floor clear holds a beat in bigger type so gold and a level-up are readable on a phone. Boss kills shout BOSS DOWN.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.12',
      bullets: <String>[
        'Armor now cuts a percent of each hit — more DEF always helps, but nothing is immortal (packs included).',
        'Agility is the damage stat for rogues, hunters, cats, and Enhancement (Strength still rules plate).',
        'Caster gear: Intellect and Spell Power both feed damage the same way; Intellect still adds crit.',
        'Drops, starters, and Apex spend power on those same stats — no leftover Attack Power dump.',
        'Each class wears one armor: plate, mail, leather, or cloth — a Paladin will not put on leather just because the stats look bigger.',
        'Weapons are the same kind of hard gate: a Paladin will not take a dagger, a Priest will not take a sword, and Paladin / DK / Shaman / Druid leave the ranged slot empty.',
        'Balance Druid Moonkin Form thickens the hide, and Barkskin is ready before the floor gets nasty.',
        'Fury Warrior Rampage dumps mid-fight, Recklessness is an all-in damage window, and Death Wish hits harder — not a haste snack.',
        'Every kit now shows its signature dump and panic button on a typical floor — Templar'
            's Verdict, Trueshot, Ice Block, Shield Wall, and the rest no longer wait until 15.',
        'POWER → FORGE gold buys match each other again: DEF is a real armor chunk, STA is HP, and CRIT steps with HASTE. CAMP Life Well HP matches War Altar ATK. KEEP relics, Blessing, and Ascend flats use the same ATK / armor / HP split.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.11',
      bullets: <String>[
        'Lighter install and snappier hub: less art baggage, and the map only redraws what moved.',
        'One bottom bar in hub and dungeon — GEAR · GOLD · SHOP · ESSENCE · MORE keep the same tab when you enter or leave a floor.',
        'Every zone has its own boss and trash look (plus pets stop borrowing enemy sprites).',
        'Long AFK returns without freezing the phone; bag cleanup and craft mat toasts stay honest.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.10',
      bullets: <String>[
        'First hour talks plain English: intro, New Game (Shield / Healer / Damage), and TODAY skip kit names until you beat a boss. No other RPG required.',
        'Guides BASICS / PARTY and first tips explain the loop: party fights on its own, tap ENTER DUNGEON, tap the map to help.',
        'Menus tell you when to look: PARTY / POWER / META show a number when gear, gold or claims are waiting, and PARTY has a one-tap EQUIP 3.',
        'Calmer menus early — MERGE, ROSTER, ESSENCE TRACKS, KEY, PETS, and CODEX appear when they unlock instead of on day one. (Named gear loadout presets were removed — use BAG + CLEAN BAG.)',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.9',
      bullets: <String>[
        'Optional Play Games in MORE: seasonal Timed KEY + Gauntlet boards and cloud save (sign-in; clipboard backup still works).',
        'Protection / Discipline / Fire / Combat kits now share the same cast engine as every other spec (same feel, cleaner wiring).',
        'Tidehold / Ashen Vault / Hollow Grove read clearer apart from Crystal / Hell / Fen (wash, floors, props, trash sprites).',
        'Hub TODAY shows KEY · Vault · Week crumbs under the chase so you always see today’s meta on a phone.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.8',
      bullets: <String>[
        'Combat Rogue hits harder so the kit sits with other melee.',
        'Holy Priest Guardian Spirit is a real emergency save; Resto Lifebloom is a HoT again.',
        'Local season weeks named for late summer (Moth Dust / Brass Tempo) + KEY week-goal card.',
        'Tide / Ember / Grove layout kits lean harder into water alcoves, lava chokes, and root choke rooms.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.7',
      bullets: <String>[
        'Kit fantasy pass: Blood Bone Shield, Guardian Lacerate, Fury Enraged Regeneration, Unholy Gargoyle actually summons, Subtlety Preparation resets CDs.',
        'Pack tools: rain and fan attacks aim at your focus pack.',
        'Healers unchanged — party heals already cover their fantasy.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.6',
      bullets: <String>[
        'Kit AoE gaps filled: Affliction Seed of Corruption, Assassination/Subtlety Fan of Knives, Shadow Mind Sear, Feral Swipe, Holy Paladin Consecration.',
        'Healers still clear packs via party heals (CoH / Holy Nova / Healing Rain / Wild Growth) — damage AoE was the missing feel on ST-heavy DPS.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.5',
      bullets: <String>[
        'VFX: Lite keeps ground discs (Consecration / Bladestorm) and auras — only Full shows floaters/bursts; Minimal still reduces motion.',
        'Signature kits (Execute, TV, Pyroblast, Chaos Bolt, Tranquility, …) get explicit cast tints / discs so fantasy reads clearer.',
        'Melee trails read thicker on Full; Lite/Minimal use a short bright slash nub.',
        'Settings + Guides name Full / Lite / Minimal honestly.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.4',
      bullets: <String>[
        'PATH map: endgame road (Rimeglass → Blightfen → Brassvault → Mothveil) painted as continuous terrain — not glued color bands.',
        'Hub path markers: clearer HERE / OPEN / CLEAR / LOCKED labels, bigger tap targets, lifetime gold as 1.2M / 750k.',
        'Zone caption shows boss + flavor when unlocked; locked still shows have/need lifetime gold.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.3',
      bullets: <String>[
        'PATH: Mothveil Hollow — new end zone after Brassvault (The Pale Monarch).',
        'Moth-silk identity: lilac dust wash, veil mites, Pale Monarch (not a Brassvault twin).',
        'PATH map extended with a painted moth-dust strip + 15th ring under the vault.',
        'Mothveil leans silk chokes; Brassvault keeps cog treasure alcoves.',
        'PATH still runs Sandy Caverns through Mothveil Hollow (Brassvault, Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.2',
      bullets: <String>[
        'Holy Paladin: Beacon marks an ally so your heals peel onto them. Holy Shock heals when someone is hurt, or smites when the party is topped. Divine Favor is a heal window — not haste.',
        'Marksmanship: Volley rains arrows on the pack (not a Scatter root). Aimed Shot still punches the focus.',
        'PATH still runs Sandy Caverns through Brassvault Deep (Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.1',
      bullets: <String>[
        'After the first hour, TODAY chases KEY +1 for better iLvl loot (not Daily). Higher keys raise item level honestly — KEY +10 is a real jump vs the same floor without a key.',
        'GEAR: plate tanks show more ARMOR than leather DPS. Agility is a small dodge crumb — it no longer turns Combat Rogue into the party’s armor king.',
        'Kits: Arms Sweeping Strikes is a cleave window on your swings (HUD shows SWEEP) — not a one-shot nova. Prot Paladin Holy Shield is a block window while you tank; Divine Protection stays the panic bubble.',
        'Arms, Beast Mastery, and Unholy sit closer to other DPS — Sweep, pet, and ghoul still look the same; they just hit a bit less.',
        'PATH still runs Sandy Caverns through Brassvault Deep (Blightfen, Rimeglass, Stormwake, Grove, Tidehold, Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.12.0',
      bullets: <String>[
        'PATH: Brassvault Deep — new end zone after Blightfen (The Mainspring).',
        'Clockwork identity: brass wash, cog mites, golem mainspring (not a Blightfen twin).',
        'PATH map extended with a painted brass-vault strip + 14th ring under the mire.',
        'Brassvault leans treasure alcoves of cogs; Blightfen keeps choke water.',
        'Blightfen Mire still on the road after Rimeglass (Fen Hydra).',
        'PATH still runs Sandy Caverns through Brassvault (Tidehold, Ashen Vault, Grove, Stormwake, Rimeglass, Blightfen on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.11.5',
      bullets: <String>[
        'PATH: Rimeglass Rift — new end zone after Stormwake (Rime Colossus).',
        'Quiet ice identity: cyan wash, rime mites, frost golem boss (not Stormwake twin).',
        'PATH map extended with a painted Rimeglass ice strip + 12th ring under Stormwake.',
        'Floors use a Blueprint → placement plan: room beats, landmark props, and chest sockets (not just scatter clutter).',
        'Room chests drop gold/gear pickups on elite/treasure beats — same AFK vacuum as kill loot.',
        'Rimeglass leans quiet treasure alcoves; Stormwake leans choke corridors.',
        'TODAY first hour: grow the party in Sandy — Daily/vault wait until a boss. ALMOST zone/Will still beats Daily grind; offline Meet opens PARTY; KEY tips wait for mid progress.',
        'First tips: TODAY + ENTER, then FARM/PUSH and God Hand in the dungeon. Menu tips wait until you have cleared a floor.',
        'Cold start: a short skippable story intro (the keep, your will) plays before CONTINUE / NEW GAME.',
        'Offline welcome can lead with party levels when the roster grew while you were away.',
        'Kits: Fury Recklessness is an all-in damage window (not a panic wall); Bloodthirst returns rage. Frost DK Hungering Cold freezes the pack — Frost Strike shatters rooted foes. Fire HUD shows STREAK when Pyroblast is ready.',
        'Ascend AL1 teasers include Holy Paladin (AL1 or 25e shop) — same as the live unlock.',
        'PATH still runs Sandy Caverns through Rimeglass Rift (Tidehold, Ashen Vault, Grove, Stormwake on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.11.4',
      bullets: <String>[
        'Stormwake: unique Storm Tyrant boss + gale mite sprites (not ghost/bat twins).',
        'PATH markers retuned for the 11-zone map (Stormwake at the bottom chasm).',
        'Kit VFX: Survival traps/shots, Holy Priest CoH/Nova/Hymn, Disc Flash/PS/PI read clearer.',
        'POWER → FORGE: all run bonuses scroll on phone; forge HP is STA (Stamina), same as gear.',
        'Gear readability: Primary vs Secondary on tooltips; new drops lean (no Move spam, ≤2 secondaries).',
        'Gear power tuned: caster Int/SP ROI matches melee; full rare sets matter in combat without stomping.',
        'Gear budget: iLvl→stats power only — UPGRADE/Auto Equip ignore affinity/armor/set ghost score; BEST matches real upgrades; 1H+off-hand can beat a lonely 2H.',
        'TODAY chase: hub and offline Up next share one ChaseContract (claim → READY → ALMOST → grind).',
        'Offline welcome: one lead line, up to 3 highlights, then the same Up next chase as hub TODAY.',
        'Meet kits: TODAY/Ascend teasers include fantasy + a Watch… combat hook for each AL ladder unlock.',
        'Daily vault early: simple clear-and-claim copy; KEY jargon waits until mid progress (AL2+ / deeper zones).',
        'God Hand: steer-toy first (tap to pull + smash); Forge KEEP styles/CD stay soft power knobs.',
        'Auto Equip: will not replace worn gear with clearly lower iLvl for tiny affinity bumps.',
        'Gear systems: Apex hard-lock, merge keeps primary set only, unstick honors FILTERS.',
        'PATH still runs Sandy Caverns through Stormwake Hollow (Tidehold, Ashen Vault, Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.11.3',
      bullets: <String>[
        'PATH: Stormwake Hollow — new end zone after Hollow Grove (Storm Tyrant).',
        'Unique Tide / Ember / Grove combat backdrops; lighter washes so the art reads.',
        'POWER clearer: Keep (AL / Bless / essence) vs this-run forge on the POWER header.',
        'Kit VFX polish: Subtlety shadow, Discipline holy shields, Balance Hurricane/Starfall discs.',
        'PATH still runs Sandy Caverns through Stormwake Hollow (Tidehold, Ashen Vault, Grove on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.11.2',
      bullets: <String>[
        'Meet new kits: Ascend/unlock queues a TODAY READY card + toast; open PARTY to field them. Specs tint distinctly (Shadow reads void).',
        'TODAY / Ascend name the next kit unlocks (AL1–6 ladder + Gauntlet) — party power chase is honest.',
        'Kit honesty: Feign drops aggro, Disengage kites, Circle of Healing splashes, Riptide/Renew HoT ticks, DK diseases on Boil/Howling.',
        'Tide / Ember / Grove read more distinct in combat (stronger washes + floor remaps); Jobs/Market copy clearer.',
        'POWER menu clearer: Forge tabs GOLD / KEEP / MATS / APEX; Train says +1 level; Keep vs run gold spelled out; Camp/Market/Shop blurbs.',
        'Gear: item stats now follow displayed item level (soft-cap honest); secondaries scale with iLvl; Apex uses the same curve.',
        'Gear: smarter Auto Equip per spec (Enh/Hunter/Shadow/Aff/Blood/Disc); tooltips show For SPEC: best stats; drops bias to your party kits.',
        'Kit honesty: Vendetta/Cold Blood amp melee, Unholy AMS on self, Enhancement Rage+DR, Frost Nova pack freeze, Arcane charge dump, Shadow/Affliction DoT maintain, Fire Hot Streak Pyro.',
        'Fixes: Ascend keeps high KEY prefs (up to AL cap 20); Daily wipe retry still claims; dungeon saves re-lock KEY combat.',
        'PATH: unique Tide / Ember / Grove portraits; lighter map asset; smoother path scroll.',
        'PATH still runs Sandy Caverns through Hollow Grove (Tidehold + Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.11.1',
      bullets: <String>[
        'PATH: painted campaign map with small zone portraits on the rings — tap to select; locked shows have/need lifetime gold under the map.',
        'Dungeon HUD: thinner party HP strip (tap to expand kit), compact target chip, collapsible DPS meter — more map, less chrome.',
        'Phone playtest target locked to Samsung A56 (360×780); guides updated for the new hub map and dungeon chrome.',
        'PATH still runs Sandy Caverns through Hollow Grove (Tidehold + Ashen Vault on the road).',
      ],
    ),
    ChangelogRelease(
      version: '1.11.0',
      bullets: <String>[
        'Local seasons: weekly hub goals (timed KEY / Gauntlet) with essence + titles — same combat loop, new chase.',
        'TODAY stays on phone layouts; progress chases get ENTER / PATH / FORGE buttons; week affix sits above TODAY.',
        'Hub polish: MORE sheet titled MORE (not HUB); Daily only on TODAY when that is the chase; hub overlays clear on dungeon enter.',
        'Daily echo is one floor (claim → hub); wipe retries the floor. Forge shows this-run vs party totals. Shorter Ascend toast · Bound frags · quieter level-ups.',
        'Affliction kit fantasy: clearer DoT copy + purple shadow VFX on Corruption / UA / Haunt / Drain / Agony.',
        'PATH: Hollow Grove joins Sunken Tidehold and Ashen Vault as the deep endgame gates.',
      ],
    ),
    ChangelogRelease(
      version: '1.10.2',
      bullets: <String>[
        'Ascend Blessing: each Ascend permanently stacks +2 ATK · +1 DEF · +4 STA · +3% gold (Forge → KEEP).',
        'Keep playing: Ascend shows next unlocks (Rogue / 5th slot / Gauntlet), TODAY flashes READY/ALMOST, stronger AFK welcome-back.',
        'GEAR: item tooltips with green/red compare vs equipped, hero arrows, fuller hero stats.',
        'PATH: Sunken Tidehold and Ashen Vault remain the endgame gates.',
      ],
    ),
    ChangelogRelease(
      version: '1.10.1',
      bullets: <String>[
        'Daily vault: claim once per day after 1 clear or a timed KEY +2 (scales with best timed key).',
        'Keystone affixes still rotate weekly; season bonus remains on first vault claim of the month.',
        'PATH: Sunken Tidehold and Ashen Vault remain the endgame gates.',
      ],
    ),
    ChangelogRelease(
      version: '1.10.0',
      bullets: <String>[
        'Keystone runs (Mythic+-style): pick KEY level, lock affixes on enter, idle-friendly timer.',
        'Beat the boss under par to TIMED upgrade; overtime = depleted. Fortified/Tyrannical from KEY +4.',
        'Daily vault: claim after 1 clear or a timed KEY +2 — reward scales with best timed key.',
        'PATH: Sunken Tidehold and Ashen Vault remain the endgame gates.',
      ],
    ),
    ChangelogRelease(
      version: '1.9.9',
      bullets: <String>[
        'Auto-equip: empty slots skip low-iLvl affinity junk; mid-fight equip is debounced (floor clear still full).',
        'Equip compare shows Score + UPGRADE; mail under plate is a soft penalty, not a hard dump.',
        'Bag UI: CLEAN BAG first, FILTERS shortcut; BAG n/cap on dungeon nav; fewer mid-fight tips.',
        'Custom icons: opaque black backgrounds cleared to transparency.',
        'PATH: Sunken Tidehold and Ashen Vault remain the endgame gates.',
      ],
    ),
    ChangelogRelease(
      version: '1.9.8',
      bullets: <String>[
        'Bag cleanup: auto-sell pays gold; new auto-disassemble pays essence (Settings: iLvl + rarity for each).',
        'Near-full bag: AUTO MERGE → sell → scrap. CLEAN BAG / SELL JUNK / SCRAP buttons in the bag. (superseded — SELL JUNK / SCRAP buttons removed; use CLEAN BAG + FILTERS)',
        'PATH: Sunken Tidehold and Ashen Vault remain the endgame gates.',
      ],
    ),
    ChangelogRelease(
      version: '1.9.7',
      bullets: <String>[
        'Hub clarity: Ascend boss progress under Enter (not Daily), WHAT\'S NEW in MORE, Challenges clickable for playtest.',
        'Shorter Contracts/Market/Beast sheets; clearer 0% progress bars; Market BUY shows need gold when broke.',
        'Bag slot tags (Neck/Ring/Shldr…), Forge axe icon in MORE; disabled buttons look greyer.',
        'PATH: Sunken Tidehold and Ashen Vault remain the endgame gates.',
      ],
    ),
    ChangelogRelease(
      version: '1.9.6',
      bullets: <String>[
        'Menu polish: MORE icons, Apex role/slot labels, Forge MOVE (not SPD), shorter tips.',
        'Contracts progress bars, clearer Beast empty state, Loadouts empty tip, Essence Shop BUY shows cost.',
        'PATH: Sunken Tidehold and Ashen Vault remain the endgame gates.',
      ],
    ),
    ChangelogRelease(
      version: '1.9.5',
      bullets: <String>[
        'Hub/UX polish: bag slots show slot + icon, CLAIM rewards without opening Contracts, Ascend label, God Hand fist icon.',
        'Party meter shows tank damage taken / healer HPS / DPS; AUTO EQUIP vs AUTO MERGE; clearer MORE → Return to hub.',
        'Confirm dialogs (leave/daily/gauntlet/new game) work with web playtest clicks.',
        'PATH: Sunken Tidehold and Ashen Vault remain the endgame gates.',
      ],
    ),
    ChangelogRelease(
      version: '1.9.4',
      bullets: <String>[
        'Hub TODAY card: always shows your next chase (weekly, daily, Will, Gauntlet, zone unlock).',
        'PATH: Sunken Tidehold and Ashen Vault remain the endgame gates.',
      ],
    ),
    ChangelogRelease(
      version: '1.9.3',
      bullets: <String>[
        'New zones: Sunken Tidehold and Ashen Vault (PATH gates 8–9).',
        'Meta: Will/Gauntlet milestone essence, God Hand BAL/FOCUS/WIDE, Iron Will & Chamber Luck relics.',
        'Weekly fortune/iron mods, monthly season bonus on first weekly claim, dungeon armor 4pc combat procs.',
        'Hub weekly progress, What’s New + mid-meta tips, guides for Tide/Ember & armor sets (gear preset loadouts removed).',
        'A11y: toast dedupe, Minimal VFX = reduce motion, save backup hint in Settings.',
      ],
    ),
    ChangelogRelease(
      version: '1.9.2',
      bullets: <String>[
        'Economy: live kill gold, scaled treasure gold, softer AL loot skip, caster tax fix.',
        'DPS kit rebalance + live/AFK class-balance sims (flask, God Hand, gear bands).',
        'Loot Sprite pet: gold find + loot find passives that scale with level.',
        'Achievements and ascend milestones grant essence rewards.',
        'Challenge clears: +2e per active toggle; Daily Run clear awards +25e.',
        'Auto Equip reports what it did via toasts. (Sell junk button removed — use CLEAN BAG + auto-sell filters.)',
      ],
    ),
    ChangelogRelease(
      version: '1.9.1',
      bullets: <String>[
        'Smarter Auto Equip: clear upgrades only, role-gated empty fills, live/AFK sync.',
      ],
    ),
    ChangelogRelease(
      version: '1.9.0',
      bullets: <String>[
        'Party: unlock more specs and field 4–5 active heroes.',
        'All spec kits (~30) with abilities via the shared effect runner.',
        'Gear Sets renamed (was Loadouts); 5th party slot for essence at AL 2+.',
        'Meta depth: prestige shop, sanctuary XP/prestige, relic tiers, weekly contracts.',
        'Expanded pet roster, codex milestones, ascend titles, zone trophies, Will ranks.',
        'Local achievements across zones, hardmode, gold, and pets.',
        'Light story layer: dungeon blurbs, enter/clear/ascend flavor.',
      ],
    ),
    ChangelogRelease(
      version: '1.8.x',
      bullets: <String>[
        'In-dungeon offline catch-up runs SpatialCombat (AFK assist + reduced VFX).',
        'Boss Rush / No-Flask, Daily Run, Ascend milestones. (Named gear loadout presets removed later.)',
        'Crystal Spire joins the world path; offline progress summary on hub return.',
        'Achievements, monster/item codex, export/import save, a11y text scale & colorblind.',
        'Keyboard shortcuts: Space (God Hand), Esc (close), B (bag), H (hub).',
      ],
    ),
  ];
}
