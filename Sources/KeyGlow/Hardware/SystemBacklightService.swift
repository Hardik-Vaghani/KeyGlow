import Foundation

/// Un MacBooks ke liye jahan macOS khud keyboard light sambhalta hai (jaise Apple silicon).
/// Apple ka private CoreBrightness use karta hai, isliye har cheez pehle check hoti hai.
///
/// Bina built-in display wale T2 Mac par yeh "success" bolta hai par light nahi badalti.
/// Wahan brightness -1 aati hai, isliye use available nahi maante.
final class SystemBacklightService: KeyboardBacklightServiceProtocol, @unchecked Sendable {

    private typealias GetFloat = @convention(c) (AnyObject, Selector, UInt64) -> Float
    private typealias GetBool = @convention(c) (AnyObject, Selector, UInt64) -> Bool
    private typealias SetFloat = @convention(c) (AnyObject, Selector, Float, UInt64) -> Bool

    private let client: NSObject?
    private let lock = NSLock()

    init() {
        dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_LAZY)
        let object = (NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type)?.init()
        let needed = ["copyKeyboardBacklightIDs", "brightnessForKeyboard:", "setBrightness:forKeyboard:"]
        client = needed.allSatisfy { object?.responds(to: NSSelectorFromString($0)) == true } ? object : nil
    }

    var systemManaged: Bool { true }
    var range: ClosedRange<Int> { 1...1000 }
    var isAvailable: Bool { readRaw() != nil }

    func readRaw() -> Int? {
        lock.withLock {
            guard let client else { return nil }
            for id in keyboards(client) {
                let value = method(client, "brightnessForKeyboard:", as: GetFloat.self)(client, NSSelectorFromString("brightnessForKeyboard:"), id)
                if value >= 0 { return min(Int((value * 1000).rounded()), 1000) }
            }
            return nil
        }
    }

    func writeRaw(_ value: Int, fadeMilliseconds: UInt32) -> Bool {
        lock.withLock {
            guard let client else { return false }
            let set = method(client, "setBrightness:forKeyboard:", as: SetFloat.self)
            return keyboards(client).reduce(false) {
                set(client, NSSelectorFromString("setBrightness:forKeyboard:"), Float(value) / 1000, $1) || $0
            }
        }
    }

    /// Built-in keyboard mile to sirf wahi, warna jitne macOS bataye.
    private func keyboards(_ client: NSObject) -> [UInt64] {
        let ids = (client.perform(NSSelectorFromString("copyKeyboardBacklightIDs"))?.takeRetainedValue() as? [NSNumber] ?? [])
            .map(\.uint64Value)
        let selector = NSSelectorFromString("isKeyboardBuiltIn:")
        guard client.responds(to: selector) else { return ids }
        let isBuiltIn = method(client, "isKeyboardBuiltIn:", as: GetBool.self)
        let builtIn = ids.filter { isBuiltIn(client, selector, $0) }
        return builtIn.isEmpty ? ids : builtIn
    }

    private func method<T>(_ object: NSObject, _ name: String, as type: T.Type) -> T {
        unsafeBitCast(object.method(for: NSSelectorFromString(name)), to: type)
    }
}

/// Is Mac par jo tareeka sach mein chalta hai, use chunta hai.
/// Intel: seedha HID device pehle (Hardik ke Mac par yahi chalta hai). Apple silicon: macOS ka tareeka pehle.
final class AutoBacklightService: KeyboardBacklightServiceProtocol, @unchecked Sendable {

    private let candidates: [KeyboardBacklightServiceProtocol]
    private var chosen: KeyboardBacklightServiceProtocol?
    private let lock = NSLock()

    init(candidates: [KeyboardBacklightServiceProtocol]? = nil) {
        #if arch(arm64)
        self.candidates = candidates ?? [SystemBacklightService(), KeyboardBacklightService()]
        #else
        self.candidates = candidates ?? [KeyboardBacklightService(), SystemBacklightService()]
        #endif
    }

    /// Ek baar mil jaaye to wahi rehta hai; na mile to agli baar phir khojta hai.
    private var current: KeyboardBacklightServiceProtocol {
        lock.withLock {
            if let chosen { return chosen }
            chosen = candidates.first { $0.isAvailable }
            return chosen ?? candidates[0]
        }
    }

    var systemManaged: Bool { current.systemManaged }
    var isAvailable: Bool { current.isAvailable }
    var range: ClosedRange<Int> { current.range }
    func readRaw() -> Int? { current.readRaw() }
    func writeRaw(_ value: Int, fadeMilliseconds: UInt32) -> Bool { current.writeRaw(value, fadeMilliseconds: fadeMilliseconds) }
    func makeWriter() -> BacklightWriter? { current.makeWriter() }
}
