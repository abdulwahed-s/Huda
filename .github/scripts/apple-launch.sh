#!/usr/bin/env bash
set -euo pipefail

device=${1:?Flutter device ID is required}
app=${2:?Path to the built app is required}
status=0
for scenario in fresh returning malformed; do
  echo "::group::Launch ($scenario)"
  if SIMCTL_CHILD_HUDA_LAUNCH_CASE="$scenario" HUDA_LAUNCH_CASE="$scenario" \
    HUDA_EXPECT_LAUNCH_CASE="$scenario" flutter drive --no-pub -d "$device" \
      --use-application-binary="$app" --target=integration_test/launch_test.dart \
      --driver=test_driver/launch_driver.dart; then
    echo "$scenario passed"
  else
    echo "::error::Launch failed for $scenario"
    status=1
  fi
  echo "::endgroup::"
done
exit "$status"
