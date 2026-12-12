# Validation

## Settings and input performance (0.3.0)

- All 29 tests passed in debug and release builds on an M3 Pro. The universal app and helper include Apple Silicon and Intel slices. Both signatures, the DMG integrity check, and the archive checksums passed.
- Checked light and dark layouts at 720 × 450 points with simulated displays, including a portrait display, a disconnected target, and an active mapping. In an isolated Settings window, tested dragging, decimal edits, keyboard navigation, and independent resets. To check for stale field edits, set height to 60%, type a new width, click Reset before leaving the field, then press Tab. Both dimensions must stay at 100%.
- Replayed 128 synthetic frames with one moving finger, a second finger for 15 frames, and a lift. With mapping enabled, the callback took about 187 ns per frame, down from 301 ns in 0.2.2. Each figure is the median of seven timed runs after warmup, with 400 repetitions per run. The callback created cursor events and sent them to a test sink. This excludes macOS event delivery, hardware latency, and gameplay.
- Physical trackpad mapping, Intel hardware, and osu!lazer gameplay still need a live check on this build.

## Compact Settings (November 24, 2026)

- Rendered the actual Settings view at the 800 × 540 point content minimum. Both area editors, the monitor picker, the two reset buttons, the status message, and the emergency shortcut fit without scrolling.
- Tested edits and resets through the app state with differently shaped, offset rectangles. Each edit and reset preserved the other rectangle.
- The Swift suite checks that mapping reaches both ends of an independently sized screen crop and that older saved rectangles load with their original dimensions and positions.

## Mouse handoff (November 17, 2026)

- The exact production-filter reproduction failed before the fix: after touch/lift, a native move to the menu bar was dropped and native button-down/up were relocated to the last absolute position. A minimized single-click test failed too. Allowing idle clicks alone made that test pass while movement still failed.
- After the routing fix, all 22 Swift tests pass. Six new input regressions exercise idle mouse movement/menu clicks, click metadata and extra buttons, wheel events, mouse drag ownership when a finger appears, matching mapped releases after lift, and continued native-trackpad/gesture filtering.
- Tests invoke the real production C callback and event filter with a captured output sink; they do not post test pointer events to the desktop or claim to identify a physical device through CGEventTap.
- The optimized 0.2.1 app launched Off with the saved mapping intact. Its existing Accessibility grant was refreshed, On mode was observed, and Settings was closed while the app continued running for physical mouse acceptance.
- The universal 0.2.1 installer passed image integrity, read-only mount, Applications shortcut, installed-copy strict signature, executable permissions, both architectures in app/helper, version, and artifact checksum checks.
- The user confirmed the physical reproduction now passes with Settings closed: after touching and lifting every finger, mouse movement and clicks work correctly and the mouse can turn Off through **AT → On**. Off mode with Accessibility granted was subsequently observed in Settings.
- Extended physical drag/wheel behavior and trackpad suppression after repeated handoffs still need separate hardware checks. See [the diagnosis and behavior notes](MOUSE_HANDOFF.md).

## Monitor selection (November 16, 2026)

- Sixteen Swift tests pass, including four new desktop-layout tests for negative origins, portrait/stacked arrangements, gaps, uniform scaling, mirrored bounds, invalid geometry, and consistency with the global pointer mapper.
- The native desktop overview showed the connected Odyssey G70F and built-in Retina display in their macOS arrangement, with the main display marked.
- Clicking either monitor updated the selected target and its point-based output dimensions. A new target starts at its full area. Editing a crop and clicking the already-selected monitor preserved the crop; quitting and reopening preserved both target and crop and started Off.
- The original built-in display target and maximized input region were restored after the UI checks. Synthetic multi-monitor SwiftUI renders were inspected for portrait/above and side-by-side arrangements.
- The universal 0.2.0 DMG passed integrity verification and mounted read-only. Its Applications shortcut, installed bundle version, executable permissions, Apple Silicon/Intel slices in both executables, strict installed-copy signature, and artifact SHA-256 checksums all passed.
- Live rotation/hot-plug/layout changes and physical multi-monitor gameplay remain unverified. The earlier physical single-monitor mapping checks below still apply to the unchanged pointer-output path.

## Current local results (November 11, 2026)

