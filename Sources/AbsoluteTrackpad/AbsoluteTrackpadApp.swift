import SwiftUI

@main
struct AbsoluteTrackpadApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var state = AppState.shared
    var body: some Scene {
        MenuBarExtra {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Image(systemName: "rectangle.and.hand.point.up.left").font(.title2).foregroundStyle(.tint)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("AbsoluteTrackpad").font(.headline)
                        Text(state.isOn ? "Absolute positioning" : "Normal trackpad").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Circle().fill(state.isOn ? Color.green : Color.secondary.opacity(0.4)).frame(width: 7, height: 7)
                }
                Toggle(isOn: Binding(get: { state.isOn }, set: { state.setEnabled($0) })) {
                    Text(state.isOn ? "On" : "Off").font(.title3.weight(.semibold))
                }.toggleStyle(.switch).disabled(state.isBusy)
                if state.isBusy { ProgressView().controlSize(.small) }
                if let message = state.message { Text(message).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                Divider()
                Button { SettingsWindowController.shared.show() } label: {
                    Label("Open Settings…", systemImage: "slider.horizontal.3").frame(maxWidth: .infinity, alignment: .leading)
                }
                Button("Quit AbsoluteTrackpad") { NSApplication.shared.terminate(nil) }.foregroundStyle(.secondary)
            }.buttonStyle(.plain).padding(18).frame(width: 278)
        } label: {
            Image(systemName: state.isOn ? "rectangle.inset.filled.and.person.filled" : "rectangle.and.hand.point.up.left")
                .accessibilityLabel("AbsoluteTrackpad \(state.isOn ? "On" : "Off")")
        }.menuBarExtraStyle(.window)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        if !AppState.shared.accessibilityGranted { SettingsWindowController.shared.show() }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        SettingsWindowController.shared.show(); return true
    }
    func applicationWillTerminate(_ notification: Notification) { AppState.shared.shutdown() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
