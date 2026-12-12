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

@Test @MainActor func reusingTheFrameBufferPreservesEarlierSnapshots() {
    let engine = InputEngine { _ in }
    let callback = engine.frameCallbackForCapture()
    let context = Unmanaged.passUnretained(engine).toOpaque()
    var initial = ATContact(identifier: 15, x: 0.25, y: 0.5)
    callback(&initial, 1, 0, context)
    let saved = engine.readSnapshot()
    var second = ATContact(identifier: 42, x: 0.75, y: 0.75)
    callback(&second, 1, 1, context)
    #expect(engine.readSnapshot().contacts.first?.id == 42)
    callback(nil, 0, 2, context)
    #expect(engine.readSnapshot().contacts.isEmpty)
    #expect(saved.contacts == [Contact(id: 15, position: Point(x: 0.25, y: 0.5))])
}

@Test @MainActor func previewDeliversLatestFrameAndStopsWhenClosed() async throws {
    let engine = InputEngine { _ in }
    let callback = engine.frameCallbackForCapture()
    let context = Unmanaged.passUnretained(engine).toOpaque()
    let preview = InputPreview()
    engine.setPreviewHandler { preview.snapshot = engine.readSnapshot() }
    var input = ATContact(identifier: 5, x: 0.5, y: 0.25)
    callback(&input, 1, 0, context)
    callback(nil, 0, 1, context)
    for _ in 0..<100 where preview.snapshot.frameCount < 2 {
        try await Task.sleep(for: .milliseconds(5))
    }
    #expect(preview.snapshot.frameCount == 2)
    #expect(preview.snapshot.contacts.isEmpty)
    engine.setPreviewHandler(nil)
    callback(&input, 1, 2, context)
    await Task.yield()
    #expect(engine.readSnapshot().frameCount == 3)
    #expect(preview.snapshot.frameCount == 2)
}
