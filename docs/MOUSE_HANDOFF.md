# Mouse handoff while absolute mode is On

## Behavior

Lift all fingers from the built-in trackpad to use a mouse normally without turning absolute mode Off first. Mouse movement, clicks, dragging, extra buttons, and scrolling pass through at their native positions. This includes clicking **AT → On** to turn the app Off.

A native mouse press that starts while the trackpad is idle owns its click/drag until all its buttons are released. Touching the trackpad during that press does not move the cursor or create a synthetic drag. That resting finger must lift and touch again to resume absolute mapping.

A trackpad press retains its mapped position through its matching button release, including when contact data reports a finger lift before the button-up event. While fingers are on the trackpad, native relative movement is still suppressed. Tapping and trackpad gestures remain temporarily disabled for the entire On session by the existing recovery helper.

This is a handoff between an idle trackpad and a mouse. It does not support simultaneous independent movement from both devices. The [Karabiner-Elements development notes](https://github.com/pqrs-org/Karabiner-Elements/blob/main/DEVELOPMENT.md) document that `CGEventTap` does not identify an event's source device. AbsoluteTrackpad uses its built-in raw contact stream to decide when native mouse input can resume.

## Diagnosis

The previous event tap dropped all unmarked native movement while On, even after every trackpad contact had lifted. It also rewrote all native mouse-button locations to `snapshot.lastPosition`, which retained the most recent absolute position after lift. Consequently a mouse click aimed at the status menu could be delivered somewhere else. Native mouse buttons also shared the trackpad's synthetic-drag state.

The fix routes native movement and buttons while the trackpad is idle, maintains separate mouse and mapped-button state, and latches ownership for each press/release sequence. It preserves native event numbers, click counts, modifier flags, and button metadata rather than manufacturing replacement mouse clicks. Apple documents matching event numbers in [CGEventField.mouseEventNumber](https://developer.apple.com/documentation/coregraphics/cgeventfield/mouseeventnumber).

## Reproduction and regression

The deterministic reproduction invokes the actual production multitouch callback with a contact and a lift, then feeds native movement/down/up events at a menu-bar position through the actual event filter. An injected output sink prevents tests from posting pointer events to the user's desktop; production still posts through the HID event tap.

```sh
swift test --filter mouseCanReachAndClickTheMenuAfterTrackpadLift
```

Before the fix, this command failed because movement returned nil and both clicks moved from `(2200, 12)` to `(639.75, 1079.25)`. A minimized single-down-event test reproduced the same relocation. Allowing idle click locations independently made the click test pass while movement remained red, confirming both faults separately.

Six regressions cover that original sequence, the minimized click, native dragging with an overlapping trackpad touch, mapped release after lift, native button/wheel metadata, and continued native-trackpad/gesture suppression. The complete 22-test suite passes.

On November 17, 2026, the user confirmed physical mouse movement and clicks work after touch/lift, including turning the app Off from its status menu while Settings is closed. Off mode was subsequently observed in Settings. Extended physical drag/wheel behavior and suppression after repeated handoffs remain separate hardware checks.
