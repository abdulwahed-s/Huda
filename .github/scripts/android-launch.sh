#!/usr/bin/env bash
set -euo pipefail

image=${1:?Android SDK system image package is required}
apk=${2:?Path to the debug APK is required}
logs=${3:?Directory for diagnostics is required}
serial="emulator-5554"
sdk_root=${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}
if [[ -z "$sdk_root" ]]; then
  echo "::error::Set ANDROID_SDK_ROOT or ANDROID_HOME to the installed Android SDK."
  exit 1
fi
export ANDROID_HOME="$sdk_root" ANDROID_SDK_ROOT="$sdk_root"
adb="$sdk_root/platform-tools/adb"
emulator="$sdk_root/emulator/emulator"
sdkmanager="$sdk_root/cmdline-tools/latest/bin/sdkmanager"
avdmanager="$sdk_root/cmdline-tools/latest/bin/avdmanager"
for tool in "$adb" "$emulator" "$sdkmanager" "$avdmanager"; do
  if [[ ! -x "$tool" ]]; then
    echo "::error::Required Android SDK tool is missing or not executable: $tool"
    exit 1
  fi
done
mkdir -p "$logs"
{
  "$adb" version
  "$emulator" -version || {
    result=$?
    echo "::error::Android emulator version probe exited with status $result."
    exit "$result"
  }
  echo "Command-line tools version (sdkmanager and avdmanager):"
  "$sdkmanager" --version
} 2>&1 | tee "$logs/sdk-tools.log"

# Invoked by the EXIT trap.
# shellcheck disable=SC2329
collect_and_stop() {
  local result=$1
  if (( result != 0 )); then
    timeout 10s "$adb" devices -l > "$logs/adb-devices.log" 2>&1 || true
    timeout 10s "$adb" -s "$serial" logcat -d > "$logs/logcat-final.log" 2>&1 || true
    for database in /tmp/android-runner/emu-crash-*.db; do
      if [[ -e "$database" ]]; then cp -R "$database" "$logs/" || true; fi
    done
    if [[ -n "${emulator_pid:-}" ]]; then
      if kill -0 "$emulator_pid" 2>/dev/null; then
        ps -p "$emulator_pid" -o pid,stat,rss,command > "$logs/emulator-process.log" || true
      else
        local emulator_result=0
        wait "$emulator_pid" || emulator_result=$?
        printf 'Emulator exited with status %s\n' "$emulator_result" | tee "$logs/emulator-process.log"
      fi
    fi
    sudo -n dmesg | tail -n 100 > "$logs/kernel-tail.log" || true
  fi
  if [[ -n "${logcat_pid:-}" ]]; then kill "$logcat_pid" 2>/dev/null || true; fi
  if [[ -n "${emulator_pid:-}" ]]; then
    timeout 10s "$adb" -s "$serial" emu kill || kill "$emulator_pid" 2>/dev/null || true
  fi
  exit "$result"
}
trap 'collect_and_stop "$?"' EXIT

# avdmanager and the emulator don't agree on a default AVD directory, so
# both read the same explicit one.
export ANDROID_AVD_HOME="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/huda-avd"
mkdir -p "$ANDROID_AVD_HOME"
echo no | "$avdmanager" create avd --force \
  --name huda-ci --package "$image" --device pixel_6 \
  --path "$ANDROID_AVD_HOME/huda-ci.avd"
if ! "$emulator" -list-avds | grep -qx huda-ci; then
  echo "::error::avdmanager did not create huda-ci in $ANDROID_AVD_HOME."
  ls -la "$ANDROID_AVD_HOME" "$HOME/.android" "$HOME/.config/.android" 2>&1 || true
  exit 1
fi
"$adb" start-server
"$emulator" -avd huda-ci -port 5554 \
  -no-window -gpu swiftshader -no-audio -no-boot-anim -no-snapshot \
  > "$logs/emulator.log" 2>&1 &
