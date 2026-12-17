import AppKit
import CoreAudio
import IOKit
import IOKit.graphics

// MARK: - Volume

enum Volume {
    private static let virtualMain: AudioObjectPropertySelector = 0x766d7663 // 'vmvc'

    private static var cachedDevice: AudioDeviceID?

    /// Re-reads the default output device. Called once at the start of each gesture.
    static func refreshDevice() { cachedDevice = lookupOutput() }

    private static func defaultOutput() -> AudioDeviceID? {
        if let cachedDevice { return cachedDevice }
        cachedDevice = lookupOutput()
        return cachedDevice
    }

    private static func lookupOutput() -> AudioDeviceID? {
        var id = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &id) == noErr,
              id != 0 else { return nil }
        return id
    }

    private static func address(_ selector: AudioObjectPropertySelector, _ element: UInt32) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: element)
    }

    private static func getFloat(_ device: AudioDeviceID, _ selector: AudioObjectPropertySelector, _ element: UInt32) -> Float? {
        var addr = address(selector, element)
        guard AudioObjectHasProperty(device, &addr) else { return nil }
        var value = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        return AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &value) == noErr ? value : nil
    }

    private static func setFloat(_ device: AudioDeviceID, _ selector: AudioObjectPropertySelector, _ element: UInt32, _ value: Float) -> Bool {
        var addr = address(selector, element)
        var settable: DarwinBoolean = false
        guard AudioObjectHasProperty(device, &addr),
              AudioObjectIsPropertySettable(device, &addr, &settable) == noErr, settable.boolValue else { return false }
        var v = Float32(value)
        return AudioObjectSetPropertyData(device, &addr, 0, nil, UInt32(MemoryLayout<Float32>.size), &v) == noErr
    }

    static func get() -> Float? {
        guard let device = defaultOutput() else { return nil }
        let main = kAudioObjectPropertyElementMain
        return getFloat(device, virtualMain, main)
            ?? getFloat(device, kAudioDevicePropertyVolumeScalar, main)
            ?? getFloat(device, kAudioDevicePropertyVolumeScalar, 1)
    }

    @discardableResult
    static func set(_ value: Float) -> Bool {
        guard let device = defaultOutput() else { return false }
        let v = min(max(value, 0), 1)
        let main = kAudioObjectPropertyElementMain
        if setFloat(device, virtualMain, main, v) { return true }
        if setFloat(device, kAudioDevicePropertyVolumeScalar, main, v) { return true }
        let left = setFloat(device, kAudioDevicePropertyVolumeScalar, 1, v)
        let right = setFloat(device, kAudioDevicePropertyVolumeScalar, 2, v)
        return left || right
    }

    static func isMuted() -> Bool {
        guard let device = defaultOutput() else { return false }
        for element in [kAudioObjectPropertyElementMain, 1] as [UInt32] {
            if let m = getUInt32(device, kAudioDevicePropertyMute, element) { return m != 0 }
        }
        return false
    }

    private static func getUInt32(_ device: AudioDeviceID, _ selector: AudioObjectPropertySelector, _ element: UInt32) -> UInt32? {
        var addr = address(selector, element)
        guard AudioObjectHasProperty(device, &addr) else { return nil }
        var value = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &value) == noErr ? value : nil
    }

    @discardableResult
    static func setMuted(_ muted: Bool) -> Bool {
        guard let device = defaultOutput() else { return false }
        var ok = false
        for element in [kAudioObjectPropertyElementMain, 1, 2] as [UInt32] {
            var addr = address(kAudioDevicePropertyMute, element)
            var settable: DarwinBoolean = false
            guard AudioObjectHasProperty(device, &addr),
                  AudioObjectIsPropertySettable(device, &addr, &settable) == noErr, settable.boolValue else { continue }
            var v: UInt32 = muted ? 1 : 0
            if AudioObjectSetPropertyData(device, &addr, 0, nil, UInt32(MemoryLayout<UInt32>.size), &v) == noErr { ok = true }
        }
        return ok
    }
}

// MARK: - Display brightness

enum Brightness {
    private typealias GetFn = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetFn = @convention(c) (UInt32, Float) -> Int32

