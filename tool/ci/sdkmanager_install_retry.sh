#!/usr/bin/env bash
# Shared sdkmanager install with retries for CI archive flakes (ZipFile unknown archive).
# Source from other tool/ci scripts; do not run directly.
set -euo pipefail

_ci_find_sdkmanager() {
  local sdk_root="$1"
  local candidate
  for candidate in \
    "${sdk_root}/cmdline-tools/latest/bin/sdkmanager" \
    "${sdk_root}/cmdline-tools/bin/sdkmanager" \
    "${sdk_root}/tools/bin/sdkmanager"; do
    if [[ -x "$candidate" ]]; then
      echo "$candidate"
      return 0
    fi
  done
  echo "sdkmanager not found under ${sdk_root}" >&2
  return 1
}

_ci_sdk_output_looks_corrupt() {
  local output="$1"
  grep -qiE 'ZipFile|unknown archive|EOFException|java\.util\.zip' <<<"$output"
}

# sdkmanager_install_retry SDK_ROOT NDK_VERSION pkg [pkg...]
# NDK_VERSION may be empty; when set, partial ndk/NDK_VERSION is removed on corrupt failures.
sdkmanager_install_retry() {
  local sdk_root="$1"
  local ndk_version="$2"
  shift 2
  local packages=("$@")

  local sm
  sm="$(_ci_find_sdkmanager "$sdk_root")"

  set +o pipefail
  yes | "$sm" --sdk_root="$sdk_root" --licenses >/dev/null 2>&1 || true
  set -o pipefail

  local attempt output rc pause log
  for attempt in 1 2 3; do
    echo "sdkmanager install (attempt ${attempt}/3): ${packages[*]}"
    log="$(mktemp)"
    set +o pipefail
    set +e
    yes | "$sm" --sdk_root="$sdk_root" --install "${packages[@]}" 2>&1 | tee "$log"
    rc=${PIPESTATUS[1]}
    set -e
    set -o pipefail
    output="$(cat "$log")"
    rm -f "$log"
    if [[ $rc -eq 0 ]]; then
      return 0
    fi
    if _ci_sdk_output_looks_corrupt "$output"; then
      echo "Corrupt archive reported; cleaning partial SDK dirs before retry..." >&2
      if [[ -n "$ndk_version" ]]; then
        rm -rf "${sdk_root}/ndk/${ndk_version}" 2>/dev/null || true
      fi
      rm -rf "${sdk_root}/.temp" "${sdk_root}/.downloadIntermediates" 2>/dev/null || true
    fi
    if [[ "$attempt" -lt 3 ]]; then
      pause=$((attempt * 12))
      echo "Retrying in ${pause}s..." >&2
      sleep "$pause"
    fi
  done
  return 1
}