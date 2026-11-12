import Foundation
import Darwin

@MainActor
final class GestureSession {
    private var process: Process?
    private var input: Pipe?
    private var output: Pipe?
    private var lastHeartbeat = 0.0
    let journalURL: URL

    init() {
        journalURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AbsoluteTrackpad", isDirectory: true).appendingPathComponent("gesture-recovery.plist")
        signal(SIGPIPE, SIG_IGN)
    }

    var isRunning: Bool { process?.isRunning == true }

    func recoverIfNeeded() async throws {
        guard FileManager.default.fileExists(atPath: journalURL.path) else { return }
        let child = try launch(mode: "--restore")
        defer { clear() }
        let reply = await Self.readLine(fd: output!.fileHandleForReading.fileDescriptor)
        try await finish(child)
        guard reply == "RESTORED" else { throw InputError.message(reply ?? "Could not recover previous gesture settings.") }
    }

    func start() async throws {
        guard process == nil else { throw InputError.message("The previous input session is still stopping.") }
        let child = try launch(mode: "--watch")
        let reply = await Self.readLine(fd: output!.fileHandleForReading.fileDescriptor)
        guard reply == "READY", child.isRunning else {
            try? input?.fileHandleForWriting.close()
            try? await finish(child)
            clear()
            throw InputError.message(reply?.replacingOccurrences(of: "ERROR ", with: "") ?? "The gesture recovery helper did not respond.")
        }
        heartbeat()
    }

    func heartbeat() {
        let now = ProcessInfo.processInfo.systemUptime
        guard isRunning, now-lastHeartbeat >= 0.4 else { return }
        do { try input?.fileHandleForWriting.write(contentsOf: Data([0x50])); lastHeartbeat = now }
        catch { try? input?.fileHandleForWriting.close() }
    }

    func stop() async throws {
        guard let child = process else { return }
        try? input?.fileHandleForWriting.close()
        defer { clear() }
        try await finish(child)
        guard !FileManager.default.fileExists(atPath: journalURL.path) else {
            throw InputError.message("Gesture settings could not be restored. Keep the recovery file and reopen the app to retry.")
        }
    }

    /// Closing the parent pipe is sufficient even when a normal async shutdown cannot run.
    func closeForTermination() { try? input?.fileHandleForWriting.close() }

    private func launch(mode: String) throws -> Process {
        try FileManager.default.createDirectory(at: journalURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let helper = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/TrackpadGuard")
        guard FileManager.default.isExecutableFile(atPath: helper.path) else {
            throw InputError.message("The recovery helper is missing. Open the packaged AbsoluteTrackpad.app.")
        }
        let child = Process(), input = Pipe(), output = Pipe()
        child.executableURL = helper
        child.arguments = [mode, String(ProcessInfo.processInfo.processIdentifier), journalURL.path]
        child.standardInput = input; child.standardOutput = output; child.standardError = FileHandle.nullDevice
        try child.run()
        // Only the parent owns the write end; its death reliably sends EOF.
        try input.fileHandleForReading.close(); try output.fileHandleForWriting.close()
        self.process = child; self.input = input; self.output = output; lastHeartbeat = 0
        return child
    }

    private func clear() {
        try? input?.fileHandleForWriting.close(); try? output?.fileHandleForReading.close()
        process = nil; input = nil; output = nil
    }

    private func finish(_ child: Process) async throws {
        let ended = await Task.detached {
            let deadline = ProcessInfo.processInfo.systemUptime + 4
            while child.isRunning && ProcessInfo.processInfo.systemUptime < deadline { usleep(20_000) }
            return !child.isRunning
        }.value
        guard ended else { throw InputError.message("Gesture restoration is taking too long. The recovery helper is still running.") }
        guard child.terminationStatus == 0 else { throw InputError.message("The recovery helper reported a problem. Reopen the app to retry restoring gesture settings.") }
    }

    private nonisolated static func readLine(fd: Int32) async -> String? {
        let ownedFD = dup(fd)
        guard ownedFD >= 0 else { return nil }
        return await Task.detached {
            defer { close(ownedFD) }
            let deadline = ProcessInfo.processInfo.systemUptime + 3
            var bytes = [UInt8]()
            while bytes.count < 4096 && ProcessInfo.processInfo.systemUptime < deadline {
                var descriptor = pollfd(fd: ownedFD, events: Int16(POLLIN | POLLHUP), revents: 0)
                if poll(&descriptor, 1, 50) > 0 {
                    var byte: UInt8 = 0
                    guard read(ownedFD, &byte, 1) == 1 else { break }
                    if byte == 10 { return String(bytes: bytes, encoding: .utf8) }
                    bytes.append(byte)
                }
            }
            return nil
        }.value
    }
}
