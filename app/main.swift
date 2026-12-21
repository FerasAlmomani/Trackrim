import AppKit
import SwiftUI
import Combine

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let monitor = MultitouchMonitor()
    private let inputGuard = InputGuard()
    private let actions = EdgeActions()
    private var engines: [UnsafeMutableRawPointer: GestureEngine] = [:]
    private let enginesLock = NSLock()
    private var statusItem: NSStatusItem!
    private var settingsWindow: NSWindow?
    private var enabledItem: NSMenuItem!
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        monitor.onFrame = { [weak self] device, touches, time in
            self?.handleFrame(device: device, touches: touches, time: time)
        }
        setupMenu()
        applyEnabled()
        inputGuard.ensureRunning()

        Preferences.shared.$enabled.dropFirst().sink { [weak self] _ in
            DispatchQueue.main.async { self?.applyEnabled() }
        }.store(in: &cancellables)

        // Trackpad devices must be restarted after sleep or when hardware changes.
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            guard Preferences.shared.enabled else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self?.monitor.restart() }
        }

        if CommandLine.arguments.contains("--settings") { openSettings() }

        if !InputGuard.isTrusted { InputGuard.requestTrust() }
        Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            self?.inputGuard.ensureRunning()
        }
    }

    // Runs on the multitouch thread.
    private func handleFrame(device: UnsafeMutableRawPointer, touches: [TouchPoint], time: Double) {
        GestureFlags.lastFrame = CACurrentMediaTime()
        enginesLock.lock()
        let engine: GestureEngine
        if let existing = engines[device] {
            engine = existing
        } else {
            engine = GestureEngine()
            engine.emit = { [weak self] event in
                switch event {
                case .slid: GestureFlags.sliding = true
                case .ended: GestureFlags.sliding = false
                case .tapped: GestureFlags.lastTap = CACurrentMediaTime()
                case .began: break
                }
                DispatchQueue.main.async { self?.actions.handle(event) }
            }
            engines[device] = engine
        }
        enginesLock.unlock()
        engine.process(touches, time: time, config: Preferences.engineConfig, secondsSinceKey: Self.secondsSinceTyping())
    }

    /// Seconds since the user last pressed a key. A key press that Trackrim posted
    /// itself (seek, play/pause) is not typing.
    private static func secondsSinceTyping() -> Double {
        let sinceKey = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        if CACurrentMediaTime() - GestureFlags.lastSynthetic <= sinceKey + 0.05 { return .infinity }
        return sinceKey
    }

    private func applyEnabled() {
        enabledItem.state = Preferences.shared.enabled ? .on : .off
        if Preferences.shared.enabled {
            monitor.start()
        } else {
            monitor.stop()
            enginesLock.lock(); engines.removeAll(); enginesLock.unlock()
            GestureFlags.sliding = false
        }
    }

    private func setupMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let image = NSImage(systemSymbolName: "trackpad", accessibilityDescription: "Trackrim")
            ?? NSImage(systemSymbolName: "square.dashed", accessibilityDescription: "Trackrim")
        image?.isTemplate = true
        statusItem.button?.image = image

        let menu = NSMenu()
        menu.delegate = self
        enabledItem = NSMenuItem(title: "Enable Trackrim", action: #selector(toggleEnabled), keyEquivalent: "")
        enabledItem.target = self
        menu.addItem(enabledItem)
        menu.addItem(.separator())

        // Quick switches: assign any control to any edge, or turn an edge off, without opening Settings.
        let edges = NSMenu()
        for edge in [Edge.top, .left, .right, .bottom] {
            let sub = NSMenu()
            let off = NSMenuItem(title: "Off", action: #selector(pickControl(_:)), keyEquivalent: "")
            off.target = self
            off.representedObject = EdgeChoice(edge: edge, control: nil)
            sub.addItem(off)
            sub.addItem(.separator())
            for c in Control.allCases {
                let item = NSMenuItem(title: c.title, action: #selector(pickControl(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = EdgeChoice(edge: edge, control: c)
                sub.addItem(item)
            }
            let parent = NSMenuItem(title: "\(edge.title) edge", action: nil, keyEquivalent: "")
            parent.submenu = sub
            parent.representedObject = edge
            edges.addItem(parent)
        }
        edges.addItem(.separator())
        edges.addItem(actionItem("Reset to default layout", #selector(resetLayout)))
        edges.addItem(actionItem("Turn all edges off", #selector(allEdgesOff)))
        let edgesItem = NSMenuItem(title: "Edges", action: nil, keyEquivalent: "")
        edgesItem.submenu = edges
        menu.addItem(edgesItem)

        let features = NSMenu()
        for (title, path) in Self.featureSwitches { features.addItem(switchItem(title, path)) }
        let featuresItem = NSMenuItem(title: "Options", action: nil, keyEquivalent: "")
        featuresItem.submenu = features
        menu.addItem(featuresItem)

        let themes = NSMenu()
        for t in Theme.allCases {
            let item = NSMenuItem(title: t.name, action: #selector(pickTheme(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = t.rawValue
            themes.addItem(item)
        }
        let themesItem = NSMenuItem(title: "Theme", action: nil, keyEquivalent: "")
        themesItem.submenu = themes
        menu.addItem(themesItem)

        menu.addItem(.separator())
        let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Trackrim", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu
    }

    private static let featureSwitches: [(String, ReferenceWritableKeyPath<Preferences, Bool>)] = [
        ("Tap to mute and play/pause", \.taps),
        ("Ignore edges while typing", \.typingGuard),
        ("Keep pointer still while sliding", \.freeze),
        ("On-screen indicator", \.showHUD),
    ]

    private func switchItem(_ title: String, _ path: ReferenceWritableKeyPath<Preferences, Bool>) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(toggleSwitch(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = path
        return item
    }

    private func actionItem(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func toggleSwitch(_ sender: NSMenuItem) {
        guard let path = sender.representedObject as? ReferenceWritableKeyPath<Preferences, Bool> else { return }
        Preferences.shared[keyPath: path].toggle()
    }

    @objc private func pickTheme(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let t = Theme(rawValue: raw) { Preferences.shared.theme = t }
    }

    private final class EdgeChoice { let edge: Edge; let control: Control?
        init(edge: Edge, control: Control?) { self.edge = edge; self.control = control } }

    @objc private func pickControl(_ sender: NSMenuItem) {
        guard let choice = sender.representedObject as? EdgeChoice else { return }
        Preferences.shared.assign(choice.control, to: choice.edge)
    }
    @objc private func resetLayout() { Preferences.shared.layout = Edge.defaultLayout }
    @objc private func allEdgesOff() { Preferences.shared.layout = [:] }

    /// Refreshes the check marks every time the menu opens.
    func menuNeedsUpdate(_ menu: NSMenu) {
        enabledItem.state = Preferences.shared.enabled ? .on : .off
        refresh(menu)
    }

    private func refresh(_ menu: NSMenu) {
        for item in menu.items {
            if let choice = item.representedObject as? EdgeChoice {
                item.state = Preferences.shared.layout[choice.edge] == choice.control ? .on : .off
            } else if let path = item.representedObject as? ReferenceWritableKeyPath<Preferences, Bool> {
                item.state = Preferences.shared[keyPath: path] ? .on : .off
            } else if let raw = item.representedObject as? String {
                item.state = Preferences.shared.theme.rawValue == raw ? .on : .off
            }
            if let edge = item.representedObject as? Edge {
                let current = Preferences.shared.layout[edge]?.title ?? "Off"
                item.title = "\(edge.title) edge: \(current)"
            }
            if let sub = item.submenu { refresh(sub) }
        }
    }

    @objc private func toggleEnabled() {
        Preferences.shared.enabled.toggle()
    }

    @objc private func openSettings() {
        if settingsWindow == nil {
            let host = NSHostingController(rootView: SettingsView(monitor: monitor, inputGuard: inputGuard))
            let window = NSWindow(contentViewController: host)
            window.title = "Trackrim Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
