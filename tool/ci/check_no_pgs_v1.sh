#!/usr/bin/env bash
# Fail if the Android release classpath pulls in the Play Games Services v1 SDK.
#
# Google shuts down Play Games Services v1 in May 2027
# (https://developer.android.com/games/pgs/deprecation). The app and the
# games_services plugin use play-services-games-v2 only. The v1 artifact is
# com.google.android.gms:play-services-games (no -v2 suffix); if a plugin
# upgrade ever drags it back in, sign-in and leaderboards would stop working
# in production once v1 traffic is blocked.
#
# Run from android/ after `flutter pub get` (needs local.properties):
#   bash ../tool/ci/check_no_pgs_v1.sh
# Optional: GRADLE=./gradlew CONFIG=prodReleaseRuntimeClasspath
set -euo pipefail

GRADLE="${GRADLE:-gradle}"
CONFIG="${CONFIG:-prodReleaseRuntimeClasspath}"

out="$(mktemp)"
trap 'rm -f "$out"' EXIT
"$GRADLE" :app:dependencies --configuration "$CONFIG" --no-daemon -q >"$out"

echo "Play services artifacts on $CONFIG:"
grep -oE 'com\.google\.android\.gms:play-services-[a-z0-9-]+:[^ ]+' "$out" | sort -u || true

if ! grep -qE 'com\.google\.android\.gms:play-services-games-v2:' "$out"; then
  echo "::error::play-services-games-v2 missing from $CONFIG; is the dependency report empty?" >&2
  exit 1
fi

if grep -nE 'com\.google\.android\.gms:play-services-games:' "$out"; then
  echo "::error::Play Games Services v1 (play-services-games) is on $CONFIG. v1 shuts down May 2027; use play-services-games-v2 only." >&2
  exit 1
fi

echo "OK: only Play Games Services v2 on $CONFIG."
