# AbsoluteTrackpad

A native macOS menu-bar application for using a MacBook trackpad as an absolute-position pointer, primarily for osu!lazer.

Open the app manually. Use its menu-bar switch to enable absolute mapping, and **Open Settings…** to configure the trackpad and display areas. It always starts **Off** and never registers a login item.

## Using the app

1. Open **AbsoluteTrackpad.app**. Look for the trackpad icon labeled **AT** in the right-hand menu bar. It always starts **Off**.
2. Use **Open Settings…** to choose a monitor and adjust both mapping rectangles. Drag an area to move it, drag its corners to resize, or enter dimensions and center offsets. Press Enter or leave a field to apply an edit.
3. Grant Accessibility access using the button in Settings. Newer macOS releases may label this section **Device Control and Data Access**. With a local ad-hoc build, macOS may require removing and re-adding the app after rebuilding or moving it; an old entry can still show On even when the new signature is denied.
4. Turn **On** when ready to play. Turn **Off** before changing your mapping.
5. The default emergency Off shortcut is **Control–Command–Escape**. Record a different combination in Settings if desired.

The **AT** menu has a plain text item showing **On** or **Off**; click it to change modes. It also has **Open Settings…** and **Quit AbsoluteTrackpad**. Close the Settings window with its red close button or Command–W to keep the app running in the menu bar. **Quit AbsoluteTrackpad** exits the app and removes the status item. No Settings window needs to remain open for mapping or the menu controls to work.

Input dimensions are percentages of the physical trackpad; output dimensions are macOS display points. Aspect-ratio locking accounts for the trackpad's physical shape. The input area clamps to the destination rectangle's edges. Lifting a finger stops movement, and the next fresh touch immediately positions the cursor.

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

## Input compatibility

Global trackpad coordinates require the private `MultitouchSupport.framework`; this project is intended for personal use outside the App Store. Accessibility permission is needed for cursor output and event filtering. No touch data is sent over the network.

Initial osu!lazer testing should use **High precision mouse: Off**, mouse sensitivity **1×**, and keyboard keys for hits. Successful desktop mapping alone does not demonstrate gameplay compatibility. See [the hardware checklist](docs/VALIDATION.md).

While On, the event filter suppresses relative pointer movement and scrolling across pointing devices, not just the built-in trackpad. Turn Off to use an external mouse normally. The raw coordinate source is restricted to the built-in trackpad.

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
