# Agreed v1 specification

## Product

- A native macOS `.app`, opened manually, with a menu-bar On/Off control, Open Settings, and Quit.
- Built-in MacBook trackpad, personal use, absolute mouse positioning for osu!lazer.
- No launch-at-login feature. Start Off on every launch, including after a crash.
- Automatically persist one configuration. No named profiles, filters, prediction, rotation, pressure or virtual pen emulation in v1.

## Mapping and contacts

- Independent trackpad and destination rectangles, selected output monitor, numerical dimensions and center offsets, draggable/resizable diagrams, live touch preview.
- Optional aspect-ratio locking, initially enabled. Whole-monitor preset. Start with a centered input area matching the destination's physical aspect ratio when device dimensions are available.
- Trackpad coordinates are normalized; the UI labels the input area's percentage units explicitly. Destination coordinates are in macOS display points, not backing pixels.
- Direct absolute mapping without added smoothing or acceleration.
- First active contact owns the pointer until lifted. Additional contacts cannot take over; a new touch-down is required after the owner lifts.
- Finger lift leaves the pointer stationary. Fresh touch-down immediately moves it to its mapped position.
- Coordinates outside the active input rectangle clamp to the nearest destination edge.
- Preserve physical click/drag; suppress tap-to-click, scrolling, and gestures while enabled. Return to ordinary trackpad operation when Off.
- With all built-in trackpad contacts lifted, allow native mouse movement, clicks, dragging, extra buttons, and scrolling while On, including the menu-bar Off action. A mouse press keeps control until release; a finger introduced during that press must lift and touch again before absolute mapping resumes. Simultaneous independent mouse/trackpad movement is not supported.

## Recovery

- Configurable global emergency Off shortcut.
- Turn Off on event-tap/input failure, sleep, session lock, selected-display disconnection, or display geometry change. Never silently re-enable.
- Restore temporary live HID gesture parameters on Off, termination, or initialization failure. A bundled helper owns the overrides and restores them on parent pipe closure or heartbeat timeout; a recovery journal covers forced helper termination. No login item and no persistent system-preference writes.
- Settings may preview contacts while Off without taking over the pointer.

## Architecture

SwiftUI/AppKit presentation; pure Swift mapping/contact/configuration core; a small C bridge isolates private multitouch APIs. Cursor work is independent of UI refresh. Keep mapping changes transactional so invalid edits cannot reach the input path.

Build with Swift Package Manager and package a normal `.app` bundle. The app should require no terminal at runtime. Use a stable bundle identifier for Accessibility permission and an ad-hoc signature for local builds.

## Acceptance

1. Mapping tests cover corners, crop offsets, clamping, inverted input Y, negative display origins, and aspect-ratio handling.
2. Contact tests cover extra fingers, lift, fresh touch-down, and cancellation.
3. Configuration round trips, validates malformed data, and does not persist enabled state.
4. A local app build launches Off with menu and settings available.
5. Physical hardware testing verifies live contacts, absolute positioning, clicks/drags, suppression of relative input/taps/gestures, and emergency Off.
6. osu!lazer testing in windowed and fullscreen gameplay verifies repeatable positions, complete area reach, and no relative cursor leakage, initially with High precision mouse Off.
7. Exercise display disconnection, sleep/wake, permission revocation, and termination recovery.

Hardware/gameplay acceptance must be reported separately from automated tests; do not claim these are verified by simulation.
