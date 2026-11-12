import AppKit

/// Owned by the application delegate, independently of every settings window.
@MainActor
final class StatusMenuController: NSObject {
    let statusItem: NSStatusItem
    let menu = NSMenu()
    let modeItem = NSMenuItem(title: "Off", action: nil, keyEquivalent: "")
    private let messageItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let onToggle: () -> Void
    private let onSettings: () -> Void
    private let onQuit: () -> Void

    init(onToggle: @escaping () -> Void, onSettings: @escaping () -> Void, onQuit: @escaping () -> Void) {
        self.onToggle = onToggle; self.onSettings = onSettings; self.onQuit = onQuit
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        statusItem.autosaveName = "AbsoluteTrackpad.StatusItem"
        statusItem.behavior = []
        statusItem.isVisible = true
        if let button = statusItem.button {
            let icon = NSImage(systemSymbolName: "rectangle.and.hand.point.up.left", accessibilityDescription: "AbsoluteTrackpad")
            icon?.isTemplate = true
            button.image = icon
            button.imagePosition = .imageLeading
            button.title = "AT"
            button.font = .systemFont(ofSize: 12, weight: .medium)
            button.identifier = NSUserInterfaceItemIdentifier("AbsoluteTrackpad.StatusItem")
            button.setAccessibilityLabel("AbsoluteTrackpad menu")
        }
        menu.autoenablesItems = false
        let heading = NSMenuItem(title: "AbsoluteTrackpad", action: nil, keyEquivalent: "")
        heading.isEnabled = false; menu.addItem(heading)

        modeItem.target = self; modeItem.action = #selector(toggle)
        menu.addItem(modeItem)
        messageItem.isEnabled = false; messageItem.isHidden = true; menu.addItem(messageItem)
        menu.addItem(.separator())
        let settings = NSMenuItem(title: "Open Settings…", action: #selector(openSettings), keyEquivalent: "")
        settings.target = self; menu.addItem(settings)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit AbsoluteTrackpad", action: #selector(quit), keyEquivalent: "")
        quit.target = self; menu.addItem(quit)
        statusItem.menu = menu
        update(isOn: false, isBusy: false, message: nil)
    }

    func update(isOn: Bool, isBusy: Bool, message: String?) {
        modeItem.title = isOn ? "On" : "Off"
        modeItem.isEnabled = !isBusy
        statusItem.button?.toolTip = "AbsoluteTrackpad — \(isOn ? "On" : "Off"). Click for controls."
        messageItem.title = String((message ?? "").prefix(100))
        messageItem.isHidden = message?.isEmpty != false
    }

    func shutdown() { NSStatusBar.system.removeStatusItem(statusItem) }
    @objc private func toggle() { onToggle() }
    @objc private func openSettings() { onSettings() }
    @objc private func quit() { onQuit() }
}