emulator_pid=$!

deadline=$((SECONDS + 600))
until [[ $(timeout 5s "$adb" -s "$serial" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true) == 1 ]]; do
  if ! kill -0 "$emulator_pid" 2>/dev/null; then
    emulator_result=0
    wait "$emulator_pid" || emulator_result=$?
    unset emulator_pid
    echo "::error::Android emulator exited before boot completed (status $emulator_result)." | tee "$logs/emulator-process.log"
    tail -n 100 "$logs/emulator.log" >&2
    if (( emulator_result != 0 )); then exit "$emulator_result"; fi
    exit 1
  fi
  if (( SECONDS >= deadline )); then
    echo "::error::The Android emulator did not finish booting in 600 seconds."
    tail -n 100 "$logs/emulator.log" >&2
    exit 1
  fi
  sleep 2
done
"$adb" -s "$serial" logcat -v threadtime > "$logs/logcat.log" 2>&1 &
logcat_pid=$!
"$adb" -s "$serial" shell input keyevent 82
for setting in window_animation_scale transition_animation_scale animator_duration_scale; do
  "$adb" -s "$serial" shell settings put global "$setting" 0
done
"$adb" -s "$serial" install -r "$apk"

run_scenario() {
  local scenario=$1 log=$2
  local driver=(flutter drive)
  if [[ "$scenario" == fresh ]]; then driver+=(-v); fi
  # Impeller's OpenGL gradients crash the emulator's SwiftShader, and the whole
  # emulator with it: https://github.com/flutter/flutter/issues/192736.
  driver+=(--no-enable-impeller)
  timeout 20s "$adb" -s "$serial" shell pm clear com.aw.huda &&
    HUDA_EXPECT_LAUNCH_CASE="$scenario" timeout 6m "${driver[@]}" \
      --no-pub -d "$serial" --flavor foss --keep-app-running --use-application-binary="$apk" \
      --target=integration_test/launch_test.dart --driver=test_driver/launch_driver.dart \
      --route="/__huda_test_launch/$scenario" 2>&1 | tee "$log"
}

status=0
summary=${GITHUB_STEP_SUMMARY:-/dev/null}
{
  echo '## Android launch scenarios'
  echo
  echo '| Scenario | Result |'
  echo '| --- | --- |'
} >> "$summary"
for scenario in fresh returning malformed; do
  echo "::group::Android launch ($scenario)"
  if run_scenario "$scenario" "$logs/$scenario.log"; then
    echo "$scenario passed"
    echo "| $scenario | Passed |" >> "$summary"
  elif ! grep -q 'VMServiceFlutterDriver: Connected to Flutter application' "$logs/$scenario.log"; then
    # The driver never attached to the app's VM service, so the test never
    # ran. That is a host/emulator race (seen once on API 29's cold first
    # launch), not an app result. Retry once; a test that ran and failed is
    # never retried.
    echo "::warning::Driver never connected for $scenario; retrying once."
    if run_scenario "$scenario" "$logs/$scenario-retry.log"; then
      echo "$scenario passed on retry"
      echo "| $scenario | Passed after driver reconnect |" >> "$summary"
    else
      echo "::error::Android launch failed for $scenario (after a driver-connect retry)"
      echo "| $scenario | Failed |" >> "$summary"
      status=1
    fi
  else
    echo "::error::Android launch failed for $scenario"
    echo "| $scenario | Failed |" >> "$summary"
    status=1
  fi
  echo "::endgroup::"
done
echo >> "$summary"
if [[ "${HUDA_ANDROID_TEST_MODE:-none}" != none ]]; then
  echo "::group::Android notification instrumentation"
  if ! bash .github/scripts/android-notification-tests.sh \
      "$serial" "$logs/instrumentation" "$HUDA_ANDROID_TEST_MODE"; then
    echo "::error::Android notification instrumentation failed."
    status=1
  fi
  echo "::endgroup::"
fi
exit "$status"
