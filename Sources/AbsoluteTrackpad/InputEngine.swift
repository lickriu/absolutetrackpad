import AppKit
import ApplicationServices
import MultitouchBridge
import TrackpadCore

struct InputSnapshot: Sendable {
    var contacts: [Contact] = []
    var ownerID: Int32?
    var frameCount: UInt64 = 0
    var active = false
    var lastPosition: Point?
}

/// Raw callbacks and the event tap share a short critical section. Pointer output
/// happens at the device cadence; SwiftUI samples a separate snapshot.
final class InputEngine: @unchecked Sendable {
    private let lock = NSLock()
    private var tracker = ContactTracker()
    private var mapper: PositionMapper?
    private var snapshot = InputSnapshot()
    private var waitForLift = true
    private var buttons: UInt32 = 0
    private let eventSource = CGEventSource(stateID: .privateState)
    private var tap: CFMachPort?
    private var tapSource: CFRunLoopSource?
    private let onFailure: @MainActor @Sendable (String) -> Void
    static let eventMarker: Int64 = 0x41545041445

    init(onFailure: @escaping @MainActor @Sendable (String) -> Void) {
        self.onFailure = onFailure
        eventSource?.localEventsSuppressionInterval = 0
        let permitted: CGEventFilterMask = [.permitLocalMouseEvents, .permitLocalKeyboardEvents, .permitSystemDefinedEvents]
        eventSource?.setLocalEventsFilterDuringSuppressionState(permitted, state: .eventSuppressionStateSuppressionInterval)
        eventSource?.setLocalEventsFilterDuringSuppressionState(permitted, state: .eventSuppressionStateRemoteMouseDrag)
    }

    @MainActor func startCapture() throws {
        if ATIsRunning() { return }
        let started = ATStart(frameCallbackForCapture(), Unmanaged.passUnretained(self).toOpaque())
        guard started else { throw InputError.message(String(cString: ATLastError())) }
    }

    // Keep callback construction outside actor isolation. A C callback created
    // inside startCapture inherits MainActor and traps on the device worker.
    nonisolated func frameCallbackForCapture() -> ATFrameCallback {
        { contacts, count, _, context in
            guard let context else { return }
            let engine = Unmanaged<InputEngine>.fromOpaque(context).takeUnretainedValue()
            guard count >= 0 else { engine.fail("Invalid trackpad data. Absolute mode has been turned Off."); return }
            let values = contacts.map { buffer in
                UnsafeBufferPointer(start: buffer, count: Int(count)).map {
                    Contact(id: $0.identifier, position: Point(x: Double($0.x), y: Double($0.y)))
                }
            } ?? []
            engine.receive(values)
        }
    }

    @MainActor func stopCapture() {
        disable(); ATStop()
        lock.lock(); snapshot.contacts = []; snapshot.lastPosition = nil; lock.unlock()
    }

