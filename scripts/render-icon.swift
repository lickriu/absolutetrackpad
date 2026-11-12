import AppKit

let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
for (name, pixels) in [("icon_16x16", 16), ("icon_16x16@2x", 32), ("icon_32x32", 32), ("icon_32x32@2x", 64),
                       ("icon_128x128", 128), ("icon_128x128@2x", 256), ("icon_256x256", 256), ("icon_256x256@2x", 512),
                       ("icon_512x512", 512), ("icon_512x512@2x", 1024)] {
    let image = NSImage(size: NSSize(width: pixels, height: pixels))
    image.lockFocus()
    let transform = NSAffineTransform(); transform.scale(by: Double(pixels)/1024); transform.concat()
    let outline = NSBezierPath(roundedRect: NSRect(x: 64, y: 64, width: 896, height: 896), xRadius: 202, yRadius: 202)
    NSGradient(starting: NSColor(calibratedRed: 0.08, green: 0.28, blue: 0.66, alpha: 1),
               ending: NSColor(calibratedRed: 0.20, green: 0.62, blue: 0.92, alpha: 1))!.draw(in: outline, angle: 60)
    let pad = NSBezierPath(roundedRect: NSRect(x: 194, y: 250, width: 636, height: 500), xRadius: 64, yRadius: 64)
    NSColor.white.withAlphaComponent(0.12).setFill(); pad.fill()
    NSColor.white.withAlphaComponent(0.95).setStroke(); pad.lineWidth = 22; pad.stroke()
    let baseline = NSBezierPath(); baseline.move(to: NSPoint(x: 208, y: 354)); baseline.line(to: NSPoint(x: 816, y: 354))
    NSColor.white.withAlphaComponent(0.35).setStroke(); baseline.lineWidth = 12; baseline.stroke()
    let cross = NSBezierPath()
    cross.move(to: NSPoint(x: 464, y: 540)); cross.line(to: NSPoint(x: 668, y: 540))
    cross.move(to: NSPoint(x: 566, y: 438)); cross.line(to: NSPoint(x: 566, y: 642))
    NSColor.white.setStroke(); cross.lineWidth = 20; cross.lineCapStyle = .round; cross.stroke()
    NSColor(calibratedRed: 0.45, green: 0.98, blue: 0.88, alpha: 1).setFill()
    NSBezierPath(ovalIn: NSRect(x: 539, y: 513, width: 54, height: 54)).fill()
    image.unlockFocus()
    guard let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff),
          let png = bitmap.representation(using: .png, properties: [:]) else { fatalError("Could not render icon") }
    try png.write(to: directory.appendingPathComponent(name+".png"))
}
