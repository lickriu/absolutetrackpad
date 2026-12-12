import Foundation

public struct Point: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
}

/// Top-left origin. Fractions for input/output regions; display points for bounds.
public struct Area: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double
    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }
    public static let full = Area(x: 0, y: 0, width: 1, height: 1)
    public var center: Point { Point(x: x + width / 2, y: y + height / 2) }
    public var isValidRegion: Bool {
        [x, y, width, height].allSatisfy(\.isFinite) && x >= 0 && y >= 0 &&
        width >= 0.01 && height >= 0.01 && x + width <= 1.000_001 && y + height <= 1.000_001
    }
    public func bounded() -> Area {
        guard [x, y, width, height].allSatisfy(\.isFinite) else { return .full }
        let w = min(1, max(0.01, width)), h = min(1, max(0.01, height))
        return Area(x: min(1-w, max(0, x)), y: min(1-h, max(0, y)), width: w, height: h)
    }
}

public struct PositionMapper: Sendable {
    public let input: Area
    public let output: Area
    public let display: Area
    private let target: Area?

    public init(input: Area, output: Area, display: Area) {
        self.input = input; self.output = output; self.display = display
        // Geometry is fixed for a mapping session. Validate and project it once.
        guard input.isValidRegion, output.isValidRegion,
              display.x.isFinite, display.y.isFinite, display.width.isFinite, display.height.isFinite,
              display.width > 0, display.height > 0 else { target = nil; return }
        // Quartz excludes the right and bottom edges of each display.
        target = Area(x: display.x + output.x * display.width, y: display.y + output.y * display.height,
                      width: max(0, output.width * display.width - 1),
                      height: max(0, output.height * display.height - 1))
    }

    /// Private multitouch input has its origin at bottom-left; all UI/output is top-left.
    public func map(_ contact: Point) -> Point? {
        guard let target, contact.x.isFinite, contact.y.isFinite else { return nil }
        let u = min(1, max(0, (contact.x-input.x)/input.width))
        let v = min(1, max(0, (1-contact.y-input.y)/input.height))
        return Point(x: target.x + u * target.width, y: target.y + v * target.height)
    }
}
