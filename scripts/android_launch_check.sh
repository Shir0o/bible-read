#!/usr/bin/env bash
# Installs a release APK on an Android emulator and fails unless the app gets
# past launch: the first screen is drawn, App Check started, and the process
# stays alive. Used by release.yml before the Play upload and by
# android-launch-check.yml on pull requests that can break launch.
#
# Usage: scripts/android_launch_check.sh path/to/app-release.apk
set -euo pipefail

apk="$1"
package="com.bibleread.challenge"
first_screen_text="Start Reading"
image="system-images;android-35;google_apis;x86_64"
avd="launch-check"

sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
export PATH="$sdk/cmdline-tools/latest/bin:$sdk/platform-tools:$sdk/emulator:$PATH"
work="$(mktemp -d)"
# avdmanager and the emulator disagree on the default folder on CI runners.
export ANDROID_AVD_HOME="$work/avd"
mkdir -p "$ANDROID_AVD_HOME"
emulator_pid=""

cleanup() {
  adb emu kill >/dev/null 2>&1 || true
  if [ -n "$emulator_pid" ]; then kill "$emulator_pid" >/dev/null 2>&1 || true; fi
  rm -rf "$work"
}
trap cleanup EXIT

fail() {
  echo "::error::Android launch check failed: $1"
  echo "--- text on screen ---"
  screen_text || true
  echo "--- app log ---"
  local uid
  uid="$(adb shell pm list packages -U "$package" | tr -d '\r' | sed -n 's/.*uid://p' | head -n1)"
  adb logcat -d --uid="$uid" 2>/dev/null | grep -v EGL_emulation | head -n 120 || true
  exit 1
}

# Flutter exposes its semantics as content descriptions while uiautomator is
# connected, so the first dump can come back without any text.
screen_text() {
  adb shell uiautomator dump /sdcard/launch-check.xml >/dev/null 2>&1 || return 0
  adb exec-out cat /sdcard/launch-check.xml 2>/dev/null \
    | grep -oE '(text|content-desc)="[^"]+"' | sort -u || true
}

echo "Installing the emulator..."
yes 2>/dev/null | sdkmanager --licenses >/dev/null 2>&1 || true
sdkmanager --install "emulator" "platform-tools" "$image" >"$work/sdk.log" 2>&1 \
  || { tail -n 30 "$work/sdk.log"; exit 1; }
echo no | avdmanager create avd --force --name "$avd" --package "$image" \
  --device pixel_6 >/dev/null

echo "Booting the emulator..."
emulator -avd "$avd" -no-window -no-audio -no-boot-anim -no-snapshot \
  -gpu swiftshader_indirect -memory 3072 >"$work/emulator.log" 2>&1 &
emulator_pid=$!
booted=""
for _ in $(seq 1 100); do
  if [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ]; then
    booted=1
    break
  fi
  kill -0 "$emulator_pid" 2>/dev/null || break
  sleep 3
done
if [ -z "$booted" ]; then
  tail -n 40 "$work/emulator.log"
  echo "::error::The emulator did not boot, so the app was not checked."
  exit 1
fi
for scale in window_animation_scale transition_animation_scale animator_duration_scale; do
  adb shell settings put global "$scale" 0
done

echo "Launching the app..."
# -g grants the notification permission, so its dialog can't cover the app.
adb install -g "$apk"
adb logcat -c || true
adb shell am start -W -n "$package/.MainActivity"

shown=""
deadline=$((SECONDS + 90))
while [ "$SECONDS" -lt "$deadline" ]; do
  if screen_text | grep -qF "$first_screen_text"; then
    shown=1
    break
  fi
  sleep 3
done
[ -n "$shown" ] || fail "the first screen never appeared."

# A crash just after the first frame still counts as a failed launch.
sleep 10
adb shell pidof "$package" >/dev/null || fail "the app closed after launch."
adb logcat -d | grep -F 'App Check activated' >/dev/null \
  || fail "App Check did not start, so the server would refuse this build."

echo "The app opened, showed \"$first_screen_text\" and started App Check."
