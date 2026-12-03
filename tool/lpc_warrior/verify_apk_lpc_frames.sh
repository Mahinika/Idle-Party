#!/usr/bin/env bash
# List LPC warrior frames inside a built debug APK (CI / local with Android SDK).
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"
apk="${1:-build/app/outputs/flutter-apk/app-prod-debug.apk}"
if [[ ! -f "$apk" ]]; then
  echo "Missing APK: $apk — run: flutter build apk --debug" >&2
  exit 1
fi
tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT
unzip -q "$apk" -d "$tmpdir"
frames="$tmpdir/assets/flutter_assets/assets/custom/char/warrior/lpc/frames"
if [[ ! -d "$frames" ]]; then
  echo "No LPC frames dir in APK under assets/flutter_assets" >&2
  find "$tmpdir/assets" -type d -name frames 2>/dev/null | head
  exit 1
fi
count="$(find "$frames" -maxdepth 1 -name '*.png' | wc -l)"
echo "LPC frame PNG entries in APK: $count"
find "$frames" -maxdepth 1 -name '*.png' | sort
test "$count" -eq 129

echo "--- PNG magic-byte check (high-tier + symlink alias)"
bad=0
for name in high_idle_0.png high_block_1.png high_block_3.png; do
  f="$frames/$name"
  if [[ ! -f "$f" ]]; then
    echo "MISSING $name"
    bad=$((bad + 1))
    continue
  fi
  if ! head -c 8 "$f" | grep -q $'\x89PNG\r\n\x1a\n'; then
    echo "NOT_PNG $name"
    bad=$((bad + 1))
  else
    bytes="$(wc -c <"$f" | tr -d ' ')"
    echo "OK_PNG $name ($bytes bytes)"
  fi
done
test "$bad" -eq 0