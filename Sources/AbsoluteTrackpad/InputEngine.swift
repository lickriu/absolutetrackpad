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
    private var previewSource: DispatchSourceUserDataAdd?
    private var waitForLift = true
    private var mappedButtons: UInt32 = 0
    private var mouseButtons: UInt32 = 0
    private let eventSource = CGEventSource(stateID: .privateState)
    private var tap: CFMachPort?
    private var tapSource: CFRunLoopSource?
    private let postEvent: @Sendable (CGEvent) -> Void
    private let onFailure: @MainActor @Sendable (String) -> Void
    static let eventMarker: Int64 = 0x41545041445

    init(postEvent: @escaping @Sendable (CGEvent) -> Void = { $0.post(tap: .cghidEventTap) },
         onFailure: @escaping @MainActor @Sendable (String) -> Void) {
        self.postEvent = postEvent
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
            guard count >= 0, count == 0 || contacts != nil else {
                engine.fail("Invalid trackpad data. Absolute mode has been turned Off.")
                return
            }
            engine.receive(UnsafeBufferPointer(start: contacts, count: Int(count)))
        }
    }

    @MainActor func stopCapture() {
        disable(); ATStop()
        lock.lock(); defer { lock.unlock() }
        snapshot.contacts = []; snapshot.lastPosition = nil
        previewSource?.add(data: 1)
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
        activateMapping(mapper)
        CGEvent.tapEnable(tap: newTap, enable: true)
    }

    @MainActor func activateMapping(_ mapper: PositionMapper) {
        lock.lock()
        self.mapper = mapper
        tracker.reset(); mappedButtons = 0; mouseButtons = 0; waitForLift = !snapshot.contacts.isEmpty
        snapshot.lastPosition = nil; snapshot.active = true
        previewSource?.add(data: 1)
        lock.unlock()
    }

    @MainActor func disable() {
        lock.lock()
        snapshot.active = false; snapshot.ownerID = nil
        tracker.reset(); mappedButtons = 0; mouseButtons = 0; mapper = nil
        previewSource?.add(data: 1)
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

    /// Dispatch coalesces hardware frames while the main queue is drawing.
    /// The pointer path never waits for a UI update.
    @MainActor func setPreviewHandler(_ handler: (@MainActor @Sendable () -> Void)?) {
        let source = handler.map { action in
            let source = DispatchSource.makeUserDataAddSource(queue: .main)
            source.setEventHandler { MainActor.assumeIsolated { action() } }
            source.activate()
            return source
        }
        lock.lock(); defer { lock.unlock() }
        previewSource?.cancel()
        previewSource = source
    }

    @MainActor func deviceSize() -> (width: Double, height: Double)? {
        var width = 0.0, height = 0.0
        return ATGetSize(&width, &height) ? (width, height) : nil
    }

    private func receive(_ frame: UnsafeBufferPointer<ATContact>) {
        lock.lock(); defer { lock.unlock() }
        // The C buffer is only valid inside this callback. Swift's copy-on-write
        // preserves any snapshots still being displayed by the UI.
        snapshot.contacts.removeAll(keepingCapacity: true)
        for touch in frame {
            snapshot.contacts.append(Contact(id: touch.identifier,
                position: Point(x: Double(touch.x), y: Double(touch.y))))
        }
        snapshot.frameCount &+= 1
        previewSource?.add(data: 1)
        guard snapshot.active, let mapper else { return }
        let contacts = snapshot.contacts
        if mouseButtons != 0 {
            // A click/drag begun with the trackpad idle belongs to the mouse
            // until release. A resting finger must lift before taking over.
            tracker.reset(); snapshot.ownerID = nil; waitForLift = !contacts.isEmpty
            return
        }
        if waitForLift { waitForLift = !contacts.isEmpty; return }
        guard let owner = tracker.update(contacts) else { snapshot.ownerID = nil; return }
        snapshot.ownerID = owner.id
        guard let position = mapper.map(owner.position) else { return }
        let previous = snapshot.lastPosition
        let type: CGEventType
        let button: CGMouseButton
        if mappedButtons & 1 != 0 { type = .leftMouseDragged; button = .left }
        else if mappedButtons & 2 != 0 { type = .rightMouseDragged; button = .right }
        else if mappedButtons != 0 {
            type = .otherMouseDragged
            button = CGMouseButton(rawValue: UInt32(mappedButtons.trailingZeroBitCount)) ?? .center
        } else { type = .mouseMoved; button = .left }
        guard let event = CGEvent(mouseEventSource: eventSource, mouseType: type,
                                  mouseCursorPosition: CGPoint(x: position.x, y: position.y), mouseButton: button) else { return }
        event.flags = CGEventSource.flagsState(.combinedSessionState)
        event.setIntegerValueField(.eventSourceUserData, value: Self.eventMarker)
        event.setIntegerValueField(.mouseEventDeltaX, value: Int64((position.x-(previous?.x ?? position.x)).rounded()))
        event.setIntegerValueField(.mouseEventDeltaY, value: Int64((position.y-(previous?.y ?? position.y)).rounded()))
        snapshot.lastPosition = position
        postEvent(event)
    }

    func filter(_ type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            fail("The input filter stopped. Absolute mode has been turned Off.")
            return Unmanaged.passUnretained(event)
        }
        if event.getIntegerValueField(.eventSourceUserData) == Self.eventMarker { return Unmanaged.passUnretained(event) }
        lock.lock(); defer { lock.unlock() }
        guard snapshot.active else { return Unmanaged.passUnretained(event) }
        switch type {
        case .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp, .otherMouseDown, .otherMouseUp:
            let number: Int64
            switch type {
            case .leftMouseDown, .leftMouseUp: number = 0
            case .rightMouseDown, .rightMouseUp: number = 1
            default: number = event.getIntegerValueField(.mouseEventButtonNumber)
            }
            guard (0..<32).contains(number) else { return Unmanaged.passUnretained(event) }
            let mask = UInt32(1) << UInt32(number)
            let down = type == .leftMouseDown || type == .rightMouseDown || type == .otherMouseDown
            if down {
                if mouseButtons != 0 || (snapshot.contacts.isEmpty && mappedButtons == 0) {
                    mouseButtons |= mask
                    return Unmanaged.passUnretained(event)
                }
                mappedButtons |= mask
            } else {
                if mouseButtons & mask != 0 {
                    mouseButtons &= ~mask
                    return Unmanaged.passUnretained(event)
                }
                guard mappedButtons & mask != 0 else { return Unmanaged.passUnretained(event) }
                mappedButtons &= ~mask
            }
            // Keep a trackpad press and its matching release together even if
            // contact data reports lift before the physical button-up event.
            if let position = snapshot.lastPosition { event.location = CGPoint(x: position.x, y: position.y) }
            return Unmanaged.passUnretained(event)
        case .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged, .scrollWheel:
            // CGEventTap does not identify the source device. Raw built-in
            // contacts decide ownership; mouse input is native when idle.
            if mouseButtons != 0 || (snapshot.contacts.isEmpty && mappedButtons == 0) {
                return Unmanaged.passUnretained(event)
            }
            return nil
        default: return nil // Pressure and gesture-class events stay suppressed.
        }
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
