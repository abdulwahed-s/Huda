#!/usr/bin/env bash
set -euo pipefail

device=${1:?Flutter device ID is required}
app=${2:?Path to the built app is required}
# A healthy scenario finishes in under 90 seconds. Without a limit, a driver
# that never attaches to the VM service stalls until the job's own timeout.
limit=${HUDA_LAUNCH_SCENARIO_SECONDS:-360}
logs=${RUNNER_TEMP:-${TMPDIR:-/tmp}}/huda-apple-launch
mkdir -p "$logs"

# macOS ships no `timeout`, so a background watchdog stops the driver (and
# its children) once the limit passes.
run_limited() {
  local log=$1; shift
  "$@" > >(tee "$log") 2>&1 &
  local pid=$!
  (
    # Sleep in the background so cancelling the watchdog interrupts it at once.
    nap=
    trap '[[ -n "$nap" ]] && kill "$nap" 2>/dev/null; exit 0' TERM
    sleep "$limit" & nap=$!; wait "$nap"
    echo "::warning::Stopping the driver after ${limit}s."
    pkill -TERM -P "$pid" 2>/dev/null || true
    kill -TERM "$pid" 2>/dev/null || true
    sleep 10 & nap=$!; wait "$nap"
    pkill -KILL -P "$pid" 2>/dev/null || true
    kill -KILL "$pid" 2>/dev/null || true
  ) &
  local watchdog=$!
  local result=0
  wait "$pid" || result=$?
  kill "$watchdog" 2>/dev/null || true
  wait "$watchdog" 2>/dev/null || true
  sleep 1 # let tee drain before the log is inspected
  return "$result"
}

stop_app() {
  if [[ "$device" == macos ]]; then
    pkill -f "$app/Contents/MacOS/" 2>/dev/null || true
  else
    xcrun simctl terminate "$device" com.aw.huda 2>/dev/null || true
  fi
}

run_scenario() {
  local scenario=$1 log=$2
  local driver=(flutter drive --no-pub -d "$device" --use-application-binary="$app"
    --target=integration_test/launch_test.dart --driver=test_driver/launch_driver.dart)
  if [[ "$device" == macos ]]; then
    driver=(env "HUDA_LAUNCH_CASE=$scenario" "${driver[@]}")
  else
    driver+=(--route="/__huda_test_launch/$scenario")
  fi
  HUDA_EXPECT_LAUNCH_CASE="$scenario" run_limited "$log" "${driver[@]}"
}

status=0
for scenario in fresh returning malformed; do
  echo "::group::Launch ($scenario)"
  started=$SECONDS
  if run_scenario "$scenario" "$logs/$scenario.log"; then
    echo "$scenario passed in $((SECONDS - started))s"
  elif ! grep -q 'VMServiceFlutterDriver: Connected to Flutter application' "$logs/$scenario.log"; then
    # The driver never attached, so the test never ran: a host/simulator
    # race, not an app result. Retry once; each scenario reseeds its own
    # storage. A test that ran and failed is never retried.
    echo "::warning::Driver never connected for $scenario after $((SECONDS - started))s; retrying once."
    stop_app
    started=$SECONDS
    if run_scenario "$scenario" "$logs/$scenario-retry.log"; then
      echo "$scenario passed on retry in $((SECONDS - started))s"
    else
      echo "::error::Launch failed for $scenario after a driver-connect retry ($((SECONDS - started))s)"
      status=1
    fi
  else
    echo "::error::Launch failed for $scenario after $((SECONDS - started))s"
    status=1
  fi
  stop_app
  echo "::endgroup::"
done
exit "$status"
