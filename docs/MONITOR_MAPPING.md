# Monitor selection

Version 0.2.0 adds a desktop overview showing all `NSScreen.screens` at the positions and relative sizes reported by macOS. Each screen is a native button with a number, name when space permits, a selection state, and a tooltip. A short bar marks the main display. The numbered Target menu remains available for keyboard access and very small displays in a large arrangement.

Clicking a different monitor selects it and resets output mapping to that monitor's full area. Clicking the current monitor keeps its existing crop. The detailed area editor and point-based numerical fields edit that crop, which is also highlighted in the desktop overview. The input aspect-ratio lock follows the selected monitor and crop. Configuration remains saved automatically; startup remains Off.

## OpenTabletDriver reference

The implementation was informed by the upstream `0.6.x` branch inspected on November 16, 2026:

- [AreaDisplay.cs](https://github.com/OpenTabletDriver/OpenTabletDriver/blob/0.6.x/OpenTabletDriver.UX/Controls/Output/Area/AreaDisplay.cs) draws individual display bounds behind the selected output area and fits them with a uniform scale.
- [DisplayAreaEditor.cs](https://github.com/OpenTabletDriver/OpenTabletDriver/blob/0.6.x/OpenTabletDriver.UX/Controls/Output/Area/DisplayAreaEditor.cs) provides **Set to display**, using each display's dimensions and position while accounting for negative desktop offsets.

AbsoluteTrackpad uses an independent Swift implementation. Its overview supports direct monitor selection; output cropping remains constrained to one selected monitor. Spanning several monitors is not an output mode.

## macOS coordinates and live updates

Both the overview and the pointer mapper use [`CGDisplayBounds`](https://developer.apple.com/documentation/coregraphics/cgdisplaybounds(_:)), in global macOS display points with a top-left origin. This includes the current orientation, logical display scaling, and negative coordinates for screens above or left of the main display. `NSScreen.frame` uses a different origin and must not be mixed into this calculation.

`DesktopLayout` computes the union of display rectangles and applies one scale to fit the canvas. It preserves relative sizes, vertical offsets, portrait dimensions, and gaps; monitors are never sorted into an artificial row. A viewport translation makes negative origins visible without changing the global coordinates sent to the pointer mapper.

`NSApplication.didChangeScreenParametersNotification` refreshes the screen list and diagram. A selected display's changed bounds or disconnection turns active mapping Off. A missing saved target is shown as disconnected, and enabling remains blocked until a connected target is chosen. If the target changes dimensions while aspect locking is enabled, the input region is fitted again.

## Verification

- Geometry tests cover negative origins, vertically stacked and portrait displays, gaps, uniform scaling, centered layouts, mirrored bounds, invalid geometry, and confinement of pointer coordinates to the selected display.
- Native UI verification with the development Mac's Odyssey G70F and built-in Retina display confirmed the arranged overview, selection of either monitor, full-monitor dimensions on target changes, crop editing, preservation of a crop on reselection, and persistence across restart.
- Synthetic SwiftUI renders were inspected for a portrait display to the left plus a display above, and a side-by-side layout.
- Physical multi-monitor pointer movement after this UI change, display hot-plugging, rotation changes, and layout changes during active mapping still need hardware acceptance checks. Existing single-monitor physical mapping checks are recorded separately in VALIDATION.md.
