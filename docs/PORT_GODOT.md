# Godot port: balance export and golden combat traces

Two artifact tests write the data the Godot port is checked against. Both are
tagged `artifact`, so default CI and the fast tier skip them.

```
flutter test test/port_export_balance_artifacts_test.dart
flutter test test/port_golden_combat_artifacts_test.dart
# other output folder:
flutter test test/port_golden_combat_artifacts_test.dart --dart-define=PORT_OUT=/tmp/port
```

Output goes to `build/port/` (gitignored with the rest of `build/`).

## Balance export (`build/port/balance/`)

`tool/port/export_balance.dart` dumps tables and sampled formula outputs
without changing any value: specs, abilities, dungeons, relics, shop ids,
curves (XP, item level, costs, gauntlet), generated enemy groups,
`dart_hash.json` and `dart_random.json`.

- `dart_hash.json`: `String.hashCode` of dungeon ids. Dungeon generation seeds
  `Random` with these. Godot cannot compute them, so it reads them. Re-export
  after every Flutter SDK upgrade.
- `dart_random.json`: output of Dart `Random(seed)`. The Godot `DartRandom`
  port must match it number for number, or the same save gives another map.

## Golden combat (`build/port/golden/combat/`)

`tool/port/golden_combat.dart` runs fixed scenarios: setup with fixed seeds,
then `SpatialCombat.step` at 1/60 s with no flask, God Hand or auto-equip.
Each file holds `initialState`, the map, `frame0`, one frame per step (actors,
cooldowns, RNG draws that step) and the final state. Each scenario runs twice
in one process and must match before it is written.

Godot loads `initialState`, seeds its combat RNG with `combatRngSeed`, builds
the world, steps it and writes the same format. Compare:

```
python3 tool/port/compare_golden.py build/port/golden godot_out/golden
```

The report names the first step and field that differ. Exit 0 = same.

## Known traps

- `Object.hash` seeds the heal crit roll (`healCritRng`). Dart does not promise
  that value across runs. If two runs in separate processes differ, that roll
  needs a stable hash before the comparison can pass.
- `hitStopSec` and `slowMoSec` pause the simulation. They are in the trace and
  must be ported with the combat, not as presentation only.
- Add scenarios at the end of the list. Renaming one breaks the comparison.
