# AbsoluteTrackpad

A native macOS menu-bar application for using a MacBook trackpad as an absolute-position pointer, primarily for osu!lazer.

Open the app manually. Use its menu-bar On/Off item to enable absolute mapping, and **Open Settings…** to configure the trackpad and display areas. It always starts **Off** and never registers a login item.

## Install without compiling

Open the supplied **AbsoluteTrackpad DMG**, drag **AbsoluteTrackpad.app** onto **Applications**, eject the image, then open the app from Applications. Alternatively, unzip the `.app.zip` archive and move the app to Applications. No Xcode or terminal is needed to use the packaged app.

The universal package contains Apple Silicon and Intel binaries and targets macOS 15 or later, with a built-in MacBook trackpad. Apple Silicon hardware has been tested; Intel hardware has not. Current preview packages are ad-hoc signed and **not Apple-notarized**, so macOS may block first launch. See [distribution and signing](docs/DISTRIBUTION.md).

## Using the app

1. Open **AbsoluteTrackpad.app**. Look for the trackpad icon labeled **AT** in the right-hand menu bar. It always starts **Off**.
2. Use **Open Settings…** and click a monitor in the desktop diagram. It shows connected displays in their macOS arrangement, including portrait displays and monitors above or left of the main display. The numbered **Target** menu offers the same selection. Choosing another monitor maps its whole surface; clicking the selected monitor preserves its crop.
3. Use **Trackpad input** to choose where you touch and **Screen output** to choose where the pointer goes. Drag either rectangle or enter its dimensions and center offsets. Use **Whole Trackpad** or **Whole Monitor** to reset one area at a time. Both editors are visible at the minimum window size.
4. Grant Accessibility access using the button in Settings. Newer macOS releases may label this section **Device Control and Data Access**. With a local ad-hoc build, macOS may require removing and re-adding the app after rebuilding or moving it; an old entry can still show On even when the new signature is denied.
5. Turn **On** when ready to play. Turn **Off** before changing your mapping.
6. The default emergency Off shortcut is **Control–Command–Escape**. Record a different combination in Settings if desired.

The **AT** menu has a plain text item showing **On** or **Off**; click it to change modes. It also has **Open Settings…** and **Quit AbsoluteTrackpad**. Close the Settings window with its red close button or Command–W to keep the app running in the menu bar. **Quit AbsoluteTrackpad** exits the app and removes the status item. No Settings window needs to remain open for mapping or the menu controls to work.

Input dimensions are percentages of the trackpad. Output dimensions are macOS display points. The app scales each axis of the selected trackpad rectangle across the corresponding axis of the selected screen rectangle. Touches outside the input rectangle clamp to the destination edges. Lifting a finger stops movement, and the next fresh touch immediately positions the cursor.

The desktop diagram updates when macOS changes its display configuration. If the selected monitor disconnects or changes while mapping is active, the app turns Off so you can review the destination. It keeps a disconnected target selected until you explicitly choose another monitor. See [monitor mapping](docs/MONITOR_MAPPING.md) for the coordinate model and OpenTabletDriver references.

Physical clicks and dragging remain available. Additional fingers cannot take over from the first active finger; after it lifts, an already-resting finger must lift and touch again to gain control. No smoothing, acceleration, or prediction is added.

## Development

Requires macOS 15 or later and Xcode's Swift tools. There are no package dependencies or network services at runtime.

```sh
swift test
scripts/build-app.sh
open build/AbsoluteTrackpad.app
```

The build script packages a normal, locally signed `.app` in `build/`. It bundles its recovery helper, so using the app requires no terminal. You can move the entire app bundle to a location of your choice. This build is not Developer ID signed or notarized.

The Swift package can also be opened in Xcode for development. The agreed scope and acceptance criteria are in [docs/SPEC.md](docs/SPEC.md).

To produce the universal DMG and zipped app for other people:

```sh
scripts/package-dmg.sh
```

The installer, app archive, and SHA-256 checksums are written to `build/`. Distribution builds use a separate app bundle and do not overwrite the running local development app.

## Input compatibility

Global trackpad coordinates require the private `MultitouchSupport.framework`; this project is intended for personal use outside the App Store. Accessibility permission is needed for cursor output and event filtering. No touch data is sent over the network.

Initial osu!lazer testing should use **High precision mouse: Off**, mouse sensitivity **1×**, and keyboard keys for hits. Successful desktop mapping alone does not demonstrate gameplay compatibility. See [the hardware checklist](docs/VALIDATION.md).

While On, lift all fingers from the built-in trackpad to use an external mouse normally, including scrolling and clicking **AT → On** to turn it Off. A mouse click or drag keeps control until its buttons are released. A finger placed on the trackpad during that drag must lift and touch again to take over. While fingers remain on the trackpad, native relative movement is suppressed across pointing devices; simultaneous mouse and trackpad movement is not supported. Trackpad tapping and gestures stay temporarily disabled until Off.

## Temporary gesture settings and recovery

When enabled, a bundled helper snapshots the current **live HID parameters** for tapping, three-finger dragging, scrolling, and gestures, applies disabled values, and verifies their readback. It does not write saved macOS preferences or register a login item. An event filter separately blocks relative motion and gesture events exposed to the app.

The helper restores the snapshot on Off, normal quit, parent process death, or a three-second heartbeat timeout. If the helper itself is forcibly killed, a recovery journal in `~/Library/Application Support/AbsoluteTrackpad/gesture-recovery.plist` is retained and retried on the next app launch. A restoration error is surfaced rather than silently discarded. Keep the journal if recovery fails.

Live parameter readback is not proof of every gesture's physical behavior on every macOS release. Verify tapping, physical clicks, dragging, and system gestures on your Mac using the checklist before relying on the app during gameplay.

## References

- [OpenTabletDriver](https://github.com/OpenTabletDriver/OpenTabletDriver): inspiration for separate input/output areas, center offsets, and aspect-ratio locking. This is an independent Swift implementation.
- [Apple trackpad events](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/EventOverview/HandlingTouchEvents/HandlingTouchEvents.html)
- [OpenMultitouchSupport](https://github.com/Kyome22/OpenMultitouchSupport)
- [MiddleDrag](https://github.com/NullPointerDepressiveDisorder/MiddleDrag)
- [osu! mouse settings](https://github.com/ppy/osu/blob/master/osu.Game/Overlays/Settings/Sections/Input/MouseSettings.cs)
