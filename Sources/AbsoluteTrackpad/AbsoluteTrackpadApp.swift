import SwiftUI

@main
struct AbsoluteTrackpadApp: App {
    var body: some Scene {
        MenuBarExtra("AbsoluteTrackpad", systemImage: "rectangle.and.hand.point.up.left") {
            Text("AbsoluteTrackpad")
            Text("Off — input engine not connected")
            Divider()
            SettingsLink { Text("Open Settings…") }
            Button("Quit") { NSApplication.shared.terminate(nil) }.keyboardShortcut("q")
        }
        Settings {
            VStack(alignment: .leading, spacing: 12) {
                Text("AbsoluteTrackpad").font(.largeTitle.bold())
                Text("Absolute positioning for your MacBook trackpad.")
                Text("Mapping controls are being connected.").foregroundStyle(.secondary)
            }.padding(32).frame(width: 640, height: 380, alignment: .topLeading)
        }
    }
}
