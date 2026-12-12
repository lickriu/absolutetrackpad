import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    static let shared = SettingsWindowController()
    static let minimumContentSize = NSSize(width: 720, height: 450)
    private var window: NSWindow?

    func show() {
        if let window {
            if window.isMiniaturized { window.deminiaturize(nil) }
            NSApplication.shared.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 780, height: 480),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "AbsoluteTrackpad"
        window.titlebarAppearsTransparent = true
        window.contentMinSize = Self.minimumContentSize
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: SettingsView(state: .shared))
        window.delegate = self
        window.center()
        window.setFrameAutosaveName("AbsoluteTrackpad.Settings")
        self.window = window
        AppState.shared.beginPreview()
        NSApplication.shared.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowDidMiniaturize(_ notification: Notification) { AppState.shared.endPreview() }
    func windowDidDeminiaturize(_ notification: Notification) { AppState.shared.beginPreview() }

    func windowWillClose(_ notification: Notification) {
        AppState.shared.endPreview()
        window = nil
    }
}
