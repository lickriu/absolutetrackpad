import ApplicationServices
import Foundation
import MultitouchBridge
import Testing
import TrackpadCore
@testable import AbsoluteTrackpad

@Test @MainActor func idleMouseClickIsNotRedirectedToTheLastTrackpadPosition() throws {
    let harness = HandoffHarness()
    harness.touch(); harness.lift()
    let click = try #require(CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown,
        mouseCursorPosition: CGPoint(x: 2200, y: 12), mouseButton: .left))
    #expect(harness.engine.filter(.leftMouseDown, event: click)?.takeUnretainedValue().location == CGPoint(x: 2200, y: 12))
}

@Test @MainActor func mouseDragKeepsOwnershipWhenAFingerTouchesTheTrackpad() throws {
    let harness = HandoffHarness()
    let start = CGPoint(x: 2000, y: 12)
    #expect(try harness.native(.leftMouseDown, at: start)?.location == start)
    harness.touch()
    #expect(harness.output.events.isEmpty, "Trackpad must not steal an in-progress mouse click/drag")
    let end = CGPoint(x: 2100, y: 50)
    #expect(try harness.native(.leftMouseDragged, at: end)?.location == end)
    #expect(try harness.native(.leftMouseUp, at: end)?.location == end)
    harness.touch()
    #expect(harness.output.events.isEmpty, "The resting finger must lift before taking over")
    harness.lift()
    harness.touch()
    #expect(harness.output.events.last?.type == .mouseMoved, "Mouse buttons must not become trackpad drag buttons")
}

@Test @MainActor func trackpadClickAndReleaseKeepTheirMappedPositionAcrossLift() throws {
    let harness = HandoffHarness()
    harness.touch()
    let mapped = try #require(harness.output.events.last?.location)
    let elsewhere = CGPoint(x: 2200, y: 12)
    #expect(try harness.native(.leftMouseDown, at: elsewhere)?.location == mapped)
    harness.touch(x: 0.5)
    #expect(harness.output.events.last?.type == .leftMouseDragged)
    let dragEnd = try #require(harness.output.events.last?.location)
    harness.lift()
    #expect(try harness.native(.leftMouseUp, at: elsewhere)?.location == dragEnd,
            "A trackpad click must release where its mapped drag ended")
    #expect(try harness.native(.mouseMoved, at: elsewhere)?.location == elsewhere)
}

@Test @MainActor func idleMouseButtonsAndWheelPassThroughWithoutLosingMetadata() throws {
    let harness = HandoffHarness()
    harness.touch(); harness.lift()
    let cursor = CGPoint(x: 2200, y: 12)
    for (down, up, button) in [(CGEventType.leftMouseDown, CGEventType.leftMouseUp, CGMouseButton.left),
                               (.rightMouseDown, .rightMouseUp, .right),
                               (.otherMouseDown, .otherMouseUp, CGMouseButton(rawValue: 4)!)] {
        for type in [down, up] {
            let event = try #require(CGEvent(mouseEventSource: nil, mouseType: type,
                mouseCursorPosition: cursor, mouseButton: button))
            event.setIntegerValueField(.mouseEventNumber, value: 123)
            event.setIntegerValueField(.mouseEventClickState, value: 2)
            event.flags = .maskShift
            let result = try #require(harness.engine.filter(type, event: event)?.takeUnretainedValue())
            #expect(result.location == cursor)
            #expect(result.getIntegerValueField(.mouseEventNumber) == 123)
            #expect(result.getIntegerValueField(.mouseEventClickState) == 2)
            #expect(result.flags == .maskShift)
        }
    }
    let wheel = try #require(CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: 3, wheel2: 0, wheel3: 0))
    #expect(harness.engine.filter(.scrollWheel, event: wheel) != nil)
    harness.touch()
    #expect(harness.output.events.last?.type == .mouseMoved)
    #expect(harness.engine.filter(.scrollWheel, event: wheel) == nil)
}

@Test @MainActor func relativeTrackpadMotionAndGesturesStillStaySuppressed() throws {
    let harness = HandoffHarness()
    harness.touch()
    for type in [CGEventType.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged] {
        #expect(try harness.native(type, at: CGPoint(x: 2000, y: 12)) == nil)
    }
    let gesture = try #require(CGEvent(source: nil))
    let gestureType = try #require(CGEventType(rawValue: 29))
    #expect(harness.engine.filter(gestureType, event: gesture) == nil)
    harness.lift()
    #expect(harness.engine.filter(gestureType, event: gesture) == nil)
    harness.touch()
    let synthetic = try #require(CGEvent(source: nil))
    synthetic.setIntegerValueField(.eventSourceUserData, value: InputEngine.eventMarker)
    #expect(harness.engine.filter(.mouseMoved, event: synthetic) != nil)
}

@MainActor private final class HandoffHarness {
    let engine: InputEngine
    let output = RecordedOutput()
    init() {
        let output = output
        engine = InputEngine(postEvent: { output.record($0) }, onFailure: { _ in })
        engine.activateMapping(PositionMapper(input: .full, output: .full,
            display: Area(x: 0, y: 0, width: 2560, height: 1440)))
    }
    func touch(x: Float = 0.25) {
        var contact = ATContact(identifier: 1, x: x, y: 0.25)
        withUnsafePointer(to: &contact) {
            engine.frameCallbackForCapture()($0, 1, 0, Unmanaged.passUnretained(engine).toOpaque())
        }
    }
    func lift() { engine.frameCallbackForCapture()(nil, 0, 0, Unmanaged.passUnretained(engine).toOpaque()) }
    func native(_ type: CGEventType, at point: CGPoint) throws -> CGEvent? {
        let event = try #require(CGEvent(mouseEventSource: nil, mouseType: type,
            mouseCursorPosition: point, mouseButton: .left))
        return engine.filter(type, event: event)?.takeUnretainedValue()
    }
}

private final class RecordedOutput: @unchecked Sendable {
    struct Event { var type: CGEventType; var location: CGPoint }
    private let lock = NSLock()
    private var stored: [Event] = []
    var events: [Event] { lock.lock(); defer { lock.unlock() }; return stored }
    func record(_ event: CGEvent) {
        lock.lock(); defer { lock.unlock() }
        stored.append(Event(type: event.type, location: event.location))
    }
}

@Test @MainActor func mouseCanReachAndClickTheMenuAfterTrackpadLift() throws {
    let harness = HandoffHarness()
    harness.touch(); harness.lift()
    // Native mouse events must retain the position of the menu-bar item,
    // rather than being dropped or redirected to the last trackpad position.
    let menuPosition = CGPoint(x: 2200, y: 12)
    for type in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
        let event = try #require(CGEvent(mouseEventSource: nil, mouseType: type,
            mouseCursorPosition: menuPosition, mouseButton: .left))
        let result = harness.engine.filter(type, event: event)?.takeUnretainedValue()
        #expect(result != nil, "A mouse must be able to move to the Off menu")
        #expect(result?.location == menuPosition, "A mouse click must stay under its cursor")
    }
}
