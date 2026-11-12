import Foundation

public struct EmergencyShortcut: Codable, Equatable, Sendable {
    public var keyCode: UInt32
    public var command: Bool
    public var option: Bool
    public var control: Bool
    public var shift: Bool
    public init(keyCode: UInt32 = 53, command: Bool = true, option: Bool = false,
                control: Bool = true, shift: Bool = false) {
        self.keyCode = keyCode; self.command = command; self.option = option
        self.control = control; self.shift = shift
    }
    public var isValid: Bool { keyCode < 128 && (command || option || control) }
}

public struct Configuration: Codable, Equatable, Sendable {
    public var version = 1
    public var displayID: UInt32?
    public var inputArea = Area(x: 0.1, y: 0.1, width: 0.8, height: 0.8)
    public var outputArea = Area.full
    public var lockAspectRatio = true
    public var shortcut = EmergencyShortcut()
    public init() {}
    public var isValid: Bool { version == 1 && inputArea.isValidRegion && outputArea.isValidRegion && shortcut.isValid }
    public func encoded() throws -> Data {
        guard isValid else { throw ConfigurationError.invalid }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
    public static func decode(_ data: Data) throws -> Configuration {
        let result = try JSONDecoder().decode(Self.self, from: data)
        guard result.isValid else { throw ConfigurationError.invalid }
        return result
    }
}

public enum ConfigurationError: Error { case invalid }
