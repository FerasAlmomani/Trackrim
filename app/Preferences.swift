import Foundation
import ServiceManagement

final class Preferences: ObservableObject {
    static let shared = Preferences()
    private let defaults = UserDefaults.standard

    private static let lock = NSLock()
    private static var storedConfig = EngineConfig()
    private static var storedSensitivity = 1.3
    private static var storedFreeze = true

    /// Thread-safe values read from the multitouch thread.
    static var engineConfig: EngineConfig { lock.lock(); defer { lock.unlock() }; return storedConfig }
    static var sensitivity: Double { lock.lock(); defer { lock.unlock() }; return storedSensitivity }
    static var freezeCursor: Bool { lock.lock(); defer { lock.unlock() }; return storedFreeze }

    @Published var enabled: Bool { didSet { save(enabled, "enabled") } }
    @Published var volumeEdge: Bool { didSet { save(volumeEdge, "volumeEdge") } }
    @Published var brightnessEdge: Bool { didSet { save(brightnessEdge, "brightnessEdge") } }
    @Published var keyboardEdge: Bool { didSet { save(keyboardEdge, "keyboardEdge") } }
    @Published var seekEdge: Bool { didSet { save(seekEdge, "seekEdge") } }
    @Published var typingGuard: Bool { didSet { save(typingGuard, "typingGuard") } }
    @Published var taps: Bool { didSet { save(taps, "taps") } }
    @Published var freeze: Bool { didSet { save(freeze, "freeze") } }
    @Published var showHUD: Bool { didSet { save(showHUD, "showHUD") } }
    @Published var theme: Theme { didSet { save(theme.rawValue, "theme") } }
    @Published var edgeWidth: Double { didSet { save(edgeWidth, "edgeWidth") } }
    @Published var sensitivity: Double { didSet { save(sensitivity, "sensitivity") } }
    @Published var launchAtLogin: Bool {
        didSet {
            do {
                if launchAtLogin { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                NSLog("Trackrim: launch at login failed: \(error)")
            }
        }
    }

    private init() {
        defaults.register(defaults: [
            "enabled": true, "volumeEdge": true, "brightnessEdge": true, "keyboardEdge": true,
            "seekEdge": true, "typingGuard": true, "taps": true, "freeze": true, "showHUD": true,
            "edgeWidth": 0.12, "sensitivity": 1.3, "theme": "classic",
        ])
        enabled = defaults.bool(forKey: "enabled")
        volumeEdge = defaults.bool(forKey: "volumeEdge")
        brightnessEdge = defaults.bool(forKey: "brightnessEdge")
        keyboardEdge = defaults.bool(forKey: "keyboardEdge")
        seekEdge = defaults.bool(forKey: "seekEdge")
        typingGuard = defaults.bool(forKey: "typingGuard")
        taps = defaults.bool(forKey: "taps")
        freeze = defaults.bool(forKey: "freeze")
        showHUD = defaults.bool(forKey: "showHUD")
        theme = Theme(rawValue: defaults.string(forKey: "theme") ?? "") ?? .classic
        edgeWidth = min(max(defaults.double(forKey: "edgeWidth"), 0.06), 0.2)
        sensitivity = min(max(defaults.double(forKey: "sensitivity"), 0.6), 2.5)
        launchAtLogin = SMAppService.mainApp.status == .enabled
        publish()
    }

    private func save<T>(_ value: T, _ key: String) {
        defaults.set(value, forKey: key)
        publish()
    }

    private func publish() {
        var edges = Set<Edge>()
        if volumeEdge { edges.insert(.right) }
        if brightnessEdge { edges.insert(.left) }
        if keyboardEdge { edges.insert(.bottom) }
        if seekEdge { edges.insert(.top) }
        Self.lock.lock()
        Self.storedConfig = EngineConfig(edgeWidth: edgeWidth, enabledEdges: edges, tapsEnabled: taps, typingGuard: typingGuard)
        Self.storedSensitivity = sensitivity
        Self.storedFreeze = freeze
        Self.lock.unlock()
    }
}