- Twelve Swift behavior tests passed, including the actual production C callback invoked from a worker thread for touch and release frames, plus native status-menu ownership and action tests.
- Live HID parameter recovery passed normal shutdown, heartbeat timeout, parent process death, forced helper termination with next-launch recovery, and exclusive-session checks.
- The optimized arm64 `.app` builds and passes strict bundle signature verification. It is a local ad-hoc build, not notarized.
- Native UI checks verified numerical editing, whole-monitor mapping, a corner resize, shortcut recording, configuration persistence, and startup in Off mode.
- Permission-entry replacement restored Accessibility access, and native mode activation was observed. A first-touch crash was traced to a C callback inheriting MainActor isolation; the new regression reproduced the same signal 5 before the fix and passes after callback construction was made nonisolated.
- On the fixed build, the user confirmed live dots and the frame counter respond to physical input while the app stays open. More than 2,000 device frames were subsequently observed.
- The user confirmed repeatable absolute positioning after lift/recontact, suppression of light taps and multi-finger gestures, and preserved physical clicking.
- The user confirmed the physical Control–Command–Escape shortcut turns the app Off. The app's final visible state was Off with “Turned Off with the emergency shortcut,” Accessibility granted, and mapping controls editable again.
- Sleep/display/permission-revocation recovery and actual osu! gameplay acceptance remain unverified. These are separate from the successful desktop/hardware checks above.

## Menu-bar lifecycle correction

The user reported that the original SwiftUI menu-bar item was not visible. macOS's system status UI was not inspectable through the current computer-use surface, so automated tests do not establish that item's on-screen placement or whether crowding contributed.

Version 0.1.1 uses an explicit AppKit `NSStatusItem`, strongly owned by the application delegate for the entire application run loop. It has a recognizable **AT** label and its own native On/Off switch, Settings, and Quit controls. The delegate keeps running after the last Settings window closes. Native tests exercise the actual status item, menu actions, and its visibility/lifetime with no Settings window.

After packaging, the Settings window was closed and the application process remained running. The user confirmed **AT** and its own menu are visible with Settings closed. The existing macOS access grant was refreshed for the new build. The native status-menu actions pass automated checks, and the user also confirmed that absolute mode can be turned On and Off using **AT alone**, with the Settings window closed.

## Automated

`swift test` checks mapping corners, coordinate inversion, cropping, negative display origins, edge confinement, aspect ratios, contact ownership/replacement, and configuration validation/round trips.

`python3 scripts/test-gesture-guard.py` is a **local hardware integration test**, not a CI test. Build the debug helper with `swift build --product TrackpadGuard` first. This test temporarily changes live HID values and verifies readback restoration after normal shutdown, heartbeat timeout, parent process death, and forced helper termination. It also checks exclusive ownership of the recovery snapshot. It never writes saved macOS preferences.

## Native app acceptance

- Open the packaged app, verify Off, and open Settings from the menu bar.
- Choose a display. Edit the output width, press Enter, and verify it applies once without unexpectedly shrinking the input area. Check focus-loss commit too.
- At the minimum window size, verify both diagrams and their numerical fields are visible. Resize or reset each region and verify the other region retains its dimensions and position.
- Close/reopen the app: configuration persists, enabled state does not.
- Grant Accessibility. Enable absolute mode; confirm Settings becomes read-only, then use both the menu-bar Off control and the emergency shortcut.
- Move a physical finger with preview visible: frame counter increases and dots follow the physical position. Input must not wait for UI refresh.
- Repeat a trackpad position after lifting: screen position must repeat. Reach all four destination corners and verify clamping outside the selected trackpad area.
- Hold one finger and add/remove another: ownership must remain with the first. An already-held finger cannot take over on lift.
- Verify physical clicks, double-clicks, and dragging. Light taps, two-finger scrolling, three-finger dragging, pinching, and enabled Spaces/Mission Control gestures must not trigger while On.
- Turn Off: ordinary pointer movement, taps, dragging gestures, scrolling, and system gestures return to their original behavior.
- Quit while On and repeat after a force quit of the main app: settings return without needing to reopen it. Force-killing both app and helper requires reopening for journal recovery.
- Test permission revocation, sleep/wake, lock/unlock, display disconnection, and display-layout changes. Mode must remain Off after recovery.

## osu!lazer acceptance

Start with **High precision mouse Off**, sensitivity **1×**, and use keyboard keys for hits. Do not change the game's settings automatically.

Check both windowed and fullscreen gameplay, not only menus. Repeated trackpad positions must produce identical in-game positions, the full mapped area must remain reachable, and native relative motion must not leak through. Exercise rapid recontacts, sliders/continuous movement, extra fingers, focus changes, and emergency Off. Record any remaining compatibility issues and the installed game version.

Hardware touch accuracy, complete system-gesture suppression, and osu! gameplay compatibility require physical interaction; automated mapping tests and HID parameter readback do not establish them.
