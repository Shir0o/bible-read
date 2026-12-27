#!/bin/sh
# Xcode Cloud / CI bootstrap: materialize Flutter + CocoaPods state that
# xcodebuild needs before it resolves packages or runs build phases.
#
# The Runner target's "[CI] Bootstrap Flutter" build phase invokes this for
# plain Xcode builds; Xcode Cloud runs it automatically after cloning when it
# exists and is executable. `flutter pub get` MUST run first: it regenerates
# ios/Flutter/ephemeral/Packages/FlutterGeneratedPluginSwiftPackage
# (gitignored), the local Swift package Xcode resolves before any build phase.
# Without it, archives fail with:
#   Could not resolve package dependencies: ... FlutterGeneratedPluginSwiftPackage
#   doesn't exist in file system

set -e

# Retry transient network steps (git clone, flutter pub get/precache, pod install)
# with 5s/10s backoff so a single TLS or CDN hiccup does not fail Xcode Cloud.
retry() {
  attempt=1
  max_attempts=3
  while true; do
    if "$@"; then
      return 0
    fi
    if [ "${attempt}" -ge "${max_attempts}" ]; then
      echo "error: command failed after ${max_attempts} attempts: $*" >&2
      return 1
    fi
    delay=$((attempt * 5))
    echo "warning: attempt ${attempt}/${max_attempts} failed, retrying in ${delay}s: $*" >&2
    sleep "${delay}"
    attempt=$((attempt + 1))
  done
}

clone_flutter() {
  rm -rf "${FLUTTER_INSTALL_DIR}"
  git clone --depth 1 -b stable https://github.com/flutter/flutter.git "${FLUTTER_INSTALL_DIR}"
}

if [ -n "${SKIP_CI_BOOTSTRAP:-}" ]; then
  echo "[CI] Flutter bootstrap: skipped (SKIP_CI_BOOTSTRAP is set)"
  exit 0
fi

# CocoaPods (Ruby) errors on non-UTF-8 locales; default when unset.
export LANG="${LANG:-en_US.UTF-8}"
export LC_ALL="${LC_ALL:-en_US.UTF-8}"

# Repository root: Xcode Cloud exports CI_PRIMARY_REPOSITORY_PATH; otherwise
# derive from this script's own location (ci_scripts/ or ios/ci_scripts/).
if [ -n "${CI_PRIMARY_REPOSITORY_PATH:-}" ] && [ -d "${CI_PRIMARY_REPOSITORY_PATH}" ]; then
  REPO_ROOT="${CI_PRIMARY_REPOSITORY_PATH}"
else
  SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
  if [ -f "${SCRIPT_DIR}/../pubspec.yaml" ]; then
    REPO_ROOT="$(CDPATH= cd -- "${SCRIPT_DIR}/.." && pwd)"
  elif [ -f "${SCRIPT_DIR}/../../pubspec.yaml" ]; then
    REPO_ROOT="$(CDPATH= cd -- "${SCRIPT_DIR}/../.." && pwd)"
  else
    REPO_ROOT="$(pwd)"
  fi
fi

# Locate the Flutter SDK: honor FLUTTER_ROOT / PATH, then common install paths.
FLUTTER_BIN=""
if [ -n "${FLUTTER_ROOT:-}" ] && [ -x "${FLUTTER_ROOT}/bin/flutter" ]; then
  FLUTTER_BIN="${FLUTTER_ROOT}/bin/flutter"
elif command -v flutter >/dev/null 2>&1; then
  FLUTTER_BIN="$(command -v flutter)"
else
  for candidate in \
    "${HOME}/flutter/bin/flutter" \
    "/opt/flutter/bin/flutter" \
    "/usr/local/flutter/bin/flutter" \
    "/Volumes/workspace/flutter/bin/flutter"
  do
    if [ -x "${candidate}" ]; then
      FLUTTER_BIN="${candidate}"
      break
    fi
  done
fi

if [ -z "${FLUTTER_BIN}" ]; then
  # Last resort for environments without a preinstalled Flutter SDK (e.g.
  # Xcode Cloud with no FLUTTER_ROOT workflow variable): install the stable
  # channel to $HOME/flutter. The later `flutter pub get` writes FLUTTER_ROOT
  # into ios/Flutter/Generated.xcconfig, which the Podfile and
  # xcode_backend.sh read, so xcodebuild phases find it without PATH changes.
  # Matches the Flutter channel used by .github/workflows/ci.yml.
  echo "[CI] Flutter bootstrap: flutter not found; installing stable channel to \${HOME}/flutter"
  if ! command -v git >/dev/null 2>&1; then
    echo "error: git not found; cannot install Flutter. Export FLUTTER_ROOT in the Xcode Cloud workflow environment instead." >&2
    exit 1
  fi
  FLUTTER_INSTALL_DIR="${HOME}/flutter"
  if [ ! -d "${FLUTTER_INSTALL_DIR}/.git" ]; then
    retry clone_flutter
  fi
  FLUTTER_BIN="${FLUTTER_INSTALL_DIR}/bin/flutter"
fi

cd "${REPO_ROOT}"
echo "[CI] Flutter bootstrap: ${FLUTTER_BIN} pub get"
retry "${FLUTTER_BIN}" pub get

echo "[CI] Flutter bootstrap: ${FLUTTER_BIN} precache --ios"
retry "${FLUTTER_BIN}" precache --ios

# Remaining plugins (permission_handler_apple, vibration) still use CocoaPods;
# keep the Pods sandbox in sync when CocoaPods is available.
if [ -f "ios/Podfile" ] && command -v pod >/dev/null 2>&1; then
  echo "[CI] Flutter bootstrap: pod install"
  (cd ios && retry pod install)
elif [ -f "ios/Podfile" ]; then
  echo "warning: CocoaPods not found; skipping pod install. Prepare the Pods sandbox in the Xcode Cloud workflow if pods are required." >&2
fi
