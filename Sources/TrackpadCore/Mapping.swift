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
    public func fitting(aspectRatio: Double, surfaceAspectRatio: Double) -> Area {
        guard aspectRatio.isFinite, aspectRatio > 0, surfaceAspectRatio.isFinite, surfaceAspectRatio > 0 else { return self }
        let ratio = aspectRatio / surfaceAspectRatio
        let current = bounded()
        let w = min(current.width, current.height * ratio)
        let h = w / ratio
        guard w >= 0.01, h >= 0.01 else { return current }
        return Area(x: current.center.x-w/2, y: current.center.y-h/2, width: w, height: h).bounded()
    }
}

public struct PositionMapper: Sendable {
    public var input: Area
    public var output: Area
    public var display: Area
    public init(input: Area, output: Area, display: Area) {
        self.input = input; self.output = output; self.display = display
    }
    /// Private multitouch input has its origin at bottom-left; all UI/output is top-left.
    public func map(_ contact: Point) -> Point? {
        guard input.isValidRegion, output.isValidRegion,
              contact.x.isFinite, contact.y.isFinite,
              [display.x, display.y, display.width, display.height].allSatisfy(\.isFinite),
              display.width > 0, display.height > 0 else { return nil }
        let u = min(1, max(0, (contact.x-input.x)/input.width))
        let v = min(1, max(0, (1-contact.y-input.y)/input.height))
        // A display's max coordinate is exclusive. Keep its right/bottom edge on that display.
        let left = display.x + output.x*display.width
        let top = display.y + output.y*display.height
        return Point(x: left + u*max(0, output.width*display.width-1),
                     y: top + v*max(0, output.height*display.height-1))
    }
}
