#!/usr/bin/env bash
# Install Android platform, build-tools, and pinned NDK for CI (sdkmanager retry on zip flakes).
set -euo pipefail

NDK_VERSION="${NDK_VERSION:-28.2.13676358}"
ANDROID_PLATFORM="${ANDROID_PLATFORM:-android-36}"
BUILD_TOOLS="${BUILD_TOOLS:-36.0.0}"

android_home="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-/usr/local/lib/android/sdk}}"
export ANDROID_HOME="$android_home"
export ANDROID_SDK_ROOT="$android_home"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=sdkmanager_install_retry.sh
source "${SCRIPT_DIR}/sdkmanager_install_retry.sh"

packages=(
  "platforms;${ANDROID_PLATFORM}"
  "build-tools;${BUILD_TOOLS}"
  "ndk;${NDK_VERSION}"
)

sdk_packages_ready() {
  local platform_dir="${android_home}/platforms/${ANDROID_PLATFORM}"
  local build_tools_dir="${android_home}/build-tools/${BUILD_TOOLS}"
  local ndk_dir="${android_home}/ndk/${NDK_VERSION}"
  [[ -d "$platform_dir" && -d "$build_tools_dir" && -d "$ndk_dir" && -f "$ndk_dir/source.properties" ]]
}

if sdk_packages_ready; then
  echo "Android SDK packages already present."
elif ! sdkmanager_install_retry "$android_home" "$NDK_VERSION" "${packages[@]}"; then
  if ! sdk_packages_ready; then
    echo "sdkmanager install failed after 3 attempts." >&2
    exit 1
  fi
  echo "sdkmanager exited non-zero but SDK paths look complete; continuing." >&2
fi

if ! sdk_packages_ready; then
  echo "Android SDK packages missing after install." >&2
  exit 1
fi

if [[ -n "${GITHUB_ENV:-}" ]]; then
  echo "ANDROID_SDK_ROOT=${android_home}" >>"$GITHUB_ENV"
  echo "ANDROID_HOME=${android_home}" >>"$GITHUB_ENV"
fi

echo "Android SDK ready: platform ${ANDROID_PLATFORM}, build-tools ${BUILD_TOOLS}, NDK ${NDK_VERSION}"