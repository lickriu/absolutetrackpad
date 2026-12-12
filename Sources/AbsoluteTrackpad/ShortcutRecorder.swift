import SwiftUI
import TrackpadCore

struct ShortcutRecorder: View {
    var shortcut: EmergencyShortcut
    var onChange: (EmergencyShortcut) -> Void
    var onRecordingChange: (Bool) -> Void
    @State private var recording = false
    var body: some View {
        Button { recording = true } label: {
            Label(shortcut.displayName, systemImage: "keyboard")
                .font(.system(size: 12, weight: .medium)).foregroundStyle(.primary)
        }
        .accessibilityLabel("Change emergency off shortcut")
        .accessibilityValue(shortcut.displayName)
        .help("Click to record a new shortcut")
        .onChange(of: recording) { _, active in onRecordingChange(active) }
        .sheet(isPresented: $recording) {
            VStack(spacing: 16) {
                Image(systemName: "keyboard").font(.largeTitle).foregroundStyle(.tint)
                Text("Emergency Off shortcut").font(.headline)
                Text("Press a key with Control, Option, or Command.\nEscape cancels recording.").multilineTextAlignment(.center).foregroundStyle(.secondary)
                KeyCapture { value in if let value { onChange(value) }; recording = false }.frame(width: 1, height: 1)
                Button("Cancel") { recording = false }
            }.padding(30).frame(width: 350)
        }
    }
}

private struct KeyCapture: NSViewRepresentable {
    var onKey: (EmergencyShortcut?) -> Void
    func makeNSView(context: Context) -> CaptureView {
        let view = CaptureView(); view.onKey = onKey
        DispatchQueue.main.async { view.window?.makeFirstResponder(view) }
        return view
    }
    func updateNSView(_ nsView: CaptureView, context: Context) {}
}

private final class CaptureView: NSView {
    var onKey: ((EmergencyShortcut?) -> Void)?
    override var acceptsFirstResponder: Bool { true }
    override func keyDown(with event: NSEvent) {
        let flags = event.modifierFlags
        if event.keyCode == 53 && flags.intersection([.command, .option, .control, .shift]).isEmpty { onKey?(nil); return }
        let value = EmergencyShortcut(keyCode: UInt32(event.keyCode), command: flags.contains(.command), option: flags.contains(.option),
                                      control: flags.contains(.control), shift: flags.contains(.shift))
        if value.isValid { onKey?(value) } else { NSSound.beep() }
    }
}

extension EmergencyShortcut {
    var displayName: String {
        let keys: [UInt32: String] = [0:"A",1:"S",2:"D",3:"F",4:"H",5:"G",6:"Z",7:"X",8:"C",9:"V",11:"B",12:"Q",13:"W",14:"E",15:"R",16:"Y",17:"T",18:"1",19:"2",20:"3",21:"4",22:"6",23:"5",24:"=",25:"9",26:"7",27:"−",28:"8",29:"0",30:"]",31:"O",32:"U",33:"[",34:"I",35:"P",36:"↩",37:"L",38:"J",39:"'",40:"K",41:";",42:"\\",43:",",44:"/",45:"N",46:"M",47:".",48:"⇥",49:"Space",50:"`",51:"⌫",53:"Esc",123:"←",124:"→",125:"↓",126:"↑"]
        return (control ? "⌃" : "") + (option ? "⌥" : "") + (shift ? "⇧" : "") + (command ? "⌘" : "") + (keys[keyCode] ?? "Key \(keyCode)")
    }
}
