import Foundation

/// Fits the global, top-left-origin display arrangement into a canvas without
/// changing relative sizes, gaps, or offsets. Global display origins may be negative.
public struct DesktopLayout: Sendable {
    public let bounds: Area

    public init?(displays: [Area]) {
        guard !displays.isEmpty,
              displays.allSatisfy({ area in
                  [area.x, area.y, area.width, area.height, area.x + area.width, area.y + area.height].allSatisfy(\.isFinite)
                      && area.width > 0 && area.height > 0
              }) else { return nil }
        let left = displays.map(\.x).min()!
        let top = displays.map(\.y).min()!
        let right = displays.map { $0.x + $0.width }.max()!
        let bottom = displays.map { $0.y + $0.height }.max()!
        guard (right - left).isFinite, (bottom - top).isFinite else { return nil }
        bounds = Area(x: left, y: top, width: right - left, height: bottom - top)
    }

    public func project(_ area: Area, into canvas: Area) -> Area {
        let scale = min(canvas.width / bounds.width, canvas.height / bounds.height)
        let left = canvas.x + (canvas.width - bounds.width * scale) / 2
        let top = canvas.y + (canvas.height - bounds.height * scale) / 2
        return Area(x: left + (area.x - bounds.x) * scale,
                    y: top + (area.y - bounds.y) * scale,
                    width: area.width * scale, height: area.height * scale)
    }
}
