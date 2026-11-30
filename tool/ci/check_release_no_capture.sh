#!/usr/bin/env bash
# Fail if Play prod AAB contains capture fingerprints, or pass on prod-only scans.
# Optional: CAPTURE_AAB=... VERIFY_CAPTURE_MARKERS=1 to assert markers exist (capture QA).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

VERIFY_CAPTURE="${VERIFY_CAPTURE_MARKERS:-0}"
AAB="${1:-${CAPTURE_AAB:-build/app/outputs/bundle/prodRelease/app-prod-release.aab}}"

if [[ ! -f "$AAB" ]]; then
  echo "Release AAB missing at $AAB (required for capture isolation scan)." >&2
  exit 1
fi

WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT
unzip -q "$AAB" -d "$WORKDIR"

LIBS=()
while IFS= read -r -d '' f; do
  LIBS+=("$f")
done < <(find "$WORKDIR" -name 'libapp.so' -print0)

if [[ ${#LIBS[@]} -eq 0 ]]; then
  echo "libapp.so not found under $AAB" >&2
  exit 1
fi

MARKERS=(
  'registerCaptureModule'
  'FilmModePanel'
  'installCaptureHooks'
  'CAPTURE (isolated save)'
  'film_capture_http_io'
  'icom.idleparty.app.capture'
)

MANIFEST="$WORKDIR/base/manifest/AndroidManifest.xml"
if [[ -f "$MANIFEST" ]]; then
  for m in "${MARKERS[@]}"; do
    if strings "$MANIFEST" | grep -Fq "$m"; then
      if [[ "$VERIFY_CAPTURE" == "1" ]]; then
        echo "Capture manifest marker present: $m" >&2
      else
        echo "Release manifest contains capture marker: $m" >&2
        exit 1
      fi
    fi
  done
fi

found=0
for lib in "${LIBS[@]}"; do
  for m in "${MARKERS[@]}"; do
    if strings "$lib" | grep -Fq "$m"; then
      found=1
      if [[ "$VERIFY_CAPTURE" == "1" ]]; then
        echo "Capture lib marker present ($lib): $m" >&2
      else
        echo "Release libapp.so contains capture marker: $m ($lib)" >&2
        exit 1
      fi
    fi
  done
done

if [[ "$VERIFY_CAPTURE" == "1" ]]; then
  if [[ "$found" -eq 0 ]]; then
    echo "Expected capture markers in $AAB but found none." >&2
    exit 1
  fi
  echo "Capture AAB contains expected markers."
  exit 0
fi

if [[ "$found" -eq 1 ]]; then
  exit 1
fi

echo "Release AAB passed capture marker scan (${#LIBS[@]} libapp.so, manifest)."