import Foundation

/// Kreo Hive 98 par jab type nahi ho raha. Naam Kreo ke apne modes ke hain, chaal KeyGlow khud banata hai.
/// rawValue settings mein save hoti hai, isliye naam mat badalna.
enum KreoIdle: String, CaseIterable, Identifiable {
    case wave = "Wave", clouds = "Clouds", wheel = "Wheel", spectrum = "Spectrum", breathing = "Breathing"
    case fixed = "Static", stars = "Stars", flowers = "Flowers", swift = "Swift", hurricane = "Hurricane"
    case cartoon = "Cartoon", digital = "Digital", visor = "Visor", surmount = "Surmount", circle = "Circle"
    var id: Self { self }

    var detail: String {
        switch self {
        case .wave: return "Rolls from left to right."
        case .clouds: return "Soft patches drift across."
        case .wheel: return "Turns around the middle."
        case .spectrum: return "All keys change color together."
        case .breathing: return "All keys glow, then fade."
        case .fixed: return "Stays still."
        case .stars: return "Keys twinkle quickly."
        case .flowers: return "Circles open around random keys."
        case .swift: return "Rolls from top to bottom."
        case .hurricane: return "A spiral spins around the middle."
        case .cartoon: return "Fills up column by column, then empties."
        case .digital: return "Keys twinkle slowly."
        case .visor: return "A bar sweeps left and right."
        case .surmount: return "Rows light up from the bottom."
        case .circle: return "Rings grow from the middle."
        }
    }

    /// `hue` 0...1 rang ka chakkar, `level` 0...1 chamak. `rainbow` mein rang chalta hai, ek rang mein chamak chalti hai.
    func light(_ key: KreoKey, index: Int, at t: Double, rainbow: Bool) -> (hue: Double, level: Double) {
        let x = key.cx / KreoLayout.width, y = key.cy / KreoLayout.height
        let dx = key.cx - KreoLayout.width / 2, dy = (key.cy - KreoLayout.height / 2) * 1.6
        let distance = (dx * dx + dy * dy).squareRoot(), angle = atan2(dy, dx) / (2 * .pi)
        /// Chalti lehar: rainbow mein poori jali, ek rang mein ujala-andhera
        func moving(_ phase: Double) -> (Double, Double) { (phase, rainbow ? 1 : 0.04 + 0.96 * pow(0.5 + 0.5 * cos(2 * .pi * phase), 2)) }
        /// Har key apne waqt par timtimati hai
        func twinkle(_ period: Double, _ share: Double) -> (Double, Double) {
            let own = period * (0.7 + 0.6 * Wave.hash(Double(index) + 5)), shifted = t + 40 * Wave.hash(Double(index) + 900)
            let turn = (shifted / own).rounded(.down), part = shifted / own - turn, seed = Double(index) * 13 + turn * 7
            return (Wave.hash(seed + 3), Wave.hash(seed) < share ? sin(.pi * part) : 0)
        }
        switch self {
        case .wave: return moving(x - t * 0.35)
        case .clouds:
            let drift = 0.5 * Wave.noise(key.cx * 0.45 - t * 0.9 + 100) + 0.5 * Wave.noise(key.cx * 0.3 + key.cy * 0.7 + t * 0.5 + 300)
            return (0.5 * x + drift * 0.6 + t * 0.03, 0.05 + 0.95 * Wave.smooth((drift - 0.25) / 0.5))
        case .wheel: return moving(angle - t * 0.3)
        case .spectrum: return (t * 0.12, 1)
        case .breathing: return ((t / 4).rounded(.down) * 0.17, 0.03 + 0.97 * (0.5 - 0.5 * cos(2 * .pi * t / 4)))
        case .fixed: return (x, 1)
        case .stars: return twinkle(0.8, 0.35)
        case .digital: return twinkle(3, 0.45)
        case .flowers:
            var best = (hue: 0.0, level: 0.0)
            // Teen phool ek saath, alag-alag waqt par
            for i in 0..<3 {
                let own = t / 2.4 + Double(i) / 3, turn = own.rounded(.down), age = own - turn, seed = turn * 3 + Double(i)
                let ox = Wave.hash(seed + 20) * KreoLayout.width, oy = Wave.hash(seed + 70) * KreoLayout.height
                let away = hypot(key.cx - ox, key.cy - oy), size = 4.5 * Wave.smooth(age / 0.5)
                let level = (1 - Wave.smooth(away - size + 0.5)) * (1 - Wave.smooth((age - 0.45) / 0.55))
                if level > best.level { best = (Wave.hash(seed + 9), level) }
            }
            return best
        case .swift: return moving(y - t * 0.5)
        case .hurricane: return moving(angle * 2 + distance * 0.09 - t * 0.7)
        case .cartoon:
            let part = (t / 5).truncatingRemainder(dividingBy: 1)
            let level = part < 0.5 ? Wave.smooth((part * 2.2 - x) * 12) : 1 - Wave.smooth(((part - 0.5) * 2.2 - x) * 12)
            return (x + (t / 5).rounded(.down) * 0.2, level)
        case .visor:
            let part = (t / 3).truncatingRemainder(dividingBy: 1), place = part < 0.5 ? part * 2 : 2 - part * 2
            return (t * 0.1, 0.02 + 0.98 * Wave.bell(key.cx, place * KreoLayout.width, 1.5))
        case .surmount:
            let part = (t / 3).truncatingRemainder(dividingBy: 1)
            return (y * 0.6 + (t / 3).rounded(.down) * 0.3, Wave.smooth((part * 1.6 - (1 - y)) * 7) * (1 - Wave.smooth((part - 0.75) / 0.25)))
        case .circle: return moving(distance / 9 - t * 0.5)
        }
    }
}

