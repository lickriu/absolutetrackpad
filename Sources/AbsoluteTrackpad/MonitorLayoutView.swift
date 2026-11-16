import SwiftUI
import TrackpadCore

/// Quartz and this canvas both use a top-left origin. Never use NSScreen.frame
/// here: its bottom-left origin would flip vertically stacked displays.
struct MonitorLayoutView: View {
    var displays: [DisplayInfo]
    var selectedID: UInt32?
    var outputArea: Area
    var mappedPoint: Point?
    var onSelect: (UInt32) -> Void

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .textBackgroundColor))
                if let layout = DesktopLayout(displays: displays.map(\.bounds)) {
                    let canvas = Area(x: 18, y: 18, width: max(1, proxy.size.width - 36),
                                      height: max(1, proxy.size.height - 36))
                    ForEach(Array(displays.enumerated()), id: \.element.id) { index, display in
                        let frame = layout.project(display.bounds, into: canvas)
                        monitor(display, number: index + 1, size: CGSize(width: frame.width, height: frame.height))
                            .frame(width: frame.width, height: frame.height)
                            .position(x: frame.center.x, y: frame.center.y)
                    }
                } else {
                    ContentUnavailableView("No connected monitors", systemImage: "display")
                        .frame(width: proxy.size.width, height: proxy.size.height)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.primary.opacity(0.1)))
        }
        .frame(height: 200)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Connected monitors in their macOS arrangement")
    }

    private func monitor(_ display: DisplayInfo, number: Int, size: CGSize) -> some View {
        let selected = display.id == selectedID
        return Button { onSelect(display.id) } label: {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 5)
                    .fill(selected ? Color.accentColor.opacity(0.09) : Color.primary.opacity(0.045))
                if selected {
                    Rectangle().fill(Color.accentColor.opacity(0.2))
                        .overlay(Rectangle().strokeBorder(Color.accentColor.opacity(0.7), lineWidth: 1))
                        .frame(width: outputArea.width * size.width, height: outputArea.height * size.height)
                        .offset(x: outputArea.x * size.width, y: outputArea.y * size.height)
                }
                VStack(spacing: 5) {
                    Text("\(number)").font(.system(size: size.height > 70 ? 23 : 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(selected ? Color.accentColor : Color.primary)
                    if size.width > 100 && size.height > 85 {
                        Text(display.name).font(.caption.weight(.medium)).foregroundStyle(Color.primary).lineLimit(1)
                        Text("\(Int(display.bounds.width)) × \(Int(display.bounds.height))")
                            .font(.system(size: 10, design: .monospaced)).foregroundStyle(Color.secondary)
                    }
                }
                .padding(8).frame(width: size.width, height: size.height)
                if display.isMain && size.width > 40 {
                    Capsule().fill(selected ? Color.accentColor : Color.secondary)
                        .frame(width: min(44, size.width * 0.4), height: 3)
                        .position(x: size.width / 2, y: 7)
                }
                if selected, let point = mappedPoint {
                    Image(systemName: "plus").font(.system(size: 13, weight: .bold)).foregroundStyle(.green)
                        .position(x: point.x * size.width, y: point.y * size.height)
                }
                RoundedRectangle(cornerRadius: 5)
                    .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.22), lineWidth: selected ? 2 : 1)
            }
            .frame(width: size.width, height: size.height)
            .clipShape(RoundedRectangle(cornerRadius: 5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("\(number): \(display.name)\(display.isMain ? " (main display)" : "") — \(selected ? "current mapping destination" : "click to map the whole monitor")")
        .accessibilityLabel("Monitor \(number), \(display.name)\(display.isMain ? ", main display" : "")")
        .accessibilityValue(selected ? "Selected" : "Not selected")
        .accessibilityHint("Select this monitor as the mapping destination")
    }
}
