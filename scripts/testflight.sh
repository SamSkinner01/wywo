#!/bin/bash
# Archives a Release build and uploads it to App Store Connect for TestFlight.
#
# Usage: scripts/testflight.sh [--check]
#
#   --check  Sign for the App Store and export the .ipa to build/testflight/export without uploading.
#            Use it to find out whether signing works (the Family Controls distribution entitlement,
#            certificates, profiles) before sending anything to Apple.
#
# Needs Config/Local.xcconfig (scripts/run-on-phone.sh makes it), Xcode signed in to the team as an
# Admin or Account Holder, the app's record in App Store Connect for the main bundle ID, and Apple's
# approval of the Family Controls distribution entitlement for all four bundle IDs.
#
# The build number is the number of commits on HEAD, so a build maps to a commit and a later commit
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
if [ "${1:-}" = "--check" ]; then
    destination=export
elif [ -n "${1:-}" ]; then
    echo "Usage: scripts/testflight.sh [--check]" >&2
    exit 2
fi

build=$(git rev-list --count HEAD)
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

echo "== Archiving build $build ($(git rev-parse --short HEAD))"
xcodebuild -project WYWO.xcodeproj -scheme WYWO -configuration Release \
    -destination 'generic/platform=iOS' -derivedDataPath build/release \
    -archivePath "$out/WYWO.xcarchive" -allowProvisioningUpdates \
    CURRENT_PROJECT_VERSION="$build" archive -quiet

if [ "$destination" = upload ]; then
    echo "== Uploading to App Store Connect"
else
    echo "== Signing for the App Store, without uploading"
fi
xcodebuild -exportArchive -archivePath "$out/WYWO.xcarchive" \
    -exportOptionsPlist "$out/ExportOptions.plist" -exportPath "$out/export" \
    -allowProvisioningUpdates

if [ "$destination" = upload ]; then
    echo "Uploaded build $build. It shows in App Store Connect under TestFlight once Apple has processed it."
else
    echo "Signed. The .ipa is in $out/export. Nothing was uploaded."
fi
