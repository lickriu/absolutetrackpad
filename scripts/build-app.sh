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
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary_dir/AbsoluteTrackpad" "$app/Contents/MacOS/AbsoluteTrackpad"
cp Resources/Info.plist "$app/Contents/Info.plist"
codesign --force --sign - --identifier com.lickriu.absolutetrackpad "$app"
codesign --verify --strict "$app"
echo "Built $app"