/// Kreo par key dabane par. Yahan har key ki jagah pata hai, isliye light usi key se nikalti hai.
enum KreoTyping: String, CaseIterable, Identifiable {
    case ripple = "Ripple", reactive = "Reactive", stream = "Stream"
    var id: Self { self }

    var detail: String {
        switch self {
        case .ripple: return "A ring spreads out from the key."
        case .reactive: return "The key you press glows, then fades."
        case .stream: return "Light runs along the key's row."
        }
    }

    func level(_ key: KreoKey, pressed: KreoKey, age: Double) -> Double {
        let away = hypot(key.cx - pressed.cx, key.cy - pressed.cy)
        switch self {
        case .ripple: return Wave.bell(away, age * 13, 1.1) * (1 - Wave.smooth((age - 0.2) / 1.3))
        case .reactive: return away < 0.1 ? Wave.decay(age, 0.45) : 0
        case .stream:
            // Do key unchi keys (numpad) apni dono lines mein ginti hain
            let sameRow = key.y < pressed.y + pressed.height - 0.1 && pressed.y < key.y + key.height - 0.1
            return sameRow ? Wave.smooth((age * 22 - abs(key.cx - pressed.cx) + 1) / 1.5) * Wave.decay(age, 0.4) : 0
        }
    }
}

enum KreoColor: String, CaseIterable, Identifiable {
    case rainbow = "Rainbow", white = "White", red = "Red", orange = "Orange", yellow = "Yellow", green = "Green"
    case cyan = "Cyan", blue = "Blue", purple = "Purple", pink = "Pink"
    var id: Self { self }

    /// nil = rainbow
    var rgb: (Double, Double, Double)? {
        switch self {
        case .rainbow: return nil
        case .white: return (1, 1, 1)
        case .red: return (1, 0, 0)
        case .orange: return (1, 0.35, 0)
        case .yellow: return (1, 0.8, 0)
        case .green: return (0, 1, 0)
        case .cyan: return (0, 1, 1)
        case .blue: return (0, 0.1, 1)
        case .purple: return (0.55, 0, 1)
        case .pink: return (1, 0.1, 0.5)
        }
    }

