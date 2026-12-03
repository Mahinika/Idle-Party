#!/usr/bin/env bash
# List LPC frames inside a prod release AAB and PNG-check high-tier paths.
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"
aab="${1:-build/app/outputs/bundle/prodRelease/app-prod-release.aab}"
if [[ ! -f "$aab" ]]; then
  echo "Missing AAB: $aab" >&2
  exit 1
fi
tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT
unzip -q "$aab" -d "$tmpdir"
mapfile -t hits < <(find "$tmpdir" -path '*/lpc/frames/*.png' 2>/dev/null | sort)
count="${#hits[@]}"
echo "LPC frame PNG paths in AAB: $count"
printf '%s\n' "${hits[@]}"
test "$count" -ge 129
for name in high_idle_0.png high_block_1.png high_block_3.png; do
  f="$(find "$tmpdir" -path "*/$name" | head -1)"
  test -n "$f"
  head -c 8 "$f" | grep -q $'\x89PNG\r\n\x1a\n' && echo "OK_PNG $name"
done