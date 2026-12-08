#!/usr/bin/env bash
set -euo pipefail

serial=${1:?Emulator serial is required}
results=${2:?Result directory is required}
mode=${3:?Instrumentation mode is required}
adb="${ANDROID_SDK_ROOT:-${ANDROID_HOME:?Android SDK is required}}/platform-tools/adb"
repo=$(cd "$(dirname "$0")/../.." && pwd)
args=()
class=com.aw.huda.prayer.PrayerDurableLedgerInstrumentedTest

if [[ "$mode" == acceptance ]]; then
  package=com.aw.huda.prayer.test
  acceptance=com.aw.huda.prayer.PrayerDeviceAcceptanceInstrumentedTest
  class+=",$acceptance#a01_deviceCapabilitiesAndPrivateStorage"
  class+=",$acceptance#a03_tenSilentExactAlarmsWithScreenOff"
  class+=",$acceptance#a12_tenOffOccurrencesNeverCreatePlayerOrNotification"
  class+=",$acceptance#a27_ninetyDayRenewalWithRealDatabaseAndAlarmManager"
  "$adb" -s "$serial" install -r -g \
    "$repo/build/huda_notifications/outputs/apk/androidTest/debug/huda_notifications-debug-androidTest.apk"
  "$adb" -s "$serial" shell appops set "$package" SCHEDULE_EXACT_ALARM allow
  args+=(-Pandroid.testInstrumentationRunnerArguments.hudaDeviceAcceptance=true
         -Pandroid.testInstrumentationRunnerArguments.hudaExtendedAcceptance=true)
fi

result=0
(
  cd "$repo/android"
  ANDROID_SERIAL="$serial" ./gradlew --max-workers=2 :huda_notifications:connectedDebugAndroidTest \
    "-Pandroid.testInstrumentationRunnerArguments.class=$class" "${args[@]}"
) || result=$?

mkdir -p "$results"
shopt -s nullglob
for file in "$repo"/build/huda_notifications/outputs/androidTest-results/connected/debug/TEST-*.xml; do
  cp "$file" "$results/"
done
exit "$result"
