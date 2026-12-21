import AppKit

/// Maps edge gestures to system actions. Everything here runs on the main thread.
final class EdgeActions {
    private let hud = HUD()
    private func tint(_ e: Edge) -> NSColor { Preferences.shared.theme.nsColor(e) }
    private var value: Float = 0
    private var muted = false
    private var seekAccumulator = 0.0
    private static let seekStep = 0.05

    private func control(on edge: Edge) -> Control? { Preferences.shared.layout[edge] }

    func handle(_ event: GestureEvent) {
        let sensitivity = Float(Preferences.sensitivity)
        switch event {
        case .began(let edge):
            seekAccumulator = 0
            switch control(on: edge) {
            case .volume:
                Volume.refreshDevice()
                value = Volume.get() ?? 0
                muted = Volume.isMuted()
            case .brightness: value = Brightness.get() ?? 0
            case .keyboardLight: value = KeyboardLight.get() ?? 0
            case .seek, .none: break
            }

        case .slid(let edge, let delta):
            let change = Float(delta) * sensitivity
            switch control(on: edge) {
            case .volume:
                value = min(max(value + change, 0), 1)
                if value > 0, muted { Volume.setMuted(false); muted = false }
                Volume.set(value)
                hud.show(symbol: Self.volumeSymbol(value), value: Double(value), color: tint(edge))
            case .brightness:
                value = min(max(value + change, 0), 1)
                Brightness.set(value)
                hud.show(symbol: "sun.max.fill", value: Double(value), color: tint(edge))
            case .keyboardLight:
                value = min(max(value + change, 0), 1)
                KeyboardLight.set(value)
                hud.show(symbol: "light.max", value: Double(value), color: tint(edge))
            case .seek:
                seekAccumulator += delta * Double(sensitivity)
                while abs(seekAccumulator) >= Self.seekStep {
                    let forward = seekAccumulator > 0
                    Keys.seek(forward: forward)
                    seekAccumulator += forward ? -Self.seekStep : Self.seekStep
                    hud.show(symbol: forward ? "forward.fill" : "backward.fill", value: nil, color: tint(edge))
                }
            case .none: break
            }

        case .tapped(let edge):
            switch control(on: edge) {
            case .volume:
                let muted = !Volume.isMuted()
                Volume.setMuted(muted)
                hud.show(symbol: muted ? "speaker.slash.fill" : Self.volumeSymbol(Volume.get() ?? 0),
                         value: muted ? 0 : Double(Volume.get() ?? 0), color: tint(edge))
            case .seek:
                Keys.playPause()
                hud.show(symbol: "playpause.fill", value: nil, color: tint(edge))
            case .brightness, .keyboardLight, .none:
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
