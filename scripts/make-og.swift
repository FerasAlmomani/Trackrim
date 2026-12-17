import AppKit
// usage: swift scripts/make-og.swift site/assets/icon.png site/assets/og-image.png
let icon = NSImage(contentsOfFile: CommandLine.arguments[1])!
let w = 1200, h = 630
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSColor(srgbRed: 0.949, green: 0.933, blue: 0.894, alpha: 1).setFill()
NSRect(x: 0, y: 0, width: w, height: h).fill()
icon.draw(in: NSRect(x: 80, y: 360, width: 150, height: 150))
func text(_ s: String, _ size: CGFloat, _ x: CGFloat, _ y: CGFloat, serif: Bool, color: NSColor, w: CGFloat = 1040) {
    let font = serif ? NSFont(name: "Georgia-Bold", size: size)! : NSFont.systemFont(ofSize: size, weight: .regular)
    let style = NSMutableParagraphStyle(); style.lineSpacing = 4
    (s as NSString).draw(in: NSRect(x: x, y: y, width: w, height: 300),
                         withAttributes: [.font: font, .foregroundColor: color, .paragraphStyle: style])
}
let ink = NSColor(srgbRed: 0.09, green: 0.08, blue: 0.06, alpha: 1)
let muted = NSColor(srgbRed: 0.36, green: 0.35, blue: 0.30, alpha: 1)
text("Trackrim", 44, 250, 420, serif: true, color: ink)
text("Slide the edge of your trackpad.", 76, 80, 220, serif: true, color: ink)
text("Volume · brightness · keyboard light · video seek. Free for Mac, Intel and Apple silicon.", 30, 80, 110, serif: false, color: muted)
let cols: [NSColor] = [NSColor(srgbRed: 0.16, green: 0.59, blue: 1.0, alpha: 1), NSColor(srgbRed: 0.39, green: 0.82, blue: 1.0, alpha: 1),
                       NSColor(srgbRed: 0.04, green: 0.45, blue: 0.92, alpha: 1), NSColor(srgbRed: 0.55, green: 0.75, blue: 1.0, alpha: 1)]
for (i, c) in cols.enumerated() { c.setFill(); NSBezierPath(roundedRect: NSRect(x: 80 + i * 70, y: 60, width: 56, height: 10), xRadius: 5, yRadius: 5).fill() }
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
