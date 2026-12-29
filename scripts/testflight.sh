#!/bin/bash
# Archives a Release build and uploads it to App Store Connect.
#
# Usage: scripts/testflight.sh [--for-review] [--check]
#
#   (none)        A build for TestFlight. It's compiled with TESTFLIGHT, so Settings offers For testing.
#                 Its build number is the number of commits on HEAD, such as 90.
#   --for-review  The build to submit to App Review: the same commit without For testing, since App Review
#                 runs apps in the same sandbox as TestFlight. Its build number gets ".1", such as 90.1.
#                 App Store Connect takes only build numbers higher than the last one uploaded for the
#                 version, so upload a commit's TestFlight build first, or none.
#   --check       Sign for the App Store and export the .ipa to build/testflight/export without uploading.
#                 Use it to find out whether signing works (the Family Controls distribution entitlement,
#                 certificates, profiles) before sending anything to Apple.
#
# Needs Config/Local.xcconfig (scripts/run-on-phone.sh makes it), Xcode signed in to the team as an
# Admin or Account Holder, the app's record in App Store Connect for the main bundle ID, and Apple's
# approval of the Family Controls distribution entitlement for all four bundle IDs.
#
# The build number comes from the number of commits on HEAD, so a build maps to a commit and a later commit
# always uploads a higher build. Run it from a clean tree.
set -euo pipefail
cd "$(dirname "$0")/.."

if [ ! -f Config/Local.xcconfig ]; then
    echo "No Config/Local.xcconfig. Run scripts/run-on-phone.sh once to make it." >&2
    exit 1
fi
if [ -n "$(git status --porcelain)" ]; then
    echo "Commit or stash your changes first, so the build matches a commit." >&2
    exit 1
fi

destination=upload
review=no
for arg in "$@"; do
    case "$arg" in
        --check) destination=export ;;
        --for-review) review=yes ;;
        *) echo "Usage: scripts/testflight.sh [--for-review] [--check]" >&2; exit 2 ;;
    esac
done

build=$(git rev-list --count HEAD)
if [ "$review" = yes ]; then
    build="$build.1"
    conditions='$(inherited)'
    kind="for App Review, without For testing"
else
    conditions='$(inherited) TESTFLIGHT'
    kind="for TestFlight, with For testing"
fi
out=build/testflight
rm -rf build/testflight
mkdir -p "$out"

cat > "$out/ExportOptions.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>method</key>
	<string>app-store-connect</string>
	<key>destination</key>
	<string>$destination</string>
	<key>signingStyle</key>
	<string>automatic</string>
	<key>manageAppVersionAndBuildNumber</key>
	<false/>
	<key>uploadSymbols</key>
	<true/>
</dict>
</plist>
EOF

echo "== Archiving build $build ($(git rev-parse --short HEAD)), $kind"
xcodebuild -project WYWO.xcodeproj -scheme WYWO -configuration Release \
    -destination 'generic/platform=iOS' -derivedDataPath build/release \
    -archivePath "$out/WYWO.xcarchive" -allowProvisioningUpdates \
    CURRENT_PROJECT_VERSION="$build" SWIFT_ACTIVE_COMPILATION_CONDITIONS="$conditions" archive -quiet

if [ "$destination" = upload ]; then
    echo "== Uploading to App Store Connect"
else
    echo "== Signing for the App Store, without uploading"
fi
xcodebuild -exportArchive -archivePath "$out/WYWO.xcarchive" \
    -exportOptionsPlist "$out/ExportOptions.plist" -exportPath "$out/export" \
    -allowProvisioningUpdates

if [ "$destination" = upload ]; then
    echo "Uploaded build $build, $kind. It shows in App Store Connect under TestFlight once Apple has processed it."
else
    echo "Signed. The .ipa is in $out/export. Nothing was uploaded."
fi
