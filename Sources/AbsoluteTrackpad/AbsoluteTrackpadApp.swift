import AppKit
import Combine

@main
struct AbsoluteTrackpadApp {
    @MainActor static func main() {
        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)
        let delegate = AppDelegate()
        application.delegate = delegate
        withExtendedLifetime(delegate) { application.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusMenu: StatusMenuController?
    private var statusSubscription: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMainMenu()
        let state = AppState.shared
        statusMenu = StatusMenuController(
            onToggle: { state.setEnabled(!state.isOn) },
            onSettings: { SettingsWindowController.shared.show() },
            onQuit: { NSApplication.shared.terminate(nil) }
        )
        // Contact-preview frames do not need to redraw the status item.
        statusSubscription = Publishers.CombineLatest3(state.$mode, state.$isRecovering, state.$message)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] mode, recovering, message in
                MainActor.assumeIsolated {
                    self?.statusMenu?.update(isOn: mode == .on,
                        isBusy: mode == .starting || mode == .stopping || recovering, message: message)
                }
            }
        if !state.accessibilityGranted { SettingsWindowController.shared.show() }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        SettingsWindowController.shared.show(); return true
    }
    func applicationWillTerminate(_ notification: Notification) {
        AppState.shared.shutdown(); statusSubscription?.cancel(); statusMenu?.shutdown()
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    private func installMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem(); main.addItem(appItem)
        let appMenu = NSMenu(title: "AbsoluteTrackpad"); appItem.submenu = appMenu
        let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self; appMenu.addItem(settings)
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit AbsoluteTrackpad", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let editItem = NSMenuItem(); main.addItem(editItem)
        let edit = NSMenu(title: "Edit"); editItem.submenu = edit
        for (title, action, key) in [("Undo", "undo:", "z"), ("Cut", "cut:", "x"), ("Copy", "copy:", "c"),
                                     ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a")] {
            edit.addItem(withTitle: title, action: Selector(action), keyEquivalent: key)
        }
        let windowItem = NSMenuItem(); main.addItem(windowItem)
        let window = NSMenu(title: "Window"); windowItem.submenu = window
        window.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        window.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        NSApplication.shared.windowsMenu = window
        NSApplication.shared.mainMenu = main
    }

    @objc private func openSettings() { SettingsWindowController.shared.show() }
}
