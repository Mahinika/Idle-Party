#!/usr/bin/env bash
# List all 129 LPC warrior frames in prod AAB and verify each is a real PNG.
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
mapfile -t hits < <(find "$tmpdir" -path '*/char/warrior/lpc/frames/*.png' 2>/dev/null | sort)
count="${#hits[@]}"
echo "LPC frame PNG paths in AAB: $count"
printf '%s\n' "${hits[@]}"
test "$count" -eq 129
bad=0
for f in "${hits[@]}"; do
  if ! head -c 8 "$f" | grep -q $'\x89PNG\r\n\x1a\n'; then
    echo "NOT_PNG ${f#"$tmpdir"/}"
    bad=$((bad + 1))
  fi
done
test "$bad" -eq 0
echo "All $count LPC frame entries passed PNG magic-byte check"