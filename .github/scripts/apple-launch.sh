#!/usr/bin/env bash
set -euo pipefail

device=${1:?Flutter device ID is required}
app=${2:?Path to the built app is required}
status=0
for scenario in fresh returning malformed; do
  echo "::group::Launch ($scenario)"
  started=$SECONDS
  driver=(flutter drive --no-pub -d "$device" --use-application-binary="$app"
    --target=integration_test/launch_test.dart --driver=test_driver/launch_driver.dart)
  if [[ "$device" == macos ]]; then
    driver=(env "HUDA_LAUNCH_CASE=$scenario" "${driver[@]}")
  else
    driver+=(--route="/__huda_test_launch/$scenario")
  fi
  if HUDA_EXPECT_LAUNCH_CASE="$scenario" "${driver[@]}"; then
    echo "$scenario passed in $((SECONDS - started))s"
  else
    echo "::error::Launch failed for $scenario after $((SECONDS - started))s"
    status=1
  fi
  echo "::endgroup::"
done
exit "$status"
