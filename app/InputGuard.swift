import AppKit
import ApplicationServices

/// Shared gesture flags, written by the multitouch thread and read by the event tap.
enum GestureFlags {
    private static let lock = NSLock()
    private static var _sliding = false
    private static var _lastTap = 0.0
    private static var _lastSynthetic = 0.0
    private static var _lastFrame = 0.0

    static var sliding: Bool {
        get { lock.lock(); defer { lock.unlock() }; return _sliding }
        set { lock.lock(); _sliding = newValue; lock.unlock() }
    }
    /// Time of the last trackpad frame, so a missed finger-lift can never leave the pointer frozen.
    static var lastFrame: Double {
        get { lock.lock(); defer { lock.unlock() }; return _lastFrame }
        set { lock.lock(); _lastFrame = newValue; lock.unlock() }
    }
    /// Time of the last key event Trackrim posted itself, so it is not mistaken for typing.
    static var lastSynthetic: Double {
        get { lock.lock(); defer { lock.unlock() }; return _lastSynthetic }
        set { lock.lock(); _lastSynthetic = newValue; lock.unlock() }
    }
    static var lastTap: Double {
        get { lock.lock(); defer { lock.unlock() }; return _lastTap }
        set { lock.lock(); _lastTap = newValue; lock.unlock() }
    }
}

/// Keeps the pointer still while a finger slides along an edge, and drops the
/// click that "tap to click" would otherwise send after an edge tap.
/// Needs the Accessibility permission. Everything else works without it.
final class InputGuard {
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?

    static var isTrusted: Bool { AXIsProcessTrusted() }

    static func requestTrust() {
        // "AXTrustedCheckOptionPrompt" is the value of kAXTrustedCheckOptionPrompt.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    var isRunning: Bool { tap != nil }

    func ensureRunning() {
        guard tap == nil, Self.isTrusted else { return }
        let types: [CGEventType] = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged,
                                    .leftMouseDown, .leftMouseUp]
        let mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << $1.rawValue) }
        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                if let userInfo {
                    let guardObject = Unmanaged<InputGuard>.fromOpaque(userInfo).takeUnretainedValue()
                    if let port = guardObject.tap { CGEvent.tapEnable(tap: port, enable: true) }
                }
                return Unmanaged.passUnretained(event)
            }
            switch type {
            case .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged:
                if GestureFlags.sliding && Preferences.freezeCursor && CACurrentMediaTime() - GestureFlags.lastFrame < 0.25 { return nil }
            case .leftMouseDown, .leftMouseUp:
                if CACurrentMediaTime() - GestureFlags.lastTap < 0.4 { return nil }
            default:
                break
            }
            return Unmanaged.passUnretained(event)
        }
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                           eventsOfInterest: mask, callback: callback,
                                           userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
        tap = port
        source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        // Own thread: the tap sits in the path of every mouse event, so it must never wait on the UI.
        let src = source
        let thread = Thread {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), src, .commonModes)
            CGEvent.tapEnable(tap: port, enable: true)
            CFRunLoopRun()
        }
        thread.name = "Trackrim.InputGuard"
        thread.qualityOfService = .userInteractive
        thread.start()
    }
}
