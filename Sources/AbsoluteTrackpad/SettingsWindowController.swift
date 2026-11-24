import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    static let shared = SettingsWindowController()
    static let minimumContentSize = NSSize(width: 800, height: 540)
    private var window: NSWindow?

    func show() {
        if let window {
            if !window.isVisible { AppState.shared.beginPreview() }
            NSApplication.shared.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 880, height: 580),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "AbsoluteTrackpad"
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

    func windowWillClose(_ notification: Notification) { AppState.shared.endPreview() }
}
