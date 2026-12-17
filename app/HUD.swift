import AppKit

private final class BarView: NSView {
    var value: Double? { didSet { needsDisplay = true } }
    var tint: NSColor = .white { didSet { needsDisplay = true } }
    var track = NSColor.white.withAlphaComponent(0.22) { didSet { needsDisplay = true } }
    override var isFlipped: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        let track = NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2)
        self.track.setFill()
        track.fill()
        guard let value else { return }
        let width = max(bounds.height, bounds.width * CGFloat(min(max(value, 0), 1)))
        let fill = NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: width, height: bounds.height),
                                xRadius: bounds.height / 2, yRadius: bounds.height / 2)
        tint.setFill()
        fill.fill()
    }
}

/// Small translucent indicator shown near the bottom of the screen.
final class HUD {
    private let panel: NSPanel
    private let icon = NSImageView()
    private let bar = BarView()
    private var hideWork: DispatchWorkItem?
    private var effect: NSVisualEffectView?
    private var lastSymbol = ""

    init() {
        let size = NSSize(width: 260, height: 60)
        panel = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]

        let effect = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
        effect.material = .hudWindow
        effect.appearance = NSAppearance(named: .vibrantDark)
        self.effect = effect
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.maskImage = HUD.roundedMask(size: size, radius: 20)

        icon.frame = NSRect(x: 18, y: 17, width: 26, height: 26)
        icon.contentTintColor = .white
        icon.imageScaling = .scaleProportionallyUpOrDown
        bar.frame = NSRect(x: 58, y: 25, width: 184, height: 10)

        effect.addSubview(icon)
        effect.addSubview(bar)
        panel.contentView = effect
    }

    private static func roundedMask(size: NSSize, radius: CGFloat) -> NSImage {
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }

    func show(symbol: String, value: Double?, color: NSColor = .white) {
        guard Preferences.shared.showHUD else { return }
        DispatchQueue.main.async { [self] in
            if symbol != lastSymbol {
                icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
                    ?? NSImage(systemSymbolName: "circle", accessibilityDescription: nil)
                lastSymbol = symbol
            }
                        bar.tint = color
                        icon.contentTintColor = color
            bar.value = value
            bar.isHidden = value == nil
            if value == nil { icon.frame.origin.x = (panel.frame.width - 26) / 2 } else { icon.frame.origin.x = 18 }

            let mouse = NSEvent.mouseLocation
            let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
            if let frame = screen?.visibleFrame {
                panel.setFrameOrigin(NSPoint(x: frame.midX - panel.frame.width / 2, y: frame.minY + 36))
            }
            hideWork?.cancel()
            panel.alphaValue = 1
            panel.orderFrontRegardless()
            let work = DispatchWorkItem { [weak self] in
                NSAnimationContext.runAnimationGroup({ $0.duration = 0.25; self?.panel.animator().alphaValue = 0 },
                                                     completionHandler: { self?.panel.orderOut(nil) })
            }
            hideWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: work)
        }
    }
}
