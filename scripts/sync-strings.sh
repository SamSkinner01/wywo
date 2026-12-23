#!/bin/bash
# Fills each target's String Catalog with the strings its code uses.
# Xcode does this when building in the IDE; this does the same from the command line.
#
# Usage: scripts/sync-strings.sh [derived-data-path]
# Build first, for example:
#   xcodebuild -project WYWO.xcodeproj -scheme WYWO -destination 'generic/platform=iOS Simulator' \
#     -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build
set -euo pipefail
cd "$(dirname "$0")/.."
derived="${1:-build/dd}"
intermediates="$derived/Build/Intermediates.noindex/WYWO.build"

sync() {
    local target="$1" catalog="$2"
    local files=()
    while IFS= read -r file; do files+=(--stringsdata "$file"); done < <(
        find "$intermediates" -path "*/$target.build/Objects-normal/arm64/*.stringsdata" | sort
    )
    if [ ${#files[@]} -eq 0 ]; then
        echo "No strings found for $target. Build first." >&2
        exit 1
    fi
    xcrun xcstringstool sync "$catalog" "${files[@]}"
    echo "$catalog: $(xcrun xcstringstool print "$catalog" | grep -c . || true) keys"
}

sync App App/Localizable.xcstrings
sync ShieldConfigExtension ShieldConfig/Localizable.xcstrings
sync ShieldActionExtension ShieldAction/Localizable.xcstrings
sync MonitorExtension Monitor/Localizable.xcstrings
