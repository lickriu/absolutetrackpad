# AbsoluteTrackpad

A native macOS menu-bar application for using a MacBook trackpad as an absolute-position pointer, primarily for osu!lazer.

Open the app manually. Use its menu-bar switch to enable absolute mapping, and **Open Settings…** to configure the trackpad and display areas. It always starts **Off** and never registers a login item.

## Development

Implementation is being delivered in separate commits: app foundation, mapping and persistence, raw input, cursor output and recovery, visual configuration, packaging, and validation. See [the agreed specification](docs/SPEC.md) for behavior and acceptance criteria.

Requires macOS 15 or later and Xcode's Swift tools. Build and launch instructions will accompany the app foundation.

## Input compatibility

Global trackpad coordinates require the private `MultitouchSupport.framework`; this project is intended for personal use outside the App Store. Accessibility permission is needed for cursor output and event filtering. No touch data is sent over the network.

Initial osu!lazer testing should use **High precision mouse: Off**. Successful desktop mapping alone does not demonstrate gameplay compatibility.

## References

- [OpenTabletDriver](https://github.com/OpenTabletDriver/OpenTabletDriver): inspiration for separate input/output areas, center offsets, and aspect-ratio locking. This is an independent Swift implementation.
- [Apple trackpad events](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/EventOverview/HandlingTouchEvents/HandlingTouchEvents.html)
- [OpenMultitouchSupport](https://github.com/Kyome22/OpenMultitouchSupport)
- [MiddleDrag](https://github.com/NullPointerDepressiveDisorder/MiddleDrag)
- [osu! mouse settings](https://github.com/ppy/osu/blob/master/osu.Game/Overlays/Settings/Sections/Input/MouseSettings.cs)
