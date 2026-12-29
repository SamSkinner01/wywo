#!/bin/zsh
# What CI runs, and what to run before pushing: Core's tests on the Mac and on an iOS simulator, debug and release
# builds of the app and its three extensions without signing, and the documentation site, where a broken link is
# an error. The release build catches code that only compiles with DEBUG, such as sample data and developer mode.
# Uses the newest iPhone simulator this Mac has.
set -euo pipefail
cd "$(dirname "$0")/.."

simulator=$(xcrun simctl list devices available -j | python3 -I -c '
import json, sys
devices = json.load(sys.stdin)["devices"]
for runtime in sorted(devices, reverse=True):
    if "iOS" in runtime:
        for device in devices[runtime]:
            if device["name"].startswith("iPhone"):
                print(device["udid"]); sys.exit()
sys.exit("No iPhone simulator found. Add one in Xcode, under Settings, Components.")
')

echo "== Core tests on the Mac"
(cd Core && swift test)

echo "== Core tests on an iOS simulator ($simulator)"
(cd Core && xcodebuild test -scheme Core -destination "id=$simulator" -quiet)

echo "== App and extensions"
xcodebuild -project WYWO.xcodeproj -scheme WYWO -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/ci CODE_SIGNING_ALLOWED=NO -quiet build

echo "== App and extensions, release"
xcodebuild -project WYWO.xcodeproj -scheme WYWO -configuration Release -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/ci-release CODE_SIGNING_ALLOWED=NO -quiet build

echo "== Documentation"
scripts/build-docs.sh

echo "All passed."
