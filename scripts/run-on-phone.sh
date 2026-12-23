#!/bin/bash
# Builds the app, installs it on a connected iPhone and opens it.
#
# Usage: scripts/run-on-phone.sh [device-udid]
#
# The first run creates Config/Local.xcconfig (ignored by git) with your Xcode team and a bundle ID
# prefix made from it. Xcode registers the App IDs and the App Group for that team as needed.
# The phone must be paired with this Mac, unlocked, and have Developer Mode on.
set -euo pipefail
cd "$(dirname "$0")/.."

local_config=Config/Local.xcconfig
marker="// Created by scripts/run-on-phone.sh"
derived=build/device

# Picks the team from Xcode's accounts unless you've edited Local.xcconfig yourself (removed the marker line).
# A paid team is preferred: a free Personal Team can't sign Family Controls or NFC tag reading.
if [ ! -f "$local_config" ] || head -1 "$local_config" | grep -qF "$marker"; then
    read -r team free < <(defaults export com.apple.dt.Xcode - 2>/dev/null | python3 -I -c '
import plistlib, sys
teams = plistlib.loads(sys.stdin.buffer.read()).get("IDEProvisioningTeamByIdentifier", {})
found = [t for entries in teams.values() for t in entries if t.get("teamID")]
found.sort(key=lambda t: bool(t.get("isFreeProvisioningTeam")))
print(found[0]["teamID"], int(bool(found[0].get("isFreeProvisioningTeam"))) if found else "")
')
    if [ -z "${team:-}" ]; then
        echo "No development team found. Sign in under Xcode → Settings → Accounts, then run this again." >&2
        exit 1
    fi
    if [ "${free:-0}" = 1 ]; then
        echo "Only a free Personal Team is signed in to Xcode. Apple doesn't let free teams use Family Controls" >&2
        echo "or NFC tag reading, which this app needs. Join the Apple Developer Program, sign in with that" >&2
        echo "account under Xcode → Settings → Accounts, and run this again." >&2
        exit 1
    fi
    prefix="dev.wywo.$(echo "$team" | tr '[:upper:]' '[:lower:]')"
    new_config=$(printf '%s. Ignored by git.\nDEVELOPMENT_TEAM = %s\nBUNDLE_ID_PREFIX = %s\n' "$marker" "$team" "$prefix")
    if [ "$new_config" != "$(cat "$local_config" 2>/dev/null)" ]; then
        printf '%s\n' "$new_config" > "$local_config"
        echo "Wrote $local_config: team $team, bundle IDs under $prefix"
    fi
fi

device="${1:-}"
if [ -z "$device" ]; then
    devices_json=$(mktemp)
    trap 'rm -f "$devices_json"' EXIT
    xcrun devicectl list devices --json-output "$devices_json" >/dev/null
    device=$(python3 -I -c '
import json, sys
devices = json.load(open(sys.argv[1]))["result"]["devices"]
phones = [d for d in devices
          if d.get("hardwareProperties", {}).get("reality") == "physical"
          and d.get("hardwareProperties", {}).get("platform") == "iOS"
          and d.get("connectionProperties", {}).get("pairingState") == "paired"]
print(phones[0]["hardwareProperties"]["udid"] if phones else "")
' "$devices_json")
    if [ -z "$device" ]; then
        echo "No paired iPhone found. Connect it, unlock it and trust this Mac." >&2
        exit 1
    fi
fi

echo "Building for device ${device}…"
mkdir -p "$derived"
log="$derived/last-build.log"
if ! xcodebuild -project WYWO.xcodeproj -scheme WYWO -configuration Debug \
    -destination "id=$device" -derivedDataPath "$derived" \
    -allowProvisioningUpdates build > "$log" 2>&1; then
    grep -E "error:" "$log" | sort -u >&2 || true
    echo "Build failed. Full log: $log" >&2
    exit 1
fi

app="$derived/Build/Products/Debug-iphoneos/WYWO.app"
bundle_id=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$app/Info.plist")

echo "Installing ${bundle_id}…"
xcrun devicectl device install app --device "$device" "$app" >/dev/null
echo "Opening it…"
xcrun devicectl device process launch --device "$device" "$bundle_id" >/dev/null
echo "Done."
