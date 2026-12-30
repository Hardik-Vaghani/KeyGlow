import Foundation
import IOKit.hid

/// Kreo Hive 98 (USB 320F:5055) se baat. Light ke frames sirf keyboard ki RAM mein jaate hain:
/// saved light settings, key map aur firmware likhne wale commands yahan hain hi nahi.
/// Packet ka tareeka hivectl project se samjha: https://github.com/omsingh02/hivectl (MIT)
enum KreoProtocol {
    enum Command: UInt8 { case frame = 0x12, endFrames = 0x13 }

    static let vendor = 0x320F, product = 0x5055
    static let usagePage = 0xFF1C, usage = 0x92
    static let packetSize = 64, chunk = 56

    static func packet(_ command: Command, offset: Int = 0, data: ArraySlice<UInt8> = []) -> [UInt8] {
        var packet = [UInt8](repeating: 0, count: packetSize)
        packet[0] = 4
        packet[3] = command.rawValue
        packet[4] = UInt8(data.count)
        packet[5] = UInt8(offset & 0xFF)
        packet[6] = UInt8(offset >> 8)
        packet.replaceSubrange(8..<8 + data.count, with: data)
        let sum = packet[3...].reduce(0) { $0 + Int($1) }
        packet[1] = UInt8(sum & 0xFF)
        packet[2] = UInt8(sum >> 8 & 0xFF)
        return packet
    }

    static func framePackets(_ frame: [UInt8]) -> [[UInt8]] {
        stride(from: 0, to: frame.count, by: chunk).map { packet(.frame, offset: $0, data: frame[$0..<min($0 + chunk, frame.count)]) }
    }

    /// Dabi hui keys ke USB codes. `nkro`: ek bit = ek key; warna 8 byte wali purani report.
    static func usages(_ report: [UInt8], nkro: Bool) -> Set<Int>? {
        if nkro {
            return Set(report.dropFirst().enumerated().flatMap { i, byte in (0..<8).filter { byte >> $0 & 1 == 1 }.map { 4 + i * 8 + $0 } })
        }
        guard report.count >= 8, report[2] != 1 else { return nil } // 1 = bahut saari keys ek saath, kuch pata nahi
        return Set((0..<8).filter { report[0] >> $0 & 1 == 1 }.map { 0xE0 + $0 } + report[2..<8].filter { $0 > 3 }.map(Int.init))
    }
}

