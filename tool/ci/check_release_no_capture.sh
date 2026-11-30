#!/usr/bin/env bash
# Fail if Play release artifacts contain capture/film-mode fingerprints.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

AAB="${1:-build/app/outputs/bundle/prodRelease/app-prod-release.aab}"
if [[ ! -f "$AAB" ]]; then
  echo "No release AAB at $AAB — skipping capture scan." >&2
  exit 0
fi

WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT
unzip -q "$AAB" -d "$WORKDIR"

LIB=""
for f in "$WORKDIR"/base/lib/*/libapp.so; do
  [[ -f "$f" ]] && LIB="$f" && break
done
if [[ -z "$LIB" ]]; then
  echo "libapp.so not found in $AAB" >&2
  exit 1
fi

MARKERS=(
  'FilmCaptureHttp_io'
  'icap_idle_party_save_slot'
  'Idle Party Capture'
  'installCaptureHooks'
  '9473'
  'CAPTURE (isolated save)'
)

for m in "${MARKERS[@]}"; do
  if strings "$LIB" | grep -Fq "$m"; then
    echo "Release AAB contains capture marker: $m" >&2
    exit 1
  fi
done

echo "Release AAB passed capture marker scan ($LIB)."