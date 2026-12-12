#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
configuration="${1:-release}"
architecture="${2:-native}"
if [[ "$configuration" != release && "$configuration" != debug ]]; then
    echo 'Usage: scripts/build-app.sh [release|debug] [native|universal|arm64|x86_64]' >&2
    exit 1
fi
case "$architecture" in
    native) architectures=() ;;
    universal) architectures=(arm64 x86_64) ;;
    arm64|x86_64) architectures=("$architecture") ;;
    *) echo "Unsupported architecture: $architecture" >&2; exit 1 ;;
esac
binary_dirs=()
build_flags=(--configuration "$configuration")
if [[ "$configuration" == release ]]; then
    # Optimize the packaged executables while keeping safety checks enabled.
    build_flags+=(-Xswiftc -Osize -Xcc -Os)
fi
if [[ "$architecture" == native ]]; then
    swift build "${build_flags[@]}"
    binary_dirs+=("$(swift build --configuration "$configuration" --show-bin-path)")
else
    for target_arch in "${architectures[@]}"; do
        scratch="$PWD/.build/distribution-$target_arch"
        swift build "${build_flags[@]}" --arch "$target_arch" --scratch-path "$scratch"
        binary_dirs+=("$(swift build --configuration "$configuration" --arch "$target_arch" --scratch-path "$scratch" --show-bin-path)")
    done
fi
app="${AT_APP_OUTPUT_DIR:-$PWD/build}/AbsoluteTrackpad.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/Helpers"
for product in AbsoluteTrackpad TrackpadGuard; do
    destination="$app/Contents/MacOS/$product"
    if [[ "$product" == TrackpadGuard ]]; then destination="$app/Contents/Helpers/$product"; fi
    if [[ "$architecture" == universal ]]; then
        xcrun lipo -create "${binary_dirs[0]}/$product" "${binary_dirs[1]}/$product" -output "$destination"
    else
        cp "${binary_dirs[0]}/$product" "$destination"
    fi
    if [[ "$configuration" == release ]]; then
        # Keep the full debug information in .build, strip only the copy we sign.
        xcrun strip -no_code_signature_warning "$destination"
    fi
done
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
cp THIRD_PARTY_NOTICES.md "$app/Contents/Resources/THIRD_PARTY_NOTICES.md"
signing_identity="${AT_SIGNING_IDENTITY:--}"
signing_options=(--force --sign "$signing_identity")
if [[ "$signing_identity" != - ]]; then signing_options+=(--options runtime --timestamp); fi
codesign "${signing_options[@]}" "$app/Contents/Helpers/TrackpadGuard"
codesign "${signing_options[@]}" --identifier com.lickriu.absolutetrackpad "$app"
codesign --verify --deep --strict "$app"
echo "Built $app"
