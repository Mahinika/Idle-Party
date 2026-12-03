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