import Foundation
import IOKit
import IOKit.hid

/// Hardware layer. Tests mein mock karne ke liye protocol.
protocol KeyboardBacklightServiceProtocol: Sendable {
    var isAvailable: Bool { get }
    var range: ClosedRange<Int> { get }
    /// True: macOS khud light aur uske buttons sambhalta hai; KeyGlow uske saath chalta hai.
    var systemManaged: Bool { get }
    /// Keyboard driver ki abhi ki raw value; nahi mili to nil.
    func readRaw() -> Int?
    /// 0 = off. True matlab device ne command le li (light dikhne ka saboot nahi).
    func writeRaw(_ value: Int, fadeMilliseconds: UInt32) -> Bool
    /// Effects ke liye: device ek baar khulta hai, phir sirf brightness jaati hai.
    func makeWriter() -> BacklightWriter?
}

/// Sirf On levels likhta hai (range ke andar).
protocol BacklightWriter: Sendable {
    func write(_ value: Int, fadeMilliseconds: UInt32) -> Bool
}

extension KeyboardBacklightServiceProtocol {
    func makeWriter() -> BacklightWriter? { isAvailable ? PlainWriter(service: self) : nil }
}

private struct PlainWriter: BacklightWriter {
    let service: KeyboardBacklightServiceProtocol
    func write(_ value: Int, fadeMilliseconds: UInt32) -> Bool { service.writeRaw(value, fadeMilliseconds: fadeMilliseconds) }
}

/// macOS ke "Keyboard Backlight" HID device se seedha baat karta hai.
///
/// Zaroori: `IORegistryEntrySetCFProperty` se `KeyboardBacklightBrightness` set karna kaam
/// nahi karta. Woh "success" deta hai, par value sirf HIDEventServiceProperties mein save
/// hoti hai aur driver par 0 hi rehta hai. Asli raasta yeh feature reports hain:
///   Report 1: [id, level u32, fade ms u32]
///   Report 3: [id, on/off u8, fade ms u32]
struct KeyboardBacklightService: KeyboardBacklightServiceProtocol {

    private static let vendorUsagePage = 0xFF00
    private static let backlightUsage = 0x0F
    private static let driverClass = "AppleHIDKeyboardEventDriverV2"

    var systemManaged: Bool { false }
    var isAvailable: Bool { !devices().isEmpty }

    var range: ClosedRange<Int> {
        guard let p = driverProperty("KeyboardBacklightParameters") as? [String: Any],
              let lo = p["KeyboardBacklightMinOn"] as? Int,
              let hi = p["KeyboardBacklightMaxOn"] as? Int, lo < hi else { return 32...512 }
        return lo...hi
    }

    func readRaw() -> Int? {
        (driverProperty("KeyboardBacklightBrightness") as? NSNumber)?.intValue
    }

    func writeRaw(_ value: Int, fadeMilliseconds: UInt32) -> Bool {
        var ok = false
        for device in devices() {
            guard IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess else { continue }
            defer { IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone)) }
            let power = [UInt8(3), value > 0 ? 1 : 0] + Self.bytes(fadeMilliseconds)
            var sent = Self.send(power, to: device)
            if value > 0 {
                let level = [UInt8(1)] + Self.bytes(UInt32(value)) + Self.bytes(fadeMilliseconds)
                sent = Self.send(level, to: device) && sent
            }
            ok = ok || sent
        }
        return ok
    }

    func makeWriter() -> BacklightWriter? {
        for device in devices() {
            guard IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess else { continue }
            if Self.send([3, 1] + Self.bytes(100), to: device) { return HIDWriter(device: device) }
            IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        return nil
    }

    private final class HIDWriter: BacklightWriter, @unchecked Sendable {
        private let device: IOHIDDevice
        init(device: IOHIDDevice) { self.device = device }
        deinit { IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone)) }
        func write(_ value: Int, fadeMilliseconds: UInt32) -> Bool {
            send([1] + bytes(UInt32(value)) + bytes(fadeMilliseconds), to: device)
        }
    }

    // MARK: - Private

    private static func bytes(_ v: UInt32) -> [UInt8] {
        withUnsafeBytes(of: v.littleEndian) { Array($0) }
    }

    private static func send(_ report: [UInt8], to device: IOHIDDevice) -> Bool {
        IOHIDDeviceSetReport(device, kIOHIDReportTypeFeature, CFIndex(report[0]), report, report.count) == kIOReturnSuccess
    }

    /// Har baar naya khojte hain, taaki sleep/wake ke baad purana handle na bache.
    private func devices() -> [IOHIDDevice] {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerSetDeviceMatching(manager, [
            kIOHIDDeviceUsagePageKey: Self.vendorUsagePage,
            kIOHIDDeviceUsageKey: Self.backlightUsage,
        ] as CFDictionary)
        let found = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> ?? []
        // Isi usage wala "Apple Internal Keyboard / Trackpad" bhi milta hai jo alag device hai.
        return found.filter {
            IOHIDDeviceGetProperty($0, kIOHIDPrimaryUsagePageKey as CFString) as? Int == Self.vendorUsagePage
                && IOHIDDeviceGetProperty($0, kIOHIDPrimaryUsageKey as CFString) as? Int == Self.backlightUsage
        }
    }

    /// Saare keyboards mein se pehla jiske driver par yeh property ho.
    private func driverProperty(_ key: String) -> Any? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(Self.driverClass), &iterator)
                == kIOReturnSuccess else { return nil }
        defer { IOObjectRelease(iterator) }
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            if let value = IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0) {
                return value.takeRetainedValue()
            }
        }
        return nil
    }
}
