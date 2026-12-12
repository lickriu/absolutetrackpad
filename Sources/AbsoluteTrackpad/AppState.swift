import AppKit
import ApplicationServices
import Combine
import Observation
import TrackpadCore

struct DisplayInfo: Identifiable, Equatable {
    var id: UInt32
    var name: String
    var bounds: Area
    var isMain: Bool = false
    var aspectRatio: Double { bounds.width/bounds.height }
    static func current() -> [DisplayInfo] {
        NSScreen.screens.compactMap { screen in
            guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32 else { return nil }
            let frame = CGDisplayBounds(id)
            return DisplayInfo(id: id, name: screen.localizedName,
                bounds: Area(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height),
                isMain: id == CGMainDisplayID())
        }
    }
}

/// Only views that draw touches should depend on the current frame.
@MainActor @Observable
final class InputPreview {
    var snapshot = InputSnapshot()
}

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()
    enum Mode { case off, starting, on, stopping }
    @Published private(set) var mode: Mode = .off
    @Published private(set) var configuration = Configuration()
    @Published private(set) var displays = [DisplayInfo]()
    let preview = InputPreview()
    @Published private(set) var deviceWidth = 160.0
    @Published private(set) var deviceHeight = 100.0
    @Published private(set) var accessibilityGranted = AXIsProcessTrusted()
    @Published var message: String?
    @Published private(set) var isRecovering = true
    private lazy var engine = InputEngine { [weak self] message in self?.turnOff(reason: message) }
    private let gestures = GestureSession()
    private let hotKey = EmergencyHotKey()
    private var timer: Timer?
    private var subscriptions: [NSObjectProtocol] = []
    private var previewVisible = false
    private var operation: UUID?
    private let defaults = UserDefaults.standard
    private let configurationKey = "configuration.v1"

    var isOn: Bool { mode == .on }
    var isBusy: Bool { mode == .starting || mode == .stopping || isRecovering }
    var selectedDisplay: DisplayInfo? { displays.first { $0.id == configuration.displayID } }
    var deviceAspectRatio: Double { deviceWidth/deviceHeight }

    init() {
        displays = DisplayInfo.current()
        if let data = defaults.data(forKey: configurationKey) {
            do { configuration = try Configuration.decode(data) }
            catch { message = "Saved settings were invalid. Defaults have been loaded." }
        }
        if configuration.displayID == nil { configuration.displayID = displays.first?.id }
        hotKey.action = { [weak self] in self?.turnOff(reason: "Turned Off with the emergency shortcut.") }
        do { try hotKey.register(configuration.shortcut) } catch { message = error.localizedDescription }
        let center = NotificationCenter.default
        subscriptions.append(center.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshDisplays() }
        })
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            subscriptions.append(workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.pauseForSleep() }
            })
        }
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            subscriptions.append(workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, self.previewVisible, self.mode == .off else { return }
                    self.startPreviewCapture()
                }
            })
        }
        Task {
            do { try await gestures.recoverIfNeeded() } catch { message = error.localizedDescription }
            isRecovering = false
        }
    }

    func setEnabled(_ enabled: Bool) {
        if !enabled { turnOff(); return }
        guard !isBusy, !isOn else { return }
        refreshPermission()
        guard accessibilityGranted else { requestAccessibility(); return }
        guard let display = selectedDisplay else { message = "Select a connected monitor in Settings first."; return }
        let token = UUID(); operation = token; mode = .starting; message = nil
        Task {
            guard operation == token else { return }
            do {
                try engine.startCapture(); readDeviceSize()
                try hotKey.register(configuration.shortcut)
                try await gestures.start()
                guard operation == token else { return }
                try engine.enable(mapper: PositionMapper(input: configuration.inputArea, output: configuration.outputArea, display: display.bounds))
                mode = .on
                updateTimer()
            } catch {
                if operation == token { turnOff(reason: error.localizedDescription) }
            }
        }
    }

    func turnOff(reason: String? = nil) {
        let needsRestoration = mode != .off || gestures.isRunning
        operation = nil; engine.disable()
        if let reason { message = reason }
        if mode == .stopping { return }
        guard needsRestoration else { return }
        mode = .stopping
        updateTimer()
        Task {
            do { try await gestures.stop() } catch { message = error.localizedDescription }
            mode = .off
            if !previewVisible { engine.stopCapture() }
        }
    }

    func beginPreview() {
        guard !previewVisible else { return }
        previewVisible = true
        refreshPermission()
        startPreviewCapture()
        engine.setPreviewHandler { [weak self] in
            guard let self, self.previewVisible else { return }
            self.preview.snapshot = self.engine.readSnapshot()
        }
        preview.snapshot = engine.readSnapshot()
        updateTimer()
    }

    private func startPreviewCapture() {
        do { try engine.startCapture(); readDeviceSize() } catch { message = error.localizedDescription }
    }

    func endPreview() {
        guard previewVisible else { return }
        previewVisible = false
        engine.setPreviewHandler(nil)
        preview.snapshot = InputSnapshot()
        if mode == .off { engine.stopCapture() }
        updateTimer()
    }

    func update(_ value: Configuration) {
        guard !isOn, !isBusy, value != configuration, value.isValid else { return }
        let old = configuration
        configuration = value
        do {
            if old.shortcut != configuration.shortcut { try hotKey.register(configuration.shortcut) }
            defaults.set(try configuration.encoded(), forKey: configurationKey)
        } catch {
            configuration = old; try? hotKey.register(old.shortcut); message = error.localizedDescription
        }
    }

    func setInput(_ area: Area) { var value = configuration; value.inputArea = area.bounded(); update(value) }
    func setOutput(_ area: Area) { var value = configuration; value.outputArea = area.bounded(); update(value) }
    func selectDisplay(_ id: UInt32) {
        guard displays.contains(where: { $0.id == id }), id != configuration.displayID else { return }
        var value = configuration
        value.displayID = id
        value.outputArea = .full
        update(value)
    }
    func setRecordingShortcut(_ recording: Bool) {
        if recording { hotKey.unregister() }
        else { do { try hotKey.register(configuration.shortcut) } catch { message = error.localizedDescription } }
    }
    func requestAccessibility() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        accessibilityGranted = AXIsProcessTrustedWithOptions(options)
        message = "Enable AbsoluteTrackpad in Privacy & Security → Accessibility, then turn it On."
    }

    func openAccessibility() {
        requestAccessibility()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") { NSWorkspace.shared.open(url) }
    }

    func shutdown() {
        operation = nil; engine.setPreviewHandler(nil); engine.stopCapture()
        gestures.closeForTermination(); hotKey.shutdown(); timer?.invalidate()
    }

    private func readDeviceSize() {
        if let size = engine.deviceSize() {
            deviceWidth = size.width
            deviceHeight = size.height
        }
    }

    private func refreshDisplays() {
        let before = selectedDisplay
        displays = DisplayInfo.current()
        if mode != .off && before != selectedDisplay { turnOff(reason: "The selected monitor changed or disconnected. Review your mapping before enabling again.") }
    }

    private func pauseForSleep() {
        turnOff(reason: "Turned Off because the Mac slept or the session became inactive.")
        engine.stopCapture()
    }

    private func refreshPermission() {
        let trusted = AXIsProcessTrusted()
        if trusted != accessibilityGranted { accessibilityGranted = trusted }
    }

    // Keep the watchdog at 4 Hz while mapping. When Off, only Settings
    // needs to notice a permission change. A closed, idle app has no timer.
    private func updateTimer() {
        timer?.invalidate()
        timer = nil
        guard isOn || previewVisible else { return }
        let timer = Timer(timeInterval: isOn ? 0.25 : 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func tick() {
        refreshPermission()
        if isOn {
            if !accessibilityGranted || !engine.isHealthy || !gestures.isRunning {
                turnOff(reason: "Input access or the recovery helper stopped. Absolute mode has been turned Off.")
            } else { gestures.heartbeat() }
        }
    }
}
