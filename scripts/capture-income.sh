#!/bin/zsh
set -euo pipefail

MAC_REPO=/Users/marcusi/git/ekonomi-app
SIM_ID=F7D69D49-70F9-49C0-BAE2-9EC263758767
CAPTURE=/tmp/rik-income-capture.png
OUTPUT=${1:-/tmp/rik-income-ready.png}

ssh -o BatchMode=yes -o ConnectTimeout=30 marcusi@10.0.1.107 \
  "cd '$MAC_REPO' && xcodebuild test -scheme Riksdaler -destination 'platform=iOS Simulator,id=$SIM_ID' -only-testing:RiksdalerUITests/RiksdalerIncomeCaptureTests/testCaptureIncomeWhenReady"

scp -o BatchMode=yes -o ConnectTimeout=15 "marcusi@10.0.1.107:$CAPTURE" "$OUTPUT"
