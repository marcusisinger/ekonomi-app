#!/usr/bin/env bash
# Capture the Income tab after the app signals that its content has appeared.
# The simulator can render slowly, so do not use a fixed sleep.
#
# Usage: scripts/capture-income.sh [local-output.png]
set -euo pipefail

MAC=marcusi@10.0.1.107
MAC_REPO=/Users/marcusi/git/ekonomi-app
APP_PATH=/Users/marcusi/Library/Developer/Xcode/DerivedData/Riksdaler-fywqnlevnjbffudaryafjdjlhuez/Build/Products/Debug-iphonesimulator/Riksdaler.app
SIM_ID=F7D69D49-70F9-49C0-BAE2-9EC263758767
BUNDLE=com.isinger.Riksdaler
OUTPUT=${1:-/tmp/rik-income-ready.png}
REMOTE_SSH=(ssh -o BatchMode=yes -o ConnectTimeout=30 "$MAC")

# Install the current Mac build and launch with app console redirected to files.
"${REMOTE_SSH[@]}" "set -e; cd '$MAC_REPO'; \
  xcrun simctl terminate '$SIM_ID' '$BUNDLE' >/dev/null 2>&1 || true; \
  xcrun simctl install '$SIM_ID' '$APP_PATH'; \
  : > /tmp/ek-income.stdout; : > /tmp/ek-income.stderr; \
  xcrun simctl launch --stdout=/tmp/ek-income.stdout --stderr=/tmp/ek-income.stderr \
    '$SIM_ID' '$BUNDLE' -EkReset -EkSeed -EkSkipOnboarding -EkTab 1"

# Wait for the debug readiness hook, not an arbitrary render delay.
if ! "${REMOTE_SSH[@]}" "for attempt in \$(seq 1 90); do \
    if grep -q 'EK_READY income-content' /tmp/ek-income.stdout /tmp/ek-income.stderr 2>/dev/null; then \
      echo 'Income content is ready'; exit 0; \
    fi; sleep 1; \
  done; \
  echo 'Timed out waiting for EK_READY income-content' >&2; \
  tail -40 /tmp/ek-income.stdout /tmp/ek-income.stderr >&2; exit 1"; then
  exit 1
fi

"${REMOTE_SSH[@]}" "xcrun simctl io '$SIM_ID' screenshot /tmp/rik-income-ready.png"
scp -o BatchMode=yes -o ConnectTimeout=15 "$MAC:/tmp/rik-income-ready.png" "$OUTPUT"
echo "Screenshot saved to $OUTPUT"
