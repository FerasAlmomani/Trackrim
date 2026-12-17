import AppKit

let iconSet = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let sizes: [(label: Int, scale: Int)] = [16, 32, 128, 256, 512].flatMap { [($0, 1), ($0, 2)] }

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: r, green: g, blue: b, alpha: a)
}
func rounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
}
func glow(_ path: NSBezierPath, _ c: NSColor, blur: CGFloat) {
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = c.withAlphaComponent(0.9)
    shadow.shadowBlurRadius = blur
    shadow.shadowOffset = .zero
    shadow.set()
    c.setFill()
    path.fill()
    NSGraphicsContext.restoreGraphicsState()
    c.setFill()
    path.fill()
}

let teal = color(0.16, 0.59, 1.00)
let amber = color(0.39, 0.82, 1.00)
let coral = color(0.04, 0.45, 0.92)
let violet = color(0.55, 0.75, 1.00)

for size in sizes {
    let pixels = size.label * size.scale
    guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                                        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
          let context = NSGraphicsContext(bitmapImageRep: bitmap) else { exit(1) }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    context.cgContext.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)

    // Tile with a soft drop shadow
    NSGraphicsContext.saveGraphicsState()
    let drop = NSShadow()
    drop.shadowColor = color(0, 0, 0, 0.35)
    drop.shadowBlurRadius = 24
    drop.shadowOffset = NSSize(width: 0, height: -10)
    drop.set()
    color(0.05, 0.06, 0.12).setFill()
    rounded(100, 100, 824, 824, 186).fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(colors: [color(0.18, 0.16, 0.42), color(0.07, 0.08, 0.20), color(0.03, 0.04, 0.10)],
               atLocations: [0, 0.55, 1], colorSpace: .sRGB)?
        .draw(in: rounded(100, 100, 824, 824, 186), angle: -60)

    // Trackpad glass
    let pad = rounded(200, 270, 624, 484, 84)
    NSGradient(starting: color(0.30, 0.32, 0.50), ending: color(0.14, 0.15, 0.28))?.draw(in: pad, angle: -90)
    color(1, 1, 1, 0.18).setStroke()
    pad.lineWidth = 4
    pad.stroke()
    let inner = rounded(222, 292, 580, 440, 66)
    color(0.06, 0.07, 0.15).setFill()
    inner.fill()

    // Four glowing edges
    glow(rounded(764, 372, 22, 280, 11), teal, blur: 34)     // right: volume
    glow(rounded(238, 372, 22, 280, 11), amber, blur: 34)    // left: brightness
    glow(rounded(372, 306, 280, 22, 11), coral, blur: 34)    // bottom: keyboard light
    glow(rounded(372, 696, 280, 22, 11), violet, blur: 34)   // top: seek

    // Finger on the right edge: ring and dot
    let ring = NSBezierPath(ovalIn: NSRect(x: 700, y: 440, width: 150, height: 150))
    color(1, 1, 1, 0.16).setFill()
    ring.fill()
    glow(NSBezierPath(ovalIn: NSRect(x: 748, y: 488, width: 54, height: 54)), color(1, 1, 1), blur: 20)

    NSGraphicsContext.restoreGraphicsState()
    let density = size.scale == 2 ? "@2x" : ""
    guard let png = bitmap.representation(using: .png, properties: [:]) else { exit(1) }
    try png.write(to: iconSet.appendingPathComponent("icon_\(size.label)x\(size.label)\(density).png"))
}
