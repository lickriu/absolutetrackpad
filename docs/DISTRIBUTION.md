# Distributing AbsoluteTrackpad

## User installation

1. Download the DMG and open it.
2. Drag **AbsoluteTrackpad.app** onto the **Applications** shortcut.
3. Eject the DMG and open the app from Applications.
4. Find **AT** in the menu bar. Click its **Off** or **On** item to change modes.
5. Open Settings to configure mapping and grant Accessibility access. Newer macOS versions label this permission **Device Control and Data Access**.

There is no compilation step and no Xcode or terminal requirement for users. The app starts Off and never adds a login item.

The `.app.zip` download contains the same complete app bundle and can be installed by unzipping and moving it to Applications.

## Current preview

Universal builds contain both `arm64` and `x86_64` slices in the main app and its recovery helper. They target macOS 15 or newer and a MacBook's built-in trackpad. The development machine uses Apple Silicon. Intel hardware remains untested.

The current artifacts are **ad-hoc signed, not Developer ID signed or Apple-notarized**. Their integrity and bundle signatures are verified, but they do not meet the normal Gatekeeper trust requirements for general public downloads. macOS may block first launch. Do not disable Gatekeeper globally.

Building locally leaves published downloads unchanged. Only published releases appear on the public GitHub releases page.

## Reproducible packaging

```sh
scripts/package-dmg.sh                # universal, default
scripts/package-dmg.sh arm64          # Apple Silicon only
scripts/package-dmg.sh x86_64         # Intel only
```

Outputs, using the version from `Resources/Info.plist`:

- `build/AbsoluteTrackpad-<version>-<architecture>.dmg`
- `build/AbsoluteTrackpad-<version>-<architecture>.app.zip`
- `build/AbsoluteTrackpad-<version>-<architecture>.SHA256SUMS.txt`

The DMG includes the application, an Applications shortcut, and installation instructions. The app includes its recovery helper, icon, and third-party notices. It never includes user preferences or credentials.

Architecture-specific build caches live under `.build/`. Distribution app bundles live under `build/distribution-<architecture>/`, separately from the running development copy at `build/AbsoluteTrackpad.app`.

Release builds use Swift's size optimization and strip symbols from the bundled executables before signing. The original build products stay in `.build/`. To regenerate the icon at its exact pixel sizes, run `swift scripts/render-icon.swift build/AppIcon.iconset` followed by `iconutil -c icns build/AppIcon.iconset -o Resources/AppIcon.icns`.

## Developer ID and notarization

For a release that meets Apple's normal Gatekeeper requirements, install a valid **Developer ID Application** signing certificate and configure an existing `notarytool` keychain profile. Do not put passwords or private keys in this repository.

```sh
AT_SIGNING_IDENTITY='Developer ID Application: Your Name (TEAMID)' \
AT_NOTARY_PROFILE='AbsoluteTrackpad-notary' \
scripts/package-dmg.sh
```

When these are supplied, the script signs the helper and app with the hardened runtime, notarizes and staples the app before packaging it, then signs, notarizes, and staples the DMG. It finally creates the zipped stapled app and checksums. This path has not been exercised locally because no distribution certificate is configured.

Apple documents the certificate and notarization requirements in [Signing Mac Software with Developer ID](https://developer.apple.com/developer-id/) and [Notarizing macOS software before distribution](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution).

## v0.2.1 packaging checks

- Both Apple Silicon and Intel release builds compiled successfully.
- The DMG's checksum passed `hdiutil verify`.
- The image mounted read-only and contained the correct Applications shortcut and instructions.
- Both the main executable and helper contain `arm64` and `x86_64` architectures.
- Strict signature verification passed on the distribution app and after copying it out of the mounted DMG, simulating installation.
- Executable permissions survived copying, and both published-file SHA-256 checksums verified.

No claim is made that notarization passed, that Intel hardware was tested, or that Gatekeeper accepted an Internet-quarantined download.
