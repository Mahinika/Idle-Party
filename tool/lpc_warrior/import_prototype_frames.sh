#!/usr/bin/env bash
# Copy restyled LPC warrior frames + credits from the owner's prototype store.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SRC="${LPC_PROTOTYPE_SRC:-/cursor/stores/bot/idleparty/lpc-warrior-m1}"
DST="$ROOT/assets/custom/char/warrior/lpc/frames"
rm -rf "$ROOT/assets/custom/char/warrior/lpc/none" \
  "$ROOT/assets/custom/char/warrior/lpc/low" \
  "$ROOT/assets/custom/char/warrior/lpc/high" 2>/dev/null || true
mkdir -p "$DST"
cp -a "$SRC/frames/." "$DST/"
mkdir -p "$ROOT/tool/lpc_warrior/prototype"
for f in build.py credits.py credits.csv deliver.py lpclib.py notes.md restyle.py; do
  cp -a "$SRC/$f" "$ROOT/tool/lpc_warrior/prototype/" 2>/dev/null || true
done
echo "Imported $(find "$DST" -name '*.png' | wc -l) frames from $SRC"