import Carbon
import TrackpadCore

@MainActor
final class EmergencyHotKey {
    private var reference: EventHotKeyRef?
    private var handler: EventHandlerRef?
    var action: () -> Void = {}

    init() {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            guard let context else { return OSStatus(eventNotHandledErr) }
            let owner = Unmanaged<EmergencyHotKey>.fromOpaque(context).takeUnretainedValue()
            Task { @MainActor in owner.action() }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    func register(_ shortcut: EmergencyShortcut) throws {
        unregister()
        var modifiers: UInt32 = 0
        if shortcut.command { modifiers |= UInt32(cmdKey) }
        if shortcut.option { modifiers |= UInt32(optionKey) }
        if shortcut.control { modifiers |= UInt32(controlKey) }
        if shortcut.shift { modifiers |= UInt32(shiftKey) }
        let identifier = EventHotKeyID(signature: 0x41545044, id: 1)
        let result = RegisterEventHotKey(shortcut.keyCode, modifiers, identifier, GetApplicationEventTarget(), 0, &reference)
        guard result == noErr else { throw InputError.message("That emergency shortcut is already in use. Choose another combination.") }
    }

    func unregister() { if let reference { UnregisterEventHotKey(reference) }; reference = nil }

    func shutdown() {
        unregister()
        if let handler { RemoveEventHandler(handler) }; handler = nil
    }
}
