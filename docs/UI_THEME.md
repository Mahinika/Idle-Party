# Idle Party UI theme

**Purpose:** shared **tokens and patterns** so menus feel like one game — not a straitjacket on layout, copy, or UX. When clarity needs a new row, scroll, or hub-specific chrome, **ship it** using tokens below.

**IA + flat nav + feature placement** (Game UX Director): see
[`.cursor/rules/where-screens-live.mdc`](../.cursor/rules/where-screens-live.mdc).
Bottom destinations on the home layout are **HEROES · ESSENCE · FIGHT · MAP ·
SHOP**. MENU is the top button. TRAIN, CAMP, and MARKET sit under the fight.
A test build can switch back to **GEAR · GOLD · SHOP · ESSENCE · MORE · KEY**
in SETTINGS. RUN / TODAY / ACCOUNT below are **copy scopes**, not bottom tabs.

---

## System map (what UI theme steers)

```mermaid
flowchart TB
  subgraph Guide["Guide layer"]
    DOC["docs/UI_THEME.md"]
    RULE[".cursor/rules/ui-theme.mdc"]
    DOC --> RULE
  end

  subgraph Constraints["Product constraints (guide, not tokens)"]
    PHONE["Portrait phone ~360–430px"]
    TAP["Tap / long-press only"]
    EN["English in-game copy"]
  end

  Guide --> Constraints

  subgraph Tokens["Code — tokens & widgets"]
    ENTRY["lib/ui/theme.dart (start here)"]
    GT["GameTheme.dart<br/>colors · radii · touch · type scale"]
    MC["MenuChrome.dart<br/>panel · tabs · chips · helpers"]
    GB["GameButton.dart<br/>go · brown · grey · ghost · red"]
    GI["GameIcon.dart<br/>UiIcon sprites · UiGlyph marks"]
    ENTRY --> GT
    GT --> MC
    MC --> GB
    GT --> GI
  end

  Guide --> Tokens

  subgraph IA["IA layer (copy & labels — not a palette)"]
    RUN["RUN — wallet gold / dungeon"]
    TODAY["TODAY — session habits"]
    ACCT["ACCOUNT — essence / forever"]
    RUN --- TODAY
    TODAY --- ACCT
  end

  MC --> IA

  subgraph Actions["Action hierarchy (one screen)"]
    P1["Primary go (amber)"]
    P2["Secondary grey"]
    P3["Tertiary ghost / textLink"]
    PD["Destructive red"]
    P1 --> P2 --> P3
    P1 -.-> PD
  end

  GB --> Actions
  MC --> Actions

  subgraph Families["Visual families — pick one per surface"]
    MS["Menu sheet<br/>GEAR · GOLD · SHOP · ESSENCE · MORE · KEY"]
    HUB["Hub<br/>world path · TODAY stack"]
    HUD["Combat HUD<br/>FARM/PUSH · party · God Hand"]
    BR["Brand<br/>boot · new game · What's New"]
  end

  Tokens --> Families

  subgraph MenuShell["Menu sheet pipeline"]
    OR["MenuRouter + MenuSurface"]
    OS["OverlayScrim + tabRail"]
    OR --> OS
  end

  MS --> MenuShell
  MC --> MenuShell
  GB --> MenuShell

  subgraph Layout["Layout escape hatches (when content overflows)"]
    SC["SingleChildScrollView"]
    FX["Expanded flex split"]
    HL["Horizontal ListView"]
    CO["Collapse / link out"]
  end

  Guide --> Layout
  Layout --> MS
  Layout --> HUB

  subgraph Consumers["Screens (examples)"]
    INV["inventory_dock / character_equip_panel"]
    PWR["power_meta_pillars · forge · income"]
    HS["hub_screen · hub_header"]
    DG["is2_shell · spatial HUD"]
    TT["item_tooltip (own family)"]
  end

  subgraph Wiring["Routing & IA copy"]
    MR["core/menu_router.dart"]
    GC["core/game_guides.dart"]
    CC["core/chase_contract.dart"]
    WCB["web_click_bridge.dart"]
  end

  MR --> MenuShell
  GC --> IA
  CC --> HUB
  WCB --> MC
  WCB --> GB

  MS --> INV
  MS --> PWR
  HUB --> HS
  HUD --> DG
  TT --> GT

  subgraph Anti["Do not force menu sheet chrome onto"]
    HUD
    HUB
    BR
  end

  Guide --> Anti
```

