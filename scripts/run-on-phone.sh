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
        # Xcode's saved list can still say "Personal Team" after the account joins the Developer Program,
        # so try anyway: Apple's answer below is the one that counts.
        echo "Note: Xcode lists team $team as a free Personal Team. If you've joined the Apple Developer" >&2
        echo "Program, that list is often out of date. Trying anyway." >&2
    fi
    # App IDs are registered under this prefix on first build. Bundle IDs made while a team was still free
    # can't take Family Controls later, hence app. rather than the dev. prefix used before.
    prefix="app.wywo.$(echo "$team" | tr '[:upper:]' '[:lower:]')"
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
    if grep -qE "program membership|Personal development teams" "$log"; then
        echo "Apple says this team can't use Family Controls or NFC yet. That needs an active Apple Developer" >&2
        echo "Program membership: check developer.apple.com/account, then run this again." >&2
    fi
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
