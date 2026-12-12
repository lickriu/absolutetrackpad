import SwiftUI
import TrackpadCore

/// Commit complete edits, not transient keystrokes such as the "1" in "1800".
struct AreaNumberField: View {
    @Binding var area: Area
    var metric: Area.Measurement
    var scale: Double
    var unit: String
    @State private var draft: String?
    @FocusState private var focused: Bool

    private var value: Double { area[metric] * scale }
    private var formatted: String {
        value.formatted(.number.precision(.fractionLength(0...1)).grouping(.never))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(metric.rawValue).font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 3) {
                TextField("", text: Binding(get: { draft ?? formatted }, set: { draft = $0 }))
                    .textFieldStyle(.plain).font(.callout).monospacedDigit().focused($focused)
                    .accessibilityLabel("\(metric.rawValue) in \(unit == "%" ? "percent" : "points")")
                    .onSubmit { focused = false }
                    .onChange(of: focused) { _, active in if !active { commit() } }
                    // Reset can change just one axis. Discard drafts for both.
                    .onChange(of: area) { _, _ in draft = nil }
                    .onChange(of: scale) { _, _ in draft = nil }
                if !focused {
                    Text(unit).font(.caption2).foregroundStyle(.secondary).accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 6).frame(height: 29)
            .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(
                focused ? Color.accentColor : .primary.opacity(0.09), lineWidth: focused ? 2 : 1))
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
        }
    }

    private func commit() {
        defer { draft = nil }
        guard let draft, draft != formatted, let number = try? Double(draft, format: .number, lenient: false),
              number.isFinite, number != value, scale > 0 else { return }
        area[metric] = number / scale
    }
}

extension Area {
    enum Measurement: String, CaseIterable {
        case width = "Width", height = "Height", centerX = "Center X", centerY = "Center Y"
        var isHorizontal: Bool { self == .width || self == .centerX }
    }

    subscript(metric: Measurement) -> Double {
        get {
            switch metric {
            case .width: width
            case .height: height
            case .centerX: center.x
            case .centerY: center.y
            }
        }
        set {
            guard newValue.isFinite else { return }
            let origin = center
            switch metric {
            case .width:
                width = min(1, max(0.01, newValue))
                x = origin.x - width / 2
            case .height:
                height = min(1, max(0.01, newValue))
                y = origin.y - height / 2
            case .centerX: x = newValue - width / 2
            case .centerY: y = newValue - height / 2
            }
            self = bounded()
        }
    }
}
