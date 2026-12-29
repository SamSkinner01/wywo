#!/bin/zsh
# Captures the app screens the App Store screenshots and videos are made from, using the DEBUG sample launches.
# Builds the app for the booted simulator (an iPhone 18 Pro, 1206 × 2622), installs it, and writes the
# screens to build/marketing/raw/. Nothing here is committed.
#
# Seed 5 sends Walt on the trip and brings his letter back, as the captions say. Where he goes is the place of
# the day the screens are captured, so look at them before rendering.
#
#   marketing/screenshots/capture.sh
set -euo pipefail
cd "$(dirname "$0")/../.."

raw=build/marketing/raw
mkdir -p $raw
bundle=app.whileyouwereout

xcodebuild -project WYWO.xcodeproj -scheme WYWO -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -derivedDataPath build/sim CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual build -quiet
xcrun simctl install booted build/sim/Build/Products/Debug-iphonesimulator/WYWO.app
xcrun simctl status_bar booted override --time 9:41 --batteryLevel 100 --batteryState charged \
  --cellularBars 4 --wifiBars 3

# shot <name> <seconds to settle> <launch arguments…>
shot() {
  local name=$1 settle=$2; shift 2
  xcrun simctl launch --terminate-running-process booted $bundle "$@" >/dev/null
  sleep $settle
  xcrun simctl io booted screenshot $raw/$name.png >/dev/null 2>&1
  print "  $name"
}

shot out 5 -sample out -sampleSeed 5
shot letter 5 -sample return -sampleSeed 5
shot postcard 5 -sample return -samplePage postcard -sampleSeed 5 -sampleScroll 0.6
shot stamped 7 -sample return -samplePage stamped -sampleSeed 5
shot passport 5 -sample passport -sampleSeed 5
shot back-tag 5 -sample back -sampleRule nfcTag -sampleKeys YES -sampleSeed 5
shot goout 5 -sample passport -sampleRoute goOut -sampleWebsites YES -sampleKeys YES -manualUnlockRule nfcTag
shot who 5 -sample passport -sampleRoute who