    static func hue(_ value: Double) -> (Double, Double, Double) {
        let h = (value - value.rounded(.down)) * 6
        func part(_ shift: Double) -> Double {
            let x = (h + shift).truncatingRemainder(dividingBy: 6)
            return min(max(min(x, 4 - x), 0), 1)
        }
        return (part(2), part(0), part(4))
    }
}

struct KreoLook: Equatable {
    static let levels = [0, 25, 50, 75, 100]

    var idle = KreoIdle.wave
    var typing = KreoTyping.ripple
    var color = KreoColor.rainbow
    var speed = EffectSpeed.normal
    /// Kreo ki tarah chaar level, aur 0 = andhera
    var brightness = 100
}

/// Har key ka rang banata hai. Hardware ka kuch nahi jaanta, isliye test ho sakta hai.
struct KreoEngine {
    var look = KreoLook()
    private(set) var isTyping = false
    private var presses: [(key: Int, time: Double, hue: Double)] = []
    private var held: Set<Int> = []
    private var idleTime = 0.0
    private var mix = 0.0 // 0 = idle, 1 = typing
    private var last: Double?

    mutating func press(_ key: Int, at now: Double) {
        held.insert(key)
        presses.append((key, now, (now * 0.13).truncatingRemainder(dividingBy: 1)))
        if presses.count > 30 { presses.removeFirst(presses.count - 30) }
    }

    mutating func release(_ key: Int) { held.remove(key) }

    /// Typing effect chunte hi dikhe: jaise beech ki G key dabi aur chhooti.
    mutating func pressDemoKey(at now: Double) {
        guard let key = KreoLayout.keyForUsage[0x0A] else { return }
        press(key, at: now)
        release(key)
    }

    /// Naya idle effect chunte hi dikhe.
    mutating func showIdle() {
        presses = []
        mix = 0
    }

    /// 128 lights, har ek ke red, green, blue.
    mutating func frame(at now: Double) -> [UInt8] {
        let dt = min(max(now - (last ?? now), 0), 0.1)
        idleTime += dt * look.speed.factor
        last = now
        presses.removeAll { now - $0.time > 6 }
        isTyping = presses.last.map { now - $0.time < 2.5 } ?? false
        mix = isTyping ? min(1, mix + dt / 0.08) : max(0, mix - dt / 1.0)

        var frame = [UInt8](repeating: 0, count: KreoLayout.slots * 3)
        let fixed = look.color.rgb, bright = Double(look.brightness) / 100
        for (index, key) in KreoLayout.keys.enumerated() {
            var red = 0.0, green = 0.0, blue = 0.0
            func add(_ hue: Double, _ level: Double, always: Bool = false) {
                // Aankh ko chamak barabar kadmon mein dikhe
                let light = pow(min(max(level, 0), 1), 1.8)
                let c = always ? KreoColor.hue(hue) : fixed ?? KreoColor.hue(hue)
                red += c.0 * light; green += c.1 * light; blue += c.2 * light
            }
            if mix < 1 {
                let idle = look.idle.light(key, index: index, at: idleTime, rainbow: fixed == nil)
                add(idle.hue, idle.level * (1 - mix), always: look.idle == .spectrum)
            }
            if mix > 0 {
                for press in presses {
                    let level = look.typing.level(key, pressed: KreoLayout.keys[press.key], age: (now - press.time) * look.speed.factor)
                    // Lehar jaise-jaise door jaati hai, rang badalta hai
                    let hue = press.hue + (look.typing == .reactive ? 0 : hypot(key.cx - KreoLayout.keys[press.key].cx, key.cy - KreoLayout.keys[press.key].cy) / 16)
                    if level > 0.01 { add(hue, level * mix) }
                }
                if look.typing == .reactive, held.contains(index), let press = presses.last(where: { $0.key == index }) { add(press.hue, mix) }
            }
            for (offset, value) in [red, green, blue].enumerated() {
                frame[key.slot * 3 + offset] = UInt8((min(value, 1) * bright * 255).rounded())
            }
        }
        return frame
    }
}
