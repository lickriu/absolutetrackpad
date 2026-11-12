#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
configuration="${1:-release}"
if [[ "$configuration" != release && "$configuration" != debug ]]; then
    echo 'Usage: scripts/build-app.sh [release|debug]' >&2
    exit 1
fi
swift build --configuration "$configuration"
binary_dir="$(swift build --configuration "$configuration" --show-bin-path)"
app="$PWD/build/AbsoluteTrackpad.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/Helpers"
cp "$binary_dir/AbsoluteTrackpad" "$app/Contents/MacOS/AbsoluteTrackpad"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
cp "$binary_dir/TrackpadGuard" "$app/Contents/Helpers/TrackpadGuard"
cp THIRD_PARTY_NOTICES.md "$app/Contents/Resources/THIRD_PARTY_NOTICES.md"
codesign --force --sign - "$app/Contents/Helpers/TrackpadGuard"
codesign --force --sign - --identifier com.lickriu.absolutetrackpad "$app"
codesign --verify --strict "$app"
echo "Built $app"
