import AppKit

private final class BarView: NSView {
    var value: Double? { didSet { needsDisplay = true } }
    override var isFlipped: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        let track = NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2)
        NSColor.white.withAlphaComponent(0.25).setFill()
        track.fill()
        guard let value else { return }
        let width = max(bounds.height, bounds.width * CGFloat(min(max(value, 0), 1)))
        let fill = NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: width, height: bounds.height),
                                xRadius: bounds.height / 2, yRadius: bounds.height / 2)
        NSColor.white.setFill()
        fill.fill()
    }
}

/// Small translucent indicator shown near the bottom of the screen.
final class HUD {
    private let panel: NSPanel
    private let icon = NSImageView()
    private let bar = BarView()
    private var hideWork: DispatchWorkItem?

    init() {
        let size = NSSize(width: 240, height: 52)
        panel = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]

        let effect = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
        effect.material = .hudWindow
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = 16
        effect.layer?.masksToBounds = true

        icon.frame = NSRect(x: 16, y: 14, width: 24, height: 24)
        icon.contentTintColor = .white
        icon.imageScaling = .scaleProportionallyUpOrDown
        bar.frame = NSRect(x: 52, y: 22, width: 172, height: 8)

        effect.addSubview(icon)
        effect.addSubview(bar)
        panel.contentView = effect
    }

    func show(symbol: String, value: Double?) {
        guard Preferences.shared.showHUD else { return }
        DispatchQueue.main.async { [self] in
            icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
                ?? NSImage(systemSymbolName: "circle", accessibilityDescription: nil)
            bar.value = value
            bar.isHidden = value == nil
            if value == nil { icon.frame.origin.x = (panel.frame.width - 24) / 2 } else { icon.frame.origin.x = 16 }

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
