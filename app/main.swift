import AppKit
import SwiftUI
import Combine

final class AppDelegate: NSObject, NSApplicationDelegate {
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
        enabledItem = NSMenuItem(title: "Enable Trackrim", action: #selector(toggleEnabled), keyEquivalent: "")
        enabledItem.target = self
        menu.addItem(enabledItem)
        menu.addItem(.separator())
        let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Trackrim", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu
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
