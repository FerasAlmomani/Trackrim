import AppKit

/// Maps edge gestures to system actions. Everything here runs on the main thread.
final class EdgeActions {
    private let hud = HUD()
    private func tint(_ e: Edge) -> NSColor { Preferences.shared.theme.nsColor(e) }
    private var value: Float = 0
    private var muted = false
    private var seekAccumulator = 0.0
    private static let seekStep = 0.05

    func handle(_ event: GestureEvent) {
        let sensitivity = Float(Preferences.sensitivity)
        switch event {
        case .began(let edge):
            seekAccumulator = 0
            switch edge {
            case .right:
                Volume.refreshDevice()
                value = Volume.get() ?? 0
                muted = Volume.isMuted()
            case .left: value = Brightness.get() ?? 0
            case .bottom: value = KeyboardLight.get() ?? 0
            case .top: break
            }

        case .slid(let edge, let delta):
            let change = Float(delta) * sensitivity
            switch edge {
            case .right:
                value = min(max(value + change, 0), 1)
                if value > 0, muted { Volume.setMuted(false); muted = false }
                Volume.set(value)
                hud.show(symbol: Self.volumeSymbol(value), value: Double(value), color: tint(.right))
            case .left:
                value = min(max(value + change, 0), 1)
                Brightness.set(value)
                hud.show(symbol: "sun.max.fill", value: Double(value), color: tint(.left))
            case .bottom:
                value = min(max(value + change, 0), 1)
                KeyboardLight.set(value)
                hud.show(symbol: "light.max", value: Double(value), color: tint(.bottom))
            case .top:
                seekAccumulator += delta * Double(sensitivity)
                while abs(seekAccumulator) >= Self.seekStep {
                    let forward = seekAccumulator > 0
                    Keys.seek(forward: forward)
                    seekAccumulator += forward ? -Self.seekStep : Self.seekStep
                    hud.show(symbol: forward ? "forward.fill" : "backward.fill", value: nil, color: tint(.top))
                }
            }

        case .tapped(let edge):
            switch edge {
            case .right:
                let muted = !Volume.isMuted()
                Volume.setMuted(muted)
                hud.show(symbol: muted ? "speaker.slash.fill" : Self.volumeSymbol(Volume.get() ?? 0),
                         value: muted ? 0 : Double(Volume.get() ?? 0), color: tint(.right))
            case .top:
                Keys.playPause()
                hud.show(symbol: "playpause.fill", value: nil, color: tint(.top))
            case .left, .bottom:
                break
            }

        case .ended:
            break
        }
    }

    private static func volumeSymbol(_ v: Float) -> String {
        if v <= 0.001 { return "speaker.fill" }
        if v < 0.34 { return "speaker.wave.1.fill" }
        if v < 0.67 { return "speaker.wave.2.fill" }
        return "speaker.wave.3.fill"
    }
}
