# CI test timing baseline (2026-12-05)

Measured on the cloud agent VM with Flutter pin from `.flutter-version`, command
`flutter test --exclude-tags sim` unless noted.

## Wall clock (authoritative)

| Suite | Command | Wall time | Notes |
|---|---|---:|---|
| **Full (parallel default)** | `flutter test --exclude-tags sim` | **371 s** (~6.2 min) | ~3126 tests, 315 files after trims |
| **Fast tier** | `tool/ci/run_fast_tests.sh` | **155 s** (~2.6 min) | 2513 tests; target ≤3 min on CI |
| **Paper-doll classify + facit** | `python tool/paper_doll_classify.py && python tool/check_paper_doll_facit.py` | **~70 s** | Now path-filtered in CI |

CI previously spent ~8 min in Test + ~70 s paper-doll on every run (~10 min job).

## Per-file timing (sequential)

`tool/ci/measure_test_timings.py` can summarize JSON reporter output. With the
default parallel runner, per-file sums from JSON are not meaningful (suites
overlap). For slow-file hunts, run one file at a time:

```bash
find test -name '*_test.dart' | while read -r f; do
  s=$(date +%s)
  flutter test "$f" --exclude-tags sim >/dev/null 2>&1 || true
  echo $(($(date +%s)-s)) "$f"
done
```

### Slowest files (sequential sample, seconds)

| seconds | file |
|---:|---|
| 28 | `test/melee_signature_vfx_test.dart` |
| 21 | `test/polish_rest_test.dart` |
| 18 | `test/combat_floater_shell_golden_test.dart` |
| 15 | `test/apex_hub_panel_test.dart` |
| 14 | `test/cloud_save_journal_test.dart` |
| 8 | `test/spatial_combat_test.dart` |
| 8 | `test/save_load_test.dart` |

Heavy pools excluded from the **fast tier** are listed in `tool/ci/run_fast_tests.sh`
(goldens, `audit100_*`, polish batches, artifacts, etc.). Full tier still runs
everything via three shards.

## Categories (file count heuristic)

| category | approx. files |
|---|---:|
| unit / logic | ~230 |
| widget / audit | ~50 |
| golden / artifact | ~35 |
| save / economy (always in fast tier) | 8 |