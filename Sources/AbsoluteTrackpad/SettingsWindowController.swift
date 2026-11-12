import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    static let shared = SettingsWindowController()
    private var window: NSWindow?

    func show() {
        if let window {
            if !window.isVisible { AppState.shared.beginPreview() }
            NSApplication.shared.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1040, height: 800),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "AbsoluteTrackpad"
        window.minSize = NSSize(width: 940, height: 720)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: SettingsView(state: .shared))
        window.delegate = self
        window.setFrameAutosaveName("AbsoluteTrackpad.Settings")
        window.center()
        self.window = window
        AppState.shared.beginPreview()
        NSApplication.shared.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) { AppState.shared.endPreview() }
}