**How to read it:** `UI_THEME.md` sets rules and patterns; **`lib/ui/theme.dart`** is the import. **`GameTheme` → `MenuChrome` → `GameButton` / `GameIcon`** is the implementation stack. **RUN / TODAY / ACCOUNT** is information architecture (section labels, guides, chips) — orthogonal to colors. **Visual family** chooses which token subset applies; hub and dungeon intentionally skip full GEAR sheet chrome.

---

**Code sources of truth:**

| Piece | File |
|-------|------|
| Import this | [`lib/ui/theme.dart`](../lib/ui/theme.dart) |
| Colors, radii, touch, type scale | [`lib/ui/game_theme.dart`](../lib/ui/game_theme.dart) |
| Panels, tabs, chips, helpers | [`lib/ui/menu_chrome.dart`](../lib/ui/menu_chrome.dart) |
| Actions | [`lib/ui/game_button.dart`](../lib/ui/game_button.dart) (`KenneyButton` is the same widget) |
| Chrome icons | [`lib/ui/game_icon.dart`](../lib/ui/game_icon.dart) — `UiIcon` sprites + `UiGlyph` marks |
| Party role icons | [`lib/ui/party_role_icon.dart`](../lib/ui/party_role_icon.dart) — `PartyRoleIcon` shield / cross / bow |
| Fight party strip | [`lib/ui/shell/dungeon_party_hud.dart`](../lib/ui/shell/dungeon_party_hud.dart) (`_HomePartyChip`) |
| Honesty test | [`test/ui_theme_test.dart`](../test/ui_theme_test.dart) |
| Menu sheet reference layout | [`lib/ui/character_equip_panel.dart`](../lib/ui/character_equip_panel.dart), [`lib/ui/shell/inventory_dock.dart`](../lib/ui/shell/inventory_dock.dart) |

---

## Product constraints (not design limits)

- **Portrait phone only** (~360–430 CSS px). Owner reference: **Samsung A56** → **360×780**. Live look: A56 emulator (`a56-playtest`).
- **Tap / long-press** — no hover-only flows for real players.
- **English** in-game copy.

Everything else (hub density, Gauntlet label, chase-driven CTAs, collapsible sections) is **game UX**, not theme violations.

---

## Visual families (pick the right one)

| Family | Where | Goal |
|--------|--------|------|
| **Menu sheet** | GEAR / GOLD / SHOP / ESSENCE / MORE / KEY overlays | GEAR-adjacent panel: `MenuChrome.panel`, `tabRail`, `cardBox` |
| **Hub** | World path, TODAY, enter stack | Painted scene + torch accents; **not** a full inventory sheet |
| **Combat HUD** | Dungeon FARM/PUSH, party bars, God Hand | Pixel HUD (`GameTheme.pixel`) |
| **Brand** | Boot, new game, What’s New hero | Cinzel + scene art; rules are looser |

GEAR is the **default reference for menu sheets**, not a mold for hub or dungeon.

---

## Action hierarchy (use all levels)

Avoid stacking multiple **go** (amber) full-width buttons on one screen (especially hub). **Brown** is a neutral action face — not the default ENTER / CLAIM CTA.

| Level | When | API |
|-------|------|-----|
| **Primary** | One main job on this screen (ENTER, CLAIM, BUY) | `GameButtonStyle.go`, `primary: true` for hero CTAs |
| **Secondary** | Valid alternate (skip for now, cancel, ENTER when claim is READY) | `GameButtonStyle.brown` or `GameButtonStyle.grey` |
| **Tertiary / nav** | Open another menu (“KEY”), inline | `MenuChrome.textLink` or `GameButtonStyle.ghost` |
| **Dense** | Cramped sheets (GEAR actions, CLOSE) | `dense: true` — tighter pad, still `minTouch` |
| **Text link** | Low emphasis, inline | `MenuChrome.textLink` |
| **Destructive** | Ascend, merge commit, wipe confirm | `GameButtonStyle.red` |

Semantics / `WebClickScope`: `GameButton` and `MenuChrome` helpers already wire labels for playtest.

**Exclusive compact choices** (spend ×1 / 5% / …): use **`MenuChrome.segmented`** — one row, equal slots. Do not Wrap tappable `chip`s for this; InkWell expands to max width and stacks full-height on phone.

---

## Information architecture (not colors)

Three buckets — use in copy, section labels, and guides (not a new palette):

| Bucket | Meaning | Examples |
|--------|---------|----------|
| **RUN** | Wallet gold / dungeon spend | FORGE → GOLD, MARKET flasks, dungeon |
| **TODAY** | Session habits & claims | vault, jobs, daily run, hub TODAY |
| **ACCOUNT** | Essence / forever meta | essence, CAMP, KEEP, Apex, codex |

