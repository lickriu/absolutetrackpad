#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

architecture="${1:-universal}"
if [[ "$architecture" != universal && "$architecture" != arm64 && "$architecture" != x86_64 ]]; then
    echo 'Usage: scripts/package-dmg.sh [universal|arm64|x86_64]' >&2
    exit 1
fi
if [[ -n "${AT_NOTARY_PROFILE:-}" && "${AT_SIGNING_IDENTITY:--}" == - ]]; then
    echo 'Notarization requires AT_SIGNING_IDENTITY to name a Developer ID Application certificate.' >&2
    exit 1
fi

output="$PWD/build"
app_output="$output/distribution-$architecture"
AT_APP_OUTPUT_DIR="$app_output" scripts/build-app.sh release "$architecture"
app="$app_output/AbsoluteTrackpad.app"
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")"
stem="AbsoluteTrackpad-$version-$architecture"
dmg="$output/$stem.dmg"
zip="$output/$stem.app.zip"
stage="$(mktemp -d "$output/dmg-stage.XXXXXX")"
cleanup() { rm -rf "$stage"; }
trap cleanup EXIT

# Staple the app before copying it into the DMG, so the installed copy also
# carries its ticket. This branch runs only with an explicitly chosen profile.
if [[ -n "${AT_NOTARY_PROFILE:-}" ]]; then
    ditto -c -k --sequesterRsrc --keepParent "$app" "$stage/notarization.zip"
    xcrun notarytool submit "$stage/notarization.zip" --keychain-profile "$AT_NOTARY_PROFILE" --wait
    xcrun stapler staple "$app"
    rm "$stage/notarization.zip"
fi

ditto "$app" "$stage/AbsoluteTrackpad.app"
ln -s /Applications "$stage/Applications"
cp Resources/Install.txt "$stage/Read Me.txt"
cp Resources/AppIcon.icns "$stage/.VolumeIcon.icns"
if command -v SetFile >/dev/null 2>&1; then SetFile -a C "$stage"; fi

hdiutil create -quiet -ov -volname "AbsoluteTrackpad $version" -srcfolder "$stage" -fs HFS+ -format UDZO -imagekey zlib-level=9 "$dmg"
if [[ "${AT_SIGNING_IDENTITY:--}" != - ]]; then codesign --force --sign "$AT_SIGNING_IDENTITY" --timestamp "$dmg"; fi
if [[ -n "${AT_NOTARY_PROFILE:-}" ]]; then
    xcrun notarytool submit "$dmg" --keychain-profile "$AT_NOTARY_PROFILE" --wait
    xcrun stapler staple "$dmg"
    xcrun stapler validate "$dmg"
fi
hdiutil verify "$dmg"
ditto -c -k --sequesterRsrc --keepParent "$app" "$zip"
(
    cd "$output"
    shasum -a 256 "$stem.dmg" "$stem.app.zip" > "$stem.SHA256SUMS.txt"
)
echo "Installer: $dmg"
echo "App archive: $zip"
if [[ -z "${AT_NOTARY_PROFILE:-}" ]]; then
    echo 'Developer preview: not Apple-notarized. macOS may block first launch.'
fi
