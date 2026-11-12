import SwiftUI
import TrackpadCore

struct AreaEditor: View {
    var area: Area
    var surfaceAspect: Double
    var lockedRatio: Double?
    var label: String
    var contacts: [Contact] = []
    var ownerID: Int32?
    var mappedPoint: Point?
    var onChange: (Area) -> Void
    @State private var dragOrigin: Area?
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 14).fill(Color(nsColor: .textBackgroundColor))
                grid(size: size)
                RoundedRectangle(cornerRadius: 14).strokeBorder(.primary.opacity(0.14), lineWidth: 1)
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color.accentColor.opacity(isEnabled ? 0.13 : 0.07))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color.accentColor.opacity(0.85), lineWidth: 1.5))
                    .overlay {
                        if area.width*size.width > 95 && area.height*size.height > 28 {
                            Text(label).font(.caption.weight(.medium)).foregroundStyle(Color.accentColor)
                        }
                    }
                    .frame(width: area.width*size.width, height: area.height*size.height)
                    .offset(x: area.x*size.width, y: area.y*size.height)
                    .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                        if dragOrigin == nil { dragOrigin = area }
                        guard let origin = dragOrigin else { return }
                        onChange(Area(x: origin.x+value.translation.width/size.width,
                                      y: origin.y+value.translation.height/size.height, width: origin.width, height: origin.height).bounded())
                    }.onEnded { _ in dragOrigin = nil })
                ForEach(0..<4) { corner in
                    let right = corner == 1 || corner == 3
                    let bottom = corner >= 2
                    Circle().fill(Color(nsColor: .windowBackgroundColor))
                        .overlay(Circle().strokeBorder(Color.accentColor, lineWidth: 2))
                        .frame(width: 10, height: 10).contentShape(Rectangle().inset(by: -8))
                        .offset(x: (area.x+(right ? area.width : 0))*size.width-5,
                                y: (area.y+(bottom ? area.height : 0))*size.height-5)
                        .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                            if dragOrigin == nil { dragOrigin = area }
                            guard let original = dragOrigin else { return }
                            onChange(resize(original, right: right, bottom: bottom,
                                            dx: value.translation.width/size.width, dy: value.translation.height/size.height))
                        }.onEnded { _ in dragOrigin = nil })
                        .accessibilityLabel("Resize \(bottom ? "bottom" : "top") \(right ? "right" : "left") corner")
                }
                ForEach(contacts, id: \.id) { contact in
                    Circle().fill(contact.id == ownerID ? Color.green : Color.accentColor)
                        .frame(width: 9, height: 9)
                        .overlay(Circle().stroke(.white.opacity(0.9), lineWidth: 1.5))
                        .offset(x: contact.position.x*size.width-4.5, y: (1-contact.position.y)*size.height-4.5)
                        .allowsHitTesting(false)
                }
                if let point = mappedPoint {
                    Image(systemName: "plus").font(.system(size: 16, weight: .bold)).foregroundStyle(.green)
                        .position(x: point.x*size.width, y: point.y*size.height).allowsHitTesting(false)
                }
            }
        }
        .aspectRatio(surfaceAspect, contentMode: .fit)
        .padding(6)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private func grid(size: CGSize) -> some View {
        Path { path in
            for step in 1..<4 {
                let x = size.width*Double(step)/4, y = size.height*Double(step)/4
                path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height))
                path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y))
            }
        }.stroke(.primary.opacity(0.055), style: StrokeStyle(lineWidth: 1, dash: [3, 4])).allowsHitTesting(false)
    }

    private func resize(_ original: Area, right: Bool, bottom: Bool, dx: Double, dy: Double) -> Area {
        let anchorX = original.x + (right ? 0 : original.width)
        let anchorY = original.y + (bottom ? 0 : original.height)
        var w = max(0.01, original.width + (right ? dx : -dx))
        var h = max(0.01, original.height + (bottom ? dy : -dy))
        let maxW = right ? 1-anchorX : anchorX, maxH = bottom ? 1-anchorY : anchorY
        if let ratio = lockedRatio {
            if abs(dx) >= abs(dy*ratio) { h = w/ratio } else { w = h*ratio }
            w = min(maxW, min(maxH*ratio, w)); h = w/ratio
            let minimumW = max(0.01, 0.01*ratio)
            guard w >= minimumW else { return original }
        } else { w = min(maxW, w); h = min(maxH, h) }
        return Area(x: right ? anchorX : anchorX-w, y: bottom ? anchorY : anchorY-h, width: w, height: h).bounded()
    }
}
