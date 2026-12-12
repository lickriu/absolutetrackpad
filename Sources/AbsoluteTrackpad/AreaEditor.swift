import SwiftUI
import TrackpadCore

struct AreaEditor: View {
    var area: Area
    var surfaceAspect: Double
    var side: MappingSide
    var preview: InputPreview
    var mapper: PositionMapper?
    var onChange: (Area) -> Void
    @GestureState private var dragOrigin: Area?
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let selection = CGRect(x: area.x * size.width, y: area.y * size.height,
                                   width: area.width * size.width, height: area.height * size.height)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 9).fill(.primary.opacity(0.045))
                    .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(.primary.opacity(0.1)))
                grid(in: size).fill(.primary.opacity(0.18)).allowsHitTesting(false).accessibilityHidden(true)
                RoundedRectangle(cornerRadius: 6)
                    .fill(side.tint.opacity(0.12))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(side.tint, lineWidth: 1.5))
                    .overlay {
                        if min(selection.width, selection.height) > 30 {
                            Image(systemName: "plus").font(.system(size: 13, weight: .medium))
                                .foregroundStyle(side.tint.opacity(0.8))
                                .accessibilityHidden(true)
                        }
                    }
                    .frame(width: selection.width, height: selection.height)
                    .contentShape(Rectangle())
                    .offset(x: selection.minX, y: selection.minY)
                    .gesture(drag(in: size))
                if isEnabled {
                    ForEach(0..<4) { corner in
                        let right = corner % 2 == 1, bottom = corner >= 2
                        RoundedRectangle(cornerRadius: 3).fill(.white)
                            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(side.tint, lineWidth: 1.5))
                            .frame(width: 10, height: 10)
                            .contentShape(Rectangle().inset(by: -6))
                            .offset(x: (right ? selection.maxX : selection.minX) - 5,
                                    y: (bottom ? selection.maxY : selection.minY) - 5)
                            .gesture(drag(in: size, corner: corner))
                            .accessibilityLabel("Resize \(bottom ? "bottom" : "top") \(right ? "right" : "left") corner")
                    }
                }
                TouchOverlay(preview: preview, side: side, mapper: mapper)
                    .allowsHitTesting(false)
            }
            .coordinateSpace(name: side.title)
        }
        .aspectRatio(surfaceAspect, contentMode: .fit)
        .padding(6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(side.title) area")
    }

    private func grid(in size: CGSize) -> Path {
        var dots = Path()
        let columns = Int(size.width / 28), rows = Int(size.height / 28)
        for x in -columns...columns {
            for y in -rows...rows {
                dots.addEllipse(in: CGRect(x: size.width / 2 + CGFloat(x * 14) - 0.8,
                                           y: size.height / 2 + CGFloat(y * 14) - 0.8,
                                           width: 1.6, height: 1.6))
            }
        }
        return dots
    }

    private func drag(in size: CGSize, corner: Int? = nil) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named(side.title))
            .updating($dragOrigin) { _, origin, _ in if origin == nil { origin = area } }
            .onChanged { value in
                guard isEnabled, size.width > 0, size.height > 0 else { return }
                let origin = dragOrigin ?? area
                let dx = value.translation.width / size.width, dy = value.translation.height / size.height
                if let corner {
                    onChange(origin.resized(right: corner % 2 == 1, bottom: corner >= 2, dx: dx, dy: dy))
                } else {
                    onChange(Area(x: origin.x + dx, y: origin.y + dy,
                                  width: origin.width, height: origin.height).bounded())
                }
            }
    }
}

extension Area {
    func resized(right: Bool, bottom: Bool, dx: Double, dy: Double) -> Area {
        let anchorX = x + (right ? 0 : width)
        let anchorY = y + (bottom ? 0 : height)
        let w = min(right ? 1 - anchorX : anchorX, max(0.01, width + (right ? dx : -dx)))
        let h = min(bottom ? 1 - anchorY : anchorY, max(0.01, height + (bottom ? dy : -dy)))
        return Area(x: right ? anchorX : anchorX - w, y: bottom ? anchorY : anchorY - h,
                    width: w, height: h).bounded()
    }
}

/// The diagrams use the same mapper and display bounds as the pointer.
struct TouchOverlay: View {
    let preview: InputPreview
    let side: MappingSide
    let mapper: PositionMapper?

    var body: some View {
        let frame = preview.snapshot
        GeometryReader { proxy in
            let size = proxy.size
            if side == .input {
                ForEach(frame.contacts, id: \.id) { contact in
                    Circle().fill(contact.id == frame.ownerID ? Color.green : side.tint)
                        .frame(width: 11, height: 11).overlay(Circle().stroke(.white, lineWidth: 1.5))
                        .position(x: contact.position.x * size.width, y: (1 - contact.position.y) * size.height)
                }
            } else if let mapper, let point = frame.previewPoint(using: mapper) {
                Circle().fill(side.tint).frame(width: 11, height: 11)
                    .overlay(Circle().stroke(.white, lineWidth: 1.5))
                    .background(Circle().fill(side.tint.opacity(0.22)).padding(-6))
                    .position(x: point.x * size.width, y: point.y * size.height)
            }
        }.accessibilityHidden(true)
    }
}

extension InputSnapshot {
    func previewPoint(using mapper: PositionMapper) -> Point? {
        let contact = active ? contacts.first { $0.id == ownerID } : contacts.first
        guard let contact, let point = mapper.map(contact.position) else { return nil }
        let display = mapper.display
        return Point(x: (point.x - display.x) / display.width, y: (point.y - display.y) / display.height)
    }
}