Helpers: `sectionLabelScoped(title, scope: …)` tints the header. Plain `sectionLabel` when scope is obvious. A tab may show a tiny scope word under its label via `bridgedTabScoped`. Do **not** put RUN / TODAY / ACCOUNT chips in the menu body.

**Hub stack (phone):** TODAY text → at most **one go** (amber) primary + **one grey** secondary under it; everything else tertiary/link/chip. MetaPulse crumbs hide when TODAY is READY/ALMOST.

**Tab context:** status that belongs to one tab (e.g. “Claim: …”) → **`MenuChrome.tabBanner`** on that tab only, not every META sub-tab.

---

## Tokens (quick)

**Surfaces:** `MenuChrome.panel`, `scrim`, `cardBox`, `listCard`, `hubPanel` (hub banners), `hudWell` (party / target HUD), `sheetRadius`  
**Radii:** `GameTheme.radiusSm` (8) / `radiusMd` (12) / `radiusLg` (18) / `radiusHud` (4)  
**Type:** `title` 18 (Cinzel) · `section` 16 · `readable` 14 · `hint` 12 (VT323). Reading order is title, then section, then body, then hint. `button` 19 / dense 15 is the action role, not a second title. `combat` is Press Start 9 (`hudPixelComfort` 11 only for a louder combat mark). Menus do not pass a free size. World-space floater labels in the dungeon painters may scale with the tile. In-game text scale multiplies the phone’s own scale (`composeTextScaler`, ceiling `typeScaleMax` 1.45, same as the settings slider). Do not replace the OS scaler. Dungeon view (Close / Normal / Wide) is the cave camera, not text size.  
**Color:** `parchment` / `parchmentDim` · `torch` / `torchHot` · `mossLit` · `scopeRun/Today/Account` · `rarity*` · `tooltip*` (item tips) · `buttonBrown*` / `buttonGrey*` / `buttonRed*` · `hudWell*` / `hudFlask*` · `riftBar*` (Farm / Ranked GR D3-style fill) · `navGear` / `navGold` / `navShop` / `navEssence` / `navKey` / `navMore` / `navLeave` (one fill per bottom-bar slot)  
**Icons:** `GameIcon.asset(UiIcon.settings)` / `UiIcon.key` (PNG) or `GameIcon.glyph` for add/close/arrows/scroll — never Material `Icons` or emoji in chrome. TODAY buttons are plain English (`ENTER KEY`, `GAUNTLET`, `RIFT`). Hub SCROLLS is a row under the cave button after the first boss, and uses `UiGlyph.scroll`. Active buffs use owned `UiIcon` sprites (sword / coin / tome / boots / chest / wand / campfire) stacked above the FAB and above dungeon FLASK.  
**Touch:** `minTouch` 44 · `primaryTouch` 48 · `edgeGap` 12 (screen edge) · `clusterGap` 8 (between taps). Do not invent a third gap. A target that meets 44 px but sits flush against its neighbor still mis-taps.

**Helpers:** `sheetHandle` (grip on a sheet) · `stepperButton` (+/−) · `dialog` / `dialogCancel` (confirm) · `statRow` (`label … value`) · `toggleMark`, `slider`, `fold` (settings / Apex / What’s New). **`ShellLayout`** (`lib/ui/shell/shell_layout.dart`) — shared sheet/hub padding, `hint`, `card`, `hubCard`, `sheetLink`, `seamPadding`, `secondaryActionRow`. **`MenuChrome.playSafeArea`** — hub / dungeon / start / intro share the full-height GEAR top edge (no status-bar letterbox). Play bottom inset stays on `AppBottomBar`.

---

## Phone habits

Mapped from mobile-game and accessibility practice onto tokens this game already has.

**States.** A phone has pressed and disabled, not hover. Disabled uses `buttonDisabled*`. If the action exists but cannot run yet, keep the control and say why on the row or in a toast. Hide it only when this screen never offers it.

**Notices.** `FeedbackToast` sits up the screen, clear of the thumb, not under the finger. Hide it while a full menu is open.

**Empty.** One sentence: what is missing, and the next place to go. Not a warning mark. Bag: “Bag empty — farm for loot or try GOLD → MARKET.”

**Color and motion.** Combat already pairs shape with color, and colorblind mode retints floaters. Do not add a second menu palette. New fight motion respects `VfxQuality.minimal` (Settings: Minimal VFX).

---

## Layout escape hatches (when content doesn’t fit)

Phone height is the real limit, not the theme. Use these **before** dropping information:

