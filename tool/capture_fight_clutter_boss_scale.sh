#!/usr/bin/env bash
# Hell's Gate boss/elite A56 shots for PR #247 scale review.
# Before = PR #247 first commit scale (c69d0dbb). After = branch HEAD.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${FIGHT_CLUTTER_OUT:-/cursor/stores/bc-c6caef14-ddab-4a9b-908e-742cff0f6eef/media/fight-clutter-a56}"
export FIGHT_CLUTTER_OUT="$OUT"
export PATH="${FLUTTER_ROOT:-$HOME/flutter}/bin:$PATH"
cd "$ROOT"

capture_one() {
  local kind="$1"
  local snap="$2"
  export SCALE_SNAPSHOT="$snap"
  # Artifact widget tests write PNGs then may sit on pending director timers; cap wait.
  timeout 120 flutter test --run-skipped \
    test/visual/fight_clutter_boss_scale_artifact_test.dart \
    --name "$kind" || true
  if [[ ! -f "$OUT/${kind}-${snap}.png" ]]; then
    echo "missing $OUT/${kind}-${snap}.png" >&2
    return 1
  fi
}

run_snap() {
  local snap="$1"
  capture_one boss "$snap"
  capture_one elite "$snap"
}

git checkout c69d0dbb -- lib/ui/dungeon_paint_actors.dart lib/ui/dungeon_bar_layout.dart
run_snap before
git checkout HEAD -- lib/ui/dungeon_paint_actors.dart lib/ui/dungeon_bar_layout.dart
run_snap after

cat >"$OUT/README.md" <<EOF
# Fight clutter A56 scale shots (PR #247)

| File | Scale |
|------|--------|
| \`boss-before.png\`, \`elite-before.png\` | First #247 pass (\`c69d0dbb\`): owned 0.98×read×1.08, enemies 0.96/0.92/1.10 |
| \`boss-after.png\`, \`elite-after.png\` | Second pass (branch HEAD): owned 0.86×read×0.94, enemies 0.86/0.84/1.02 |
| \`fight-hit-before.png\` | Sandy harness, first pass |
| \`fight-hit-after.png\` | Sandy harness, second pass |

Hell's Gate boss (Cthulhu) / elite pocket; SpatialDungeonView, 360×780 A56 viewport.
EOF

echo "Done. PNGs in $OUT"