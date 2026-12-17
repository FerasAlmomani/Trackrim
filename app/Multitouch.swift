import Foundation

/// Raw trackpad access through Apple's private MultitouchSupport framework.
/// The same framework is used on Intel and Apple silicon MacBooks.
private typealias MTDeviceCreateListFn = @convention(c) () -> Unmanaged<CFArray>?
private typealias MTCallback = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32
private typealias MTRegisterFn = @convention(c) (UnsafeMutableRawPointer, MTCallback) -> Void
private typealias MTStartFn = @convention(c) (UnsafeMutableRawPointer, Int32) -> Void
private typealias MTStopFn = @convention(c) (UnsafeMutableRawPointer) -> Void

/// Handler used by the C callback. Set before devices start.
private var touchHandler: ((UnsafeMutableRawPointer, [TouchPoint], Double) -> Void)?
private let frameLock = NSLock()
private var totalFrames = 0

private let contactCallback: MTCallback = { device, data, count, timestamp, _ in
    guard let device, let handler = touchHandler else { return 0 }
    var points: [TouchPoint] = []
    points.reserveCapacity(Int(max(0, min(count, 32))))
    if let data, count > 0, count <= 32 {
        // MTTouch is 96 bytes: identifier @16, state @20, normalized position @32/@36.
        let stride = 96
        for i in 0..<Int(count) {
            let base = data + i * stride
            points.append(TouchPoint(
                id: base.load(fromByteOffset: 16, as: Int32.self),
                x: Double(base.load(fromByteOffset: 32, as: Float.self)),
                y: Double(base.load(fromByteOffset: 36, as: Float.self)),
                state: base.load(fromByteOffset: 20, as: Int32.self)))
        }
    }
    frameLock.lock(); totalFrames += 1; frameLock.unlock()
    handler(device, points, timestamp)
    return 0
}

final class MultitouchMonitor {
    private var handle: UnsafeMutableRawPointer?
    private var list: CFArray?
    private var devices: [UnsafeMutableRawPointer] = []
    private var running = false

    private var createList: MTDeviceCreateListFn?
    private var register: MTRegisterFn?
    private var unregister: MTRegisterFn?
    private var startDevice: MTStartFn?
    private var stopDevice: MTStopFn?

    var deviceCount: Int { devices.count }
    var frameCount: Int { frameLock.lock(); defer { frameLock.unlock() }; return totalFrames }

    /// Called on the multitouch thread for every frame of every device.
    var onFrame: ((UnsafeMutableRawPointer, [TouchPoint], Double) -> Void)?

    init() {
        handle = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LAZY)
        guard let handle else { return }
        func sym<T>(_ name: String, _ type: T.Type) -> T? {
            guard let p = dlsym(handle, name) else { return nil }
            return unsafeBitCast(p, to: type)
        }
        createList = sym("MTDeviceCreateList", MTDeviceCreateListFn.self)
        register = sym("MTRegisterContactFrameCallback", MTRegisterFn.self)
        unregister = sym("MTUnregisterContactFrameCallback", MTRegisterFn.self)
        startDevice = sym("MTDeviceStart", MTStartFn.self)
        stopDevice = sym("MTDeviceStop", MTStopFn.self)
    }

    var isAvailable: Bool { createList != nil && register != nil && startDevice != nil }

    func start() {
        guard !running, isAvailable, let createList, let register, let startDevice else { return }
        touchHandler = { [weak self] device, touches, time in self?.onFrame?(device, touches, time) }
        guard let array = createList()?.takeRetainedValue() else { return }
        list = array
        devices = (0..<CFArrayGetCount(array)).compactMap { CFArrayGetValueAtIndex(array, $0) }
            .map { UnsafeMutableRawPointer(mutating: $0) }
        for device in devices {
            register(device, contactCallback)
            startDevice(device, 0)
        }
        running = true
    }

    func stop() {
        guard running else { return }
        for device in devices {
            unregister?(device, contactCallback)
            stopDevice?(device)
        }
        devices = []
        list = nil
        touchHandler = nil
        running = false
    }

    func restart() {
        stop()
        start()
    }
}