    private static let handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY)
    private static let getFn: GetFn? = handle.flatMap { dlsym($0, "DisplayServicesGetBrightness") }.map { unsafeBitCast($0, to: GetFn.self) }
    private static let setFn: SetFn? = handle.flatMap { dlsym($0, "DisplayServicesSetBrightness") }.map { unsafeBitCast($0, to: SetFn.self) }

    static func builtInDisplay() -> CGDirectDisplayID? {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(16, &ids, &count) == .success else { return nil }
        return ids.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 }
    }

    static func get() -> Float? {
        guard let display = builtInDisplay() else { return nil }
        if let getFn {
            var value: Float = 0
            if getFn(display, &value) == 0 { return value }
        }
        return ioKitGet()
    }

    @discardableResult
    static func set(_ value: Float) -> Bool {
        guard let display = builtInDisplay() else { return false }
        let v = min(max(value, 0), 1)
        if let setFn, setFn(display, v) == 0 { return true }
        return ioKitSet(v)
    }

    // Intel fallback for older systems.
    private static func ioKitService() -> io_object_t {
        IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IODisplayConnect"))
    }

    private static func ioKitGet() -> Float? {
        let service = ioKitService()
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        var value: Float = 0
        return IODisplayGetFloatParameter(service, 0, "brightness" as CFString, &value) == kIOReturnSuccess ? value : nil
    }

    private static func ioKitSet(_ value: Float) -> Bool {
        let service = ioKitService()
        guard service != 0 else { return false }
        defer { IOObjectRelease(service) }
        return IODisplaySetFloatParameter(service, 0, "brightness" as CFString, value) == kIOReturnSuccess
    }
}

// MARK: - Keyboard backlight

enum KeyboardLight {
    private typealias GetFn = @convention(c) (AnyObject, Selector, UInt64) -> Float
    private typealias SetFn = @convention(c) (AnyObject, Selector, Float, UInt64) -> ObjCBool

    private static let client: NSObject? = {
        _ = Bundle(path: "/System/Library/PrivateFrameworks/CoreBrightness.framework")?.load()
        guard let cls = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type else { return nil }
        return cls.init()
    }()

    private static let keyboardID: UInt64 = {
        guard let client else { return 1 }
        let sel = NSSelectorFromString("copyKeyboardBacklightIDs")
        guard client.responds(to: sel),
              let array = client.perform(sel)?.takeRetainedValue() as? [NSNumber],
              let first = array.first else { return 1 }
        return first.uint64Value
    }()

    static var isAvailable: Bool {
        guard let client else { return false }
        return client.responds(to: NSSelectorFromString("setBrightness:forKeyboard:"))
    }

    static func get() -> Float? {
        guard let client else { return nil }
        let sel = NSSelectorFromString("brightnessForKeyboard:")
        guard client.responds(to: sel) else { return nil }
        let fn = unsafeBitCast(client.method(for: sel), to: GetFn.self)
        return fn(client, sel, keyboardID)
    }

    @discardableResult
    static func set(_ value: Float) -> Bool {
        guard let client else { return false }
        let sel = NSSelectorFromString("setBrightness:forKeyboard:")
        guard client.responds(to: sel) else { return false }
        let fn = unsafeBitCast(client.method(for: sel), to: SetFn.self)
        return fn(client, sel, min(max(value, 0), 1), keyboardID).boolValue
    }
}

// MARK: - Synthetic keys

enum Keys {
    /// Play / pause media key.
    static func playPause() {
        GestureFlags.lastSynthetic = CACurrentMediaTime()
        for down in [true, false] {
            let flags = NSEvent.ModifierFlags(rawValue: down ? 0xa00 : 0xb00)
            let data1 = (16 << 16) | ((down ? 0xa : 0xb) << 8)
            NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: flags, timestamp: 0,
                               windowNumber: 0, context: nil, subtype: 8, data1: data1, data2: -1)?
                .cgEvent?.post(tap: .cghidEventTap)
        }
    }

    /// Left / right arrow, which seeks in most video players.
    static func seek(forward: Bool) {
        GestureFlags.lastSynthetic = CACurrentMediaTime()
        let code: CGKeyCode = forward ? 124 : 123
        for down in [true, false] {
            CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)?.post(tap: .cghidEventTap)
        }
    }
}
