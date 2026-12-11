import AppKit

let directory = CommandLine.arguments[1]
try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)

let sizes: [(String, Int)] = [
    ("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64),
    ("128x128", 128), ("128x128@2x", 256), ("256x256", 256), ("256x256@2x", 512),
    ("512x512", 512), ("512x512@2x", 1024),
]

func roundedFont(size: CGFloat, weight: NSFont.Weight) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    guard let descriptor = base.fontDescriptor.withDesign(.rounded) else { return base }
    return NSFont(descriptor: descriptor, size: size) ?? base
}

func drawBody(side: CGFloat) {
    let inset = side * 0.1
    let body = NSRect(x: inset, y: inset, width: side - inset * 2, height: side - inset * 2)
    let shape = NSBezierPath(roundedRect: body, xRadius: body.width * 0.225, yRadius: body.width * 0.225)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -side * 0.012)
    shadow.shadowBlurRadius = side * 0.03
    shadow.shadowColor = NSColor(white: 0, alpha: 0.3)
    shadow.set()
    NSColor.black.setFill()
    shape.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGradient(colors: [
        NSColor(red: 0.36, green: 0.30, blue: 0.94, alpha: 1),
        NSColor(red: 0.22, green: 0.52, blue: 0.98, alpha: 1),
        NSColor(red: 0.18, green: 0.80, blue: 0.92, alpha: 1),
    ])!.draw(in: shape, angle: -55)

    NSGraphicsContext.saveGraphicsState()
    shape.addClip()
    let glow = NSGradient(colors: [NSColor(white: 1, alpha: 0.35), NSColor(white: 1, alpha: 0)])!
    glow.draw(fromCenter: NSPoint(x: body.minX + body.width * 0.25, y: body.maxY - body.height * 0.1), radius: 0,
              toCenter: NSPoint(x: body.minX + body.width * 0.25, y: body.maxY - body.height * 0.1), radius: body.width * 0.75,
              options: [])
    NSGraphicsContext.restoreGraphicsState()

    let rim = NSBezierPath(roundedRect: body.insetBy(dx: side * 0.004, dy: side * 0.004),
                           xRadius: body.width * 0.22, yRadius: body.width * 0.22)
    rim.lineWidth = side * 0.006
    NSColor(white: 1, alpha: 0.35).setStroke()
    rim.stroke()
}

func drawGlassCard(center: NSPoint, size: CGFloat, degrees: CGFloat, letter: String, side: CGFloat, strength: CGFloat) {
    NSGraphicsContext.saveGraphicsState()
    let transform = NSAffineTransform()
    transform.translateX(by: center.x, yBy: center.y)
    transform.rotate(byDegrees: degrees)
    transform.concat()

    let rect = NSRect(x: -size / 2, y: -size / 2, width: size, height: size)
    let card = NSBezierPath(roundedRect: rect, xRadius: size * 0.26, yRadius: size * 0.26)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -side * 0.014)
    shadow.shadowBlurRadius = side * 0.045
    shadow.shadowColor = NSColor(red: 0.05, green: 0.05, blue: 0.3, alpha: 0.35)
    shadow.set()
    NSColor(white: 1, alpha: 0.18 * strength).setFill()
    card.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGradient(colors: [NSColor(white: 1, alpha: 0.42 * strength), NSColor(white: 1, alpha: 0.10 * strength)])!
        .draw(in: card, angle: -90)

    NSGraphicsContext.saveGraphicsState()
    card.addClip()
    let sheen = NSBezierPath(ovalIn: NSRect(x: rect.minX - size * 0.3, y: rect.midY + size * 0.05,
                                            width: size * 1.2, height: size * 0.9))
    NSColor(white: 1, alpha: 0.16 * strength).setFill()
    sheen.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGradient(colors: [NSColor(white: 1, alpha: 0.95), NSColor(white: 1, alpha: 0.25)])!
        .draw(in: strokeOutline(card, width: side * 0.007), angle: -60)

    let font = roundedFont(size: size * 0.56, weight: .bold)
    let textShadow = NSShadow()
    textShadow.shadowOffset = NSSize(width: 0, height: -side * 0.004)
    textShadow.shadowBlurRadius = side * 0.01
    textShadow.shadowColor = NSColor(red: 0.05, green: 0.05, blue: 0.35, alpha: 0.35)
    let attributes: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor(white: 1, alpha: 0.97),
        .shadow: textShadow,
    ]
    let text = NSAttributedString(string: letter, attributes: attributes)
    let bounds = text.boundingRect(with: NSSize(width: size * 2, height: size * 2), options: [.usesLineFragmentOrigin, .usesFontLeading])
    text.draw(at: NSPoint(x: -bounds.width / 2, y: -font.capHeight / 2 + font.descender))

    NSGraphicsContext.restoreGraphicsState()
}

func strokeOutline(_ path: NSBezierPath, width: CGFloat) -> NSBezierPath {
    let cgPath = path.cgPath.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 10)
    return NSBezierPath(cgPath: cgPath)
}

func render(_ pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: pixels, height: pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let side = CGFloat(pixels)
    drawBody(side: side)
    drawGlassCard(center: NSPoint(x: side * 0.40, y: side * 0.60), size: side * 0.36, degrees: 8,
                  letter: "Ї", side: side, strength: 0.75)
    drawGlassCard(center: NSPoint(x: side * 0.60, y: side * 0.40), size: side * 0.38, degrees: -5,
                  letter: "A", side: side, strength: 1)

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for (name, pixels) in sizes {
    try render(pixels).write(to: URL(fileURLWithPath: "\(directory)/icon_\(name).png"))
}
