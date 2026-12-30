import AppKit

/// Mac ke apne keyboard-light buttons (Touch Bar ya keyboard) ka event.
enum BrightnessKey: Int {
    // IOKit/hidsystem/ev_keymap.h: NX_KEYTYPE_ILLUMINATION_UP / DOWN / TOGGLE
    case up = 21, down = 22, toggle = 23

    /// `data1` ke upar ke 16 bits mein key hoti hai, neeche state (0x0A = dabi hui).
    init?(subtype: Int16, data1: Int) {
        guard subtype == 8, (data1 & 0xFF00) >> 8 == 0x0A else { return nil }
        self.init(rawValue: (data1 & 0xFFFF_0000) >> 16)
    }
}

/// macOS khud in buttons par is Mac ki light nahi badalta, isliye KeyGlow sunkar badalta hai.
/// Sirf upar wali teen keys dekhta hai; typing nahi sunta.
@MainActor
final class BrightnessKeyMonitor {
    private var monitors: [Any] = []

    init(handler: @escaping @MainActor (BrightnessKey) -> Void) {
        let handle: (NSEvent) -> Void = { event in
            guard let key = BrightnessKey(subtype: event.subtype.rawValue, data1: event.data1) else { return }
            MainActor.assumeIsolated {
                NSLog("KeyGlow: system keyboard-light button %d", key.rawValue)
                handler(key)
            }
        }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: .systemDefined, handler: handle) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: .systemDefined, handler: { handle($0); return $0 }) { monitors.append(m) }
    }
}