    @MainActor func enable(mapper: PositionMapper) throws {
        guard AXIsProcessTrusted() else { throw InputError.message("Allow AbsoluteTrackpad in Privacy & Security → Accessibility first.") }
        try startCapture()
        guard eventSource != nil else { throw InputError.message("macOS could not create a pointer event source.") }
        let types: [UInt32] = [1, 2, 3, 4, 5, 6, 7, 18, 19, 20, 22, 25, 26, 27, 29, 30, 31, 32, 33, 34, 37]
        let mask = types.reduce(UInt64(0)) { $0 | (UInt64(1) << $1) }
        let newTap = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap,
            options: .defaultTap, eventsOfInterest: mask, callback: { _, type, event, context in
                guard let context else { return Unmanaged.passUnretained(event) }
                return Unmanaged<InputEngine>.fromOpaque(context).takeUnretainedValue().filter(type, event: event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let newTap else { throw InputError.message("macOS denied the input filter. Check Accessibility permission, then try again.") }
        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, newTap, 0) else {
            CFMachPortInvalidate(newTap)
            throw InputError.message("macOS could not attach the input filter.")
        }
        tap = newTap; tapSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        lock.lock()
        self.mapper = mapper
        tracker.reset(); buttons = 0; waitForLift = !snapshot.contacts.isEmpty
        snapshot.lastPosition = nil; snapshot.active = true
        lock.unlock()
        CGEvent.tapEnable(tap: newTap, enable: true)
    }

    @MainActor func disable() {
        lock.lock()
        snapshot.active = false; snapshot.ownerID = nil
        tracker.reset(); buttons = 0; mapper = nil
        lock.unlock()
        if let tap { CGEvent.tapEnable(tap: tap, enable: false); CFMachPortInvalidate(tap) }
        if let tapSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), tapSource, .commonModes) }
        tap = nil; tapSource = nil
    }

    @MainActor var isHealthy: Bool {
        ATIsRunning() && tap.map { CFMachPortIsValid($0) && CGEvent.tapIsEnabled(tap: $0) } == true
    }

    func readSnapshot() -> InputSnapshot {
        lock.lock(); defer { lock.unlock() }
        return snapshot
    }

    @MainActor func deviceSize() -> (width: Double, height: Double)? {
        var width = 0.0, height = 0.0
        return ATGetSize(&width, &height) ? (width, height) : nil
    }

    private func receive(_ contacts: [Contact]) {
        lock.lock(); defer { lock.unlock() }
        snapshot.contacts = contacts; snapshot.frameCount &+= 1
        guard snapshot.active, let mapper else { return }
        if waitForLift { waitForLift = !contacts.isEmpty; return }
        guard let owner = tracker.update(contacts) else { snapshot.ownerID = nil; return }
        snapshot.ownerID = owner.id
        guard let position = mapper.map(owner.position) else { return }
        let previous = snapshot.lastPosition
        let type: CGEventType = buttons & 1 != 0 ? .leftMouseDragged : (buttons & 2 != 0 ? .rightMouseDragged : .mouseMoved)
        guard let event = CGEvent(mouseEventSource: eventSource, mouseType: type,
                                  mouseCursorPosition: CGPoint(x: position.x, y: position.y), mouseButton: buttons & 2 != 0 ? .right : .left) else { return }
        event.flags = CGEventSource.flagsState(.combinedSessionState)
        event.setIntegerValueField(.eventSourceUserData, value: Self.eventMarker)
        event.setIntegerValueField(.mouseEventDeltaX, value: Int64((position.x-(previous?.x ?? position.x)).rounded()))
        event.setIntegerValueField(.mouseEventDeltaY, value: Int64((position.y-(previous?.y ?? position.y)).rounded()))
        snapshot.lastPosition = position
        event.post(tap: .cghidEventTap)
    }

    private func filter(_ type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            fail("The input filter stopped. Absolute mode has been turned Off.")
            return Unmanaged.passUnretained(event)
        }
        if event.getIntegerValueField(.eventSourceUserData) == Self.eventMarker { return Unmanaged.passUnretained(event) }
        lock.lock(); defer { lock.unlock() }
        guard snapshot.active else { return Unmanaged.passUnretained(event) }
        switch type {
        case .leftMouseDown: buttons |= 1
        case .leftMouseUp: buttons &= ~1
        case .rightMouseDown: buttons |= 2
        case .rightMouseUp: buttons &= ~2
        case .otherMouseDown, .otherMouseUp: break
        default: return nil // Relative motion, scrolling, pressure, and gesture-class events.
        }
        if let position = snapshot.lastPosition { event.location = CGPoint(x: position.x, y: position.y) }
        return Unmanaged.passUnretained(event)
    }

    private func fail(_ message: String) {
        lock.lock(); let wasActive = snapshot.active; snapshot.active = false; lock.unlock()
        if wasActive { Task { @MainActor [onFailure] in onFailure(message) } }
    }
}

enum InputError: LocalizedError {
    case message(String)
    var errorDescription: String? { if case .message(let text) = self { return text }; return nil }
}
