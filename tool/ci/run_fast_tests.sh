#!/usr/bin/env bash
# Fast CI tier: unit/logic default pool, always-on save/economy tests, and
# any test tree touched by the diff vs the merge base (includes goldens there).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

mapfile -t ALL_FILES < <(find test -name '*_test.dart' | sort)

HEAVY_LIST="$(mktemp)"
{
  find test -name '*golden*_test.dart' 2>/dev/null || true
  find test -name 'audit100_*_test.dart' 2>/dev/null || true
  find test -name 'polish*_test.dart' 2>/dev/null || true
  find test -name 'playtest_batch*_test.dart' 2>/dev/null || true
  find test -name '*_artifacts_test.dart' 2>/dev/null || true
  find test -name '*_shot_test.dart' 2>/dev/null || true
  find test -name 'tutorial_overlay_test.dart' 2>/dev/null || true
  find test -name 'ui_batch_*_test.dart' 2>/dev/null || true
  find test -name 'abilities_61_*render*_test.dart' 2>/dev/null || true
  rg -l 'matchesGoldenFile|GoldenFileComparator' test -g '*_test.dart' 2>/dev/null || true
  rg -l "@Tags\\(\\[.*'(artifact|facit|lookbook|slow)" test -g '*_test.dart' 2>/dev/null || true
} | sort -u >"$HEAVY_LIST"

FAST_POOL=()
for f in "${ALL_FILES[@]}"; do
  if grep -qx "$f" "$HEAVY_LIST"; then
    continue
  fi
  FAST_POOL+=("$f")
done

# Save / economy / purchase / migration — always, even when marked heavy.
mapfile -t ALWAYS < <(
  printf '%s\n' "${ALL_FILES[@]}" | rg -i 'save|economy|billing|coupon|cloud_save|compat' || true
)

DIFF_DIRS=()
BASE="${GITHUB_BASE_SHA:-}"
if [[ -z "$BASE" ]]; then
  if git rev-parse origin/main >/dev/null 2>&1; then
    BASE="$(git merge-base HEAD origin/main 2>/dev/null || echo origin/main)"
  fi
fi
if [[ -n "$BASE" ]]; then
  while IFS= read -r path; do
    [[ -z "$path" ]] && continue
    case "$path" in
      test/*)
        dir="test/$(echo "$path" | cut -d/ -f2)"
        DIFF_DIRS+=("$dir")
        ;;
    esac
  done < <(git diff --name-only "$BASE" HEAD 2>/dev/null || true)
fi

# Unique diff directories (test/* roots only).
if ((${#DIFF_DIRS[@]} > 0)); then
  mapfile -t DIFF_DIRS < <(printf '%s\n' "${DIFF_DIRS[@]}" | sort -u)
fi

PLAN="$(mktemp)"
{
  printf '%s\n' "${FAST_POOL[@]}"
  printf '%s\n' "${ALWAYS[@]}"
} | sort -u >"$PLAN"

echo "Fast tier: ${#FAST_POOL[@]} default pool files (+ ${#ALWAYS[@]} always paths, ${#DIFF_DIRS[@]} diff dirs)"
echo "--- plan: $(wc -l <"$PLAN") unique files in default+always pool"

set +e
FAIL=0

# CI runners have several cores; keep wall time under the fast-tier budget.
CONCURRENCY="${FLUTTER_TEST_CONCURRENCY:-4}"

flutter test --concurrency="$CONCURRENCY" --exclude-tags sim,artifact $(xargs -a "$PLAN" echo)
FAIL=$?

for dir in "${DIFF_DIRS[@]}"; do
  if [[ ! -d "$dir" ]]; then
    continue
  fi
  echo "--- diff-touched tree: $dir (full sim-off, golden allowed)"
  flutter test --concurrency="$CONCURRENCY" --exclude-tags sim,artifact "$dir"
  ec=$?
  if [[ $ec -ne 0 ]]; then
    FAIL=$ec
  fi
done

rm -f "$HEAVY_LIST" "$PLAN"
exit "$FAIL"