1. **`SingleChildScrollView`** on dense tabs (CAMP, SETTINGS).
2. **Split `Expanded` flex** (e.g. CODEX milestones scroll horizontally; list gets remaining height).
3. **`tabRail` scrollable** — long tab names (SETTINGS) are fine.
4. **Collapse / link out** — hub KEY detail lives in the KEY tab, not a second full panel on hub.
5. **Horizontal `ListView`** for chip/button rows that used to `Wrap` and overflow.

Overflow stripes = layout bug, not “theme says no.”

---

## Menu sheet checklist (new overlay)

Check every UI batch against the rendered phone, not the source size alone.

1. Shell: `OverlayScrim` / `MenuChrome.panel` pattern in [`menu_surface.dart`](../lib/ui/shell/menu_surface.dart).
2. Text: `GameTheme.title` / `section` / `readable` / `hint` / `button`. No free `fontSize`. Combat uses `combat` only.
3. Margin: outer inset is `edgeGap` (12). Dialog inset is 20×24. Gaps between taps are `clusterGap` (8).
4. Contrast: body on `panel` stays parchment or parchmentDim. Do not invent a dimmer grey. Measure a new pair before shipping it.
5. Touch: interactive controls are at least `minTouch` (44). Primary CTAs are `primaryTouch` (48).
6. Scale: pump the screen at OS 1, 1.4, and 2, and at game M and max. Text may ellipsize or scroll. It does not scale down with `FittedBox`.
7. Multi-page → `MenuChrome.tabRail` + `MenuChrome.bridgedTab`.
8. Lists → `listCard` / `cardBox`. Empty lists say what is missing and the next step.
9. Actions → hierarchy table above. Cancel then confirm, aligned end.
10. Tab-specific status → `tabBanner` on that tab only.

**Compact combat is not a menu.** Party strip, target plate, mode chips, and world-space floater labels may use `combat` (Press Start 9 or comfort 11) and a shorter row. They still ellipsize instead of shrinking the type size. The web letterbox and the boot cinematic may use `FittedBox` to frame a whole scene. Menu sheets do not.

### Fight party strip (1.14.0)

The home and in-cave party HP strip is compact combat, not a menu sheet.

- **`PartyRoleIcon`** (`lib/ui/party_role_icon.dart`): pixel `CustomPaint` marks — shield (tank), cross (healer), bow (DPS). Semantics labels are Tank / Healer / DPS. Default size is 15, so the name keeps the first line at text scale 1.0 and 1.45.
- **Chip layout** (`_HomePartyChip` in `dungeon_party_hud.dart`): first line is the hero name. Second line is the role icon, `L{level}`, optional CC / status hints, and the HP bar.
- **Five-wide:** when `heroCount >= 5`, the strip is `dense`. The 14 px hero doll is omitted, and the name uses `GameTheme.combatPartyStripDense` (Press Start at `hudPixelPartyDense` 8) so about six characters still fit at 360 dp / `typeScaleMax`. Narrower parties keep the doll and use `combat`.
- **Names still scale.** `combatPartyStripDense` uses the MediaQuery / `composeTextScaler` scale (capped at `typeScaleMax` 1.45) and ellipsizes if needed.
- **`TextScaler.noScaling`** applies only to the small `L{level}` and CC hints on that second line, so those marks do not collide with the name at large text. Do not spread `noScaling` to the name or to menu type.

---

## Intentionally different surfaces

Do **not** force GEAR sheet chrome onto:

- Combat / dungeon HUD  
- Bottom nav — `AppBottomBar` keeps the `nav*` slot fills (shop stays blue, leave stays red). Do not restyle those slots as brown `GameButton`s  
- Start menu / intro / new-game picker  
- Hub world-path scene (caption + chase stack are hub-native)  
- Item tooltips (long-press on phone; compact compare in bag)

---

## Anti-patterns (actual harm)

- Raw hex borders/colors that bypass `GameTheme` (combat VFX excepted)
- Material `Icons` or emoji (`🔑` `⚔` `★`) in chrome or chase labels — use `GameIcon` / `UiIcon` / plain text
- Material `ChoiceChip` / `ExpansionTile` / `TextButton` — use `MenuChrome.segmented` / `chip` / `fold` / `GameButton`
- Press Start for menu **titles** or long body paragraphs
- **Three+ go (amber) full-width CTAs** on one hub view
- Global alert banners on every tab when only one tab owns the message
- Hover-only affordances on shipping phone UI
- A disabled button with no reason on the row or in a toast
- Padding that is not `edgeGap` or `clusterGap`

---

## Agents

When adding shared chrome, put helpers on **`MenuChrome`**, **`GameButton`**, or **`GameIcon`**, and add **one line** here. Extend the theme; don’t fork colors or Material icons in a single screen.