/// Apne thread par frames bhejta hai aur Kreo ki keys sunta hai. Kaunsi key dabi, yeh sirf light ki jagah
/// tay karne ke liye memory mein rehta hai; na save hota hai, na kahin bheja jaata hai.
final class KreoStream {
    private final class Input {
        weak var stream: KreoStream?
        let vendor: Bool
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: KreoProtocol.packetSize)
        init(stream: KreoStream, vendor: Bool) { self.stream = stream; self.vendor = vendor }
        deinit { buffer.deallocate() }
    }

    private let lock = NSLock()
    private var look: KreoLook
    private var wantsIdle = false
    private var wantsDemoKey = false
    private var latest: [UInt8] = []
    private var stopping = false
    private var finished = false
    private let done = DispatchSemaphore(value: 0)

    // Sirf stream ke apne thread par
    private var engine = KreoEngine()
    private var reply: [UInt8]?
    private var bootKeys: Set<Int> = []
    private var nkroKeys: Set<Int> = []
    private var down: Set<Int> = []
    private(set) var framesSent = 0

    private let onTyping: (Bool) -> Void
    /// `true`: frames chal pade the. Thread khatm hone par ek baar.
    private let onEnd: (Bool) -> Void

    init(look: KreoLook, onTyping: @escaping (Bool) -> Void, onEnd: @escaping (Bool) -> Void) {
        self.look = look
        self.onTyping = onTyping
        self.onEnd = onEnd
    }

    var isFinished: Bool { lock.lock(); defer { lock.unlock() }; return finished }

    /// `onLight`: pehla frame keyboard ne le liya.
    func start(onLight: @escaping () -> Void = {}) {
        let thread = Thread { [self] in
            run(onLight: onLight)
            lock.lock()
            finished = true
            lock.unlock()
            done.signal()
            onEnd(framesSent > 0)
        }
        thread.qualityOfService = .userInitiated
        thread.name = "KeyGlow Kreo"
        thread.start()
    }

    func update(_ look: KreoLook, showIdle: Bool = false, demoKey: Bool = false) {
        lock.lock(); defer { lock.unlock() }
        self.look = look
        if showIdle { wantsIdle = true }
        if demoKey { wantsDemoKey = true }
    }

    /// Jo abhi keyboard par hai, window ke preview ke liye.
    var latestFrame: [UInt8] { lock.lock(); defer { lock.unlock() }; return latest }

    /// Keyboard ko uski apni saved light par lauta deta hai. `wait`: app band hone se pehle poora ho jaye.
    func stop(wait: Bool = false) {
        lock.lock()
        stopping = true
        lock.unlock()
        if wait { _ = done.wait(timeout: .now() + 1.5) }
    }

    private var isStopping: Bool { lock.lock(); defer { lock.unlock() }; return stopping }

    static func devices() -> [IOHIDDevice] {
        let manager = IOHIDManagerCreate(nil, 0)
        IOHIDManagerSetDeviceMatching(manager, [kIOHIDVendorIDKey: KreoProtocol.vendor, kIOHIDProductIDKey: KreoProtocol.product] as CFDictionary)
        return Array(IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> ?? [])
    }

    private func run(onLight: () -> Void) {
        var inputs: [(IOHIDDevice, Input)] = []
        var lights: IOHIDDevice?
        for device in Self.devices() {
            let vendor = IOHIDDeviceConformsTo(device, UInt32(KreoProtocol.usagePage), UInt32(KreoProtocol.usage))
            let result = IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone))
            guard result == kIOReturnSuccess else {
                NSLog("KeyGlow: Kreo open failed 0x%08x", UInt32(bitPattern: result))
                continue
            }
            let input = Input(stream: self, vendor: vendor)
            IOHIDDeviceRegisterInputReportCallback(device, input.buffer, KreoProtocol.packetSize, { context, _, _, _, id, bytes, count in
                let input = Unmanaged<Input>.fromOpaque(context!).takeUnretainedValue()
                input.stream?.received(Array(UnsafeBufferPointer(start: bytes, count: count)), id: id, vendor: input.vendor)
            }, Unmanaged.passUnretained(input).toOpaque())
            IOHIDDeviceScheduleWithRunLoop(device, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)
            inputs.append((device, input))
            if vendor { lights = device }
        }
        defer {
            for (device, input) in inputs {
                IOHIDDeviceRegisterInputReportCallback(device, input.buffer, KreoProtocol.packetSize, nil, nil)
                IOHIDDeviceUnscheduleFromRunLoop(device, CFRunLoopGetCurrent(), CFRunLoopMode.defaultMode.rawValue)
                IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
            }
        }
        guard let lights else { return }

        var sent: [UInt8] = [], sentAt = 0.0, typing = false, misses = 0
        while !isStopping {
            let now = ProcessInfo.processInfo.systemUptime
            lock.lock()
            engine.look = look
            if wantsIdle { engine.showIdle(); wantsIdle = false }
            if wantsDemoKey { engine.pressDemoKey(at: now); wantsDemoKey = false }
            let frame = engine.frame(at: now)
            latest = frame
            lock.unlock()
            if engine.isTyping != typing { typing = engine.isTyping; onTyping(typing) }
            // Wahi frame dobara sirf 0.1 second mein ek baar
            if frame != sent || now - sentAt > 0.1 {
                let ok = KreoProtocol.framePackets(frame).allSatisfy { send($0, to: lights) }
                misses = ok ? 0 : misses + 1
                if misses >= 3 { break }
                if ok { framesSent += 1; if framesSent == 1 { onLight() } }
                sent = frame
                sentAt = now
            }
            let end = now + 1.0 / 30
            repeat { CFRunLoopRunInMode(.defaultMode, max(end - ProcessInfo.processInfo.systemUptime, 0.001), true) }
            while ProcessInfo.processInfo.systemUptime < end
        }
        _ = send(KreoProtocol.packet(.endFrames), to: lights)
    }

    /// Ek packet, aur keyboard ke jawab ka intezaar.
    private func send(_ packet: [UInt8], to device: IOHIDDevice) -> Bool {
        reply = nil
        guard IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, 4, packet, packet.count) == kIOReturnSuccess else { return false }
        let end = ProcessInfo.processInfo.systemUptime + 0.15
        while ProcessInfo.processInfo.systemUptime < end {
            CFRunLoopRunInMode(.defaultMode, 0.02, true)
            if let reply, reply.count > 6, reply[3] == packet[3], reply[5] == packet[5], reply[6] == packet[6] { return true }
        }
        return false
    }

    private func received(_ report: [UInt8], id: UInt32, vendor: Bool) {
        if vendor, id == 4 { reply = report; return }
        if vendor, id != 1 { return } // volume knob, mouse
        guard let usages = KreoProtocol.usages(report, nkro: vendor) else { return }
        if vendor { nkroKeys = usages } else { bootKeys = usages }
        let now = ProcessInfo.processInfo.systemUptime
        let keys = Set(bootKeys.union(nkroKeys).compactMap { KreoLayout.keyForUsage[$0] })
        for key in keys.subtracting(down) { engine.press(key, at: now) }
        for key in down.subtracting(keys) { engine.release(key) }
        down = keys
    }
}
