import AppKit

let iconSet = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let sizes: [(label: Int, scale: Int)] = [16, 32, 128, 256, 512].flatMap { [($0, 1), ($0, 2)] }

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: r, green: g, blue: b, alpha: a)
}
func rounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
}

for size in sizes {
    let pixels = size.label * size.scale
    guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                                        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
          let context = NSGraphicsContext(bitmapImageRep: bitmap) else { exit(1) }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    context.cgContext.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)

    NSGradient(starting: color(0.10, 0.12, 0.18), ending: color(0.02, 0.03, 0.06))?
        .draw(in: rounded(94, 90, 836, 836, 194), angle: -65)

    // Trackpad
    color(0.16, 0.18, 0.25).setFill()
    rounded(212, 300, 600, 424, 70).fill()
    color(0.07, 0.08, 0.12).setFill()
    rounded(228, 316, 568, 392, 58).fill()

    // Glowing edges: right = volume, left = brightness, top = seek, bottom = keyboard light
    color(0.30, 0.90, 0.78).setFill(); rounded(760, 360, 22, 280, 11).fill()
    color(1.00, 0.82, 0.30).setFill(); rounded(242, 380, 22, 240, 11).fill()
    color(1.00, 0.45, 0.30).setFill(); rounded(330, 342, 364, 22, 11).fill()
    color(0.30, 0.90, 0.78).setFill(); rounded(330, 660, 364, 22, 11).fill()

    // Finger touch dot
    color(1, 1, 1, 0.9).setFill()
    NSBezierPath(ovalIn: NSRect(x: 748, y: 478, width: 46, height: 46)).fill()

    NSGraphicsContext.restoreGraphicsState()
    let density = size.scale == 2 ? "@2x" : ""
    guard let png = bitmap.representation(using: .png, properties: [:]) else { exit(1) }
    try png.write(to: iconSet.appendingPathComponent("icon_\(size.label)x\(size.label)\(density).png"))
}
