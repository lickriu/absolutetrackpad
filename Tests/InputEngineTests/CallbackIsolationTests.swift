import Foundation
import Testing
import MultitouchBridge
import TrackpadCore
@testable import AbsoluteTrackpad

@Test @MainActor func rawCallbackAcceptsFramesFromTheTrackpadWorkerThread() async {
    let engine = InputEngine { _ in }
    // Construct the actual production callback from its main-actor call site,
    // then invoke it on a worker just like MultitouchSupport does.
    let transport = CallbackTransport(engine.frameCallbackForCapture())
    await Task.detached {
        var contact = ATContact(identifier: 42, x: 0.25, y: 0.75)
        withUnsafePointer(to: &contact) {
            transport.callback($0, 1, 0, Unmanaged.passUnretained(engine).toOpaque())
        }
    }.value
    let snapshot = engine.readSnapshot()
    #expect(snapshot.frameCount == 1)
    #expect(snapshot.contacts == [Contact(id: 42, position: Point(x: 0.25, y: 0.75))])
    await Task.detached {
        transport.callback(nil, 0, 1, Unmanaged.passUnretained(engine).toOpaque())
    }.value
    #expect(engine.readSnapshot().frameCount == 2)
    #expect(engine.readSnapshot().contacts.isEmpty)
}

/// Models the C framework transporting an unannotated function pointer across
/// threads. That is precisely the runtime contract this regression exercises.
private final class CallbackTransport: @unchecked Sendable {
    let callback: ATFrameCallback
    init(_ callback: @escaping ATFrameCallback) { self.callback = callback }
}
