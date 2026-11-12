import AppKit
import Testing
@testable import AbsoluteTrackpad

@Suite(.serialized) @MainActor
struct StatusMenuTests {
    @Test func statusMenuExistsWithoutASettingsWindowAndSurvivesClosingOne() {
        _ = NSApplication.shared
        let controller = StatusMenuController(onToggle: {}, onSettings: {}, onQuit: {})
        defer { controller.shutdown() }
        #expect(controller.statusItem.isVisible)
        #expect(controller.statusItem.button?.title == "AT")
        #expect(controller.statusItem.menu === controller.menu)
        let settings = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
                                styleMask: [.titled, .closable], backing: .buffered, defer: false)
        settings.isReleasedWhenClosed = false
        settings.close()
        #expect(controller.statusItem.isVisible)
        #expect(controller.statusItem.menu === controller.menu)
        #expect(AppDelegate().applicationShouldTerminateAfterLastWindowClosed(NSApplication.shared) == false)
    }

    @Test func statusSwitchAndMenuActionsDoNotDependOnASettingsWindow() {
        _ = NSApplication.shared
        var toggles = 0, settings = 0, quits = 0
        let controller = StatusMenuController(onToggle: { toggles += 1 }, onSettings: { settings += 1 }, onQuit: { quits += 1 })
        defer { controller.shutdown() }
        let toggle = controller.modeSwitch
        #expect(NSApplication.shared.sendAction(toggle.action!, to: toggle.target, from: toggle))
        for item in controller.menu.items where item.action != nil {
            #expect(NSApplication.shared.sendAction(item.action!, to: item.target, from: item))
        }
        #expect(toggles == 1)
        #expect(settings == 1)
        #expect(quits == 1)
        controller.update(isOn: true, isBusy: false, message: nil)
        #expect(toggle.state == .on)
        controller.update(isOn: false, isBusy: true, message: nil)
        #expect(toggle.state == .off)
        #expect(!toggle.isEnabled)
    }
}
