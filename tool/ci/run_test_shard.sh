#!/usr/bin/env bash
# File-level test shards for CI. Flutter's built-in --total-shards splits individual
# test cases, which breaks setUp order inside one test/*_test.dart file.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

TOTAL="${1:?total shard count}"
INDEX="${2:?this shard index 0..n-1}"

mapfile -t ALL < <(find test -name '*_test.dart' | LC_ALL=C sort)

BUCKET=()
for i in "${!ALL[@]}"; do
  if (( i % TOTAL == INDEX )); then
    BUCKET+=("${ALL[i]}")
  fi
done

echo "Shard $INDEX/$TOTAL: ${#BUCKET[@]} files (${#ALL[@]} total)"

if ((${#BUCKET[@]} == 0)); then
  echo "No test files in this shard."
  exit 0
fi

flutter test --exclude-tags sim,artifact "${BUCKET[@]}"