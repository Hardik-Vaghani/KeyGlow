import Foundation

/// Jab koi type nahi kar raha. `t` second mein, jawab 0...1 (chuni hui brightness ka hissa).
/// rawValue settings mein save hoti hai, isliye purane naam mat badalna.
enum IdleEffect: String, CaseIterable, Identifiable {
    // Kreo Hive 98 ke 15 modes, usi kram mein, ek hi light ke liye badle hue
    case wave = "Wave", clouds = "Clouds", wheel = "Wheel", spectrum = "Spectrum", breathe = "Breathe"
    case steady = "Steady light", starlight = "Starlight", flowers = "Flowers", swift = "Swift", hurricane = "Hurricane"
    case cartoon = "Cartoon", digital = "Digital", visor = "Visor", surmount = "Surmount", circle = "Circle"
    // Sirf Mac ke keyboard ke liye
    case deepBreath = "Deep breath", heartbeat = "Heartbeat"
    case blink = "Blink", doubleBlink = "Double blink", candle = "Candle", lightning = "Lightning"
    case lighthouse = "Lighthouse", stairs = "Stairs", sos = "SOS", dim = "Stay dim"
    var id: Self { self }

    /// Kreo ke 15 modes ka ek-light roop
    static let likeKreo = Array(allCases.prefix(15))
    /// Mac tab aur shortcut mein sirf yahi. Baaki effects ki chaal keys ke beech ghoomti hai, jo ek hi light par
    /// samajh nahi aati, isliye band hain. Kisi ko wapas laana ho to bas yahan jodo.
    static let onMac: [Self] = [.breathe, .deepBreath, .heartbeat, .candle, .lightning, .blink, .doubleBlink, .sos, .steady, .dim]

    /// Dikhne wala naam, wahi jo Kreo tab mein hai.
    var name: String {
        switch self {
        case .breathe: return "Breathing"
        case .steady: return "Static"
        case .starlight: return "Stars"
        default: return rawValue
        }
    }

    var detail: String {
        switch self {
        case .breathe: return "Slowly brighter, then slowly dimmer."
        case .deepBreath: return "Rises, holds, then fades out."
        case .heartbeat: return "Two beats, then a short rest."
        case .blink: return "On, then almost off."
        case .doubleBlink: return "Two quick blinks, then dark."
        case .candle: return "Flickers softly like a flame."
        case .lightning: return "Dark, with sudden flashes."
        case .lighthouse: return "The light sweeps past and goes."
        case .stairs: return "Five steps up, five steps down."
        case .sos: return "Morse code: short, long, short."
        case .wave: return "Rolls in slowly, breaks, then falls back."
        case .clouds: return "Drifts between dim and bright."
        case .starlight: return "Dark, with small twinkles."
        case .flowers: return "Opens fast, closes slowly."
        case .hurricane: return "Spins faster and faster, then calms."
        case .wheel: return "Comes round bright, then softer."
        case .spectrum: return "Glides from one brightness to the next."
        case .swift: return "Quick rolls, one after another."
        case .cartoon: return "Fills up bit by bit, then empties."
        case .digital: return "Dark, with slow twinkles."
        case .visor: return "Sweeps past, then back again."
        case .surmount: return "Six steps up, then fades."
        case .circle: return "Pulses that grow, then start again."
        case .steady: return "Stays at your brightness."
        case .dim: return "Almost off until you type."
        }
    }

    /// 1 = jala, 0 = bujha, ek kadam 0.25 second
    private static let morse = Array("10101000111011101110001010100000000").map { $0 == "1" }

    func level(at t: Double) -> Double {
        func phase(_ period: Double) -> Double { t.truncatingRemainder(dividingBy: period) }
        switch self {
        case .breathe: return 0.04 + 0.96 * (0.5 - 0.5 * cos(2 * .pi * t / 4))
        case .deepBreath:
            let x = phase(11)
            return 0.03 + 0.97 * (x < 4 ? Wave.smooth(x / 4) : x < 6 ? 1 : 1 - Wave.smooth((x - 6) / 4))
        case .heartbeat: return 0.06 + 0.94 * Wave.thump(phase(1.4))
        case .blink: return phase(1.4) < 0.7 ? 1 : 0
        case .doubleBlink:
            let x = phase(2.4)
            return x < 0.2 || (x > 0.4 && x < 0.6) ? 1 : 0.04
        case .candle: return 0.4 + 0.4 * Wave.noise(t * 3) + 0.2 * Wave.noise(t * 7 + 50)
        case .lightning:
            let c = (t / 3).rounded(.down), d = t - c * 3 - 0.3 - Wave.hash(c) * 1.5
            return 0.05 + 0.95 * max(Wave.decay(d, 0.1), 0.7 * Wave.decay(d - 0.4, 0.35))
        case .lighthouse: return 0.03 + 0.97 * Wave.bell(phase(4), 2, 0.42)
        case .stairs:
            let i = Int(phase(3.6) / 0.45) % 8
            return 0.1 + 0.9 * Double(i < 5 ? i : 8 - i) / 4
        case .sos: return Self.morse[Int(phase(Double(Self.morse.count) * 0.25) / 0.25) % Self.morse.count] ? 1 : 0.03
        case .wave:
            let x = phase(3.2) / 3.2
            return 0.06 + 0.94 * (x < 0.65 ? pow(Wave.smooth(x / 0.65), 1.6) : 1 - Wave.smooth((x - 0.65) / 0.35))
        case .clouds: return 0.08 + 0.92 * Wave.smooth((0.7 * Wave.noise(t * 0.6) + 0.3 * Wave.noise(t * 1.3 + 90) - 0.2) / 0.55)
        case .wheel:
            // Ujla hissa saamne aata hai, phir aadhe chakkar baad halka hissa
            let x = phase(3.3)
            return 0.05 + 0.95 * max(Wave.bell(x, 0.85, 0.42), 0.4 * Wave.bell(x, 2.5, 0.42))
        case .spectrum:
            let levels = [1, 0.3, 0.7, 0.12, 0.85, 0.45], x = phase(9) / 1.5, i = Int(x) % 6
            return levels[i] + (levels[(i + 1) % 6] - levels[i]) * Wave.smooth((x - Double(i) - 0.35) / 0.65)
        case .swift:
            let x = phase(0.7) / 0.7
            return 0.05 + 0.95 * (x < 0.25 ? Wave.smooth(x / 0.25) : pow(1 - (x - 0.25) / 0.75, 1.5))
        case .cartoon:
            let x = phase(5)
            let step = (x / 0.25).rounded(.down)
            return x < 3 ? 0.04 + 0.96 * (step + Wave.smooth(x / 0.25 - step)) / 12 : 1 - 0.96 * Wave.smooth((x - 3.4) / 1.2)
        case .digital:
            // Dheeme taare, do ek saath
            func star(_ period: Double, _ seed: Double) -> Double {
                let c = (t / period).rounded(.down)
                return (0.35 + 0.65 * Wave.hash(c + seed)) * pow(sin(.pi * (t / period - c)), 8)
            }
            return 0.04 + 0.96 * max(star(3.1, 11), star(4.3, 400))
        case .visor:
            // Ek taraf jaate paas se, lautte hue door se
            let x = phase(3)
            return 0.04 + 0.96 * max(Wave.bell(x, 0.6, 0.2), 0.6 * Wave.bell(x, 1.5, 0.2))
        case .surmount:
            let x = phase(4)
            return x < 2.4 ? Double(Int(x / 0.4) + 1) / 6 : 0.04 + 0.96 * (1 - Wave.smooth((x - 2.8) / 1))
        case .circle:
            let x = phase(3.6), ring = (x / 0.6).rounded(.down)
            return 0.05 + 0.95 * min(1, (ring + 1) / 5) * pow(sin(.pi * (x / 0.6 - ring)), 2)
        case .starlight:
            // Do taare, alag-alag raftaar par, har baar alag chamak
            func star(_ period: Double, _ seed: Double) -> Double {
                let c = (t / period).rounded(.down), d = t - c * period
                return (0.3 + 0.7 * Wave.hash(c + seed)) * Wave.bell(d, period * (0.3 + 0.4 * Wave.hash(c + seed + 50)), 0.09)
            }
            return 0.05 + 0.95 * max(star(0.9, 3), star(1.3, 700))
        case .flowers:
            let x = phase(3)
            return 0.05 + 0.95 * (x < 0.5 ? Wave.smooth(x / 0.5) : 1 - Wave.smooth((x - 0.5) / 2.2))
        case .hurricane:
            // 8 second mein 12 chakkar; raftaar beech mein sabse zyada
            let x = phase(8) / 8
            return 0.06 + 0.94 * (0.5 - 0.5 * cos(2 * .pi * 12 * Wave.smooth(x)))
        case .steady: return 1
        case .dim: return 0
        }
    }
}

/// Do jagah effect chuna jaata hai: jab type nahi ho raha, aur type karte waqt.
enum EffectSlot {
    case idle, typing
    var title: String { self == .idle ? "When you are not typing" : "While you type" }
}

/// Effects kitne tez chalein. rawValue settings mein save hoti hai.
enum EffectSpeed: Int, CaseIterable, Identifiable {
    case verySlow = 1, slow, normal, fast, veryFast
    var id: Self { self }
    var name: String { ["Very slow", "Slow", "Normal", "Fast", "Very fast"][rawValue - 1] }
    var factor: Double { [0.45, 0.7, 1, 1.5, 2.2][rawValue - 1] }
    func moved(_ steps: Int) -> Self { Self(rawValue: min(max(rawValue + steps, 1), 5)) ?? self }
}

extension CaseIterable where Self: Equatable {
    /// List mein agla; aakhri ke baad phir pehla.
    var next: Self {
        next(in: Array(Self.allCases))
    }

    func next(in list: [Self]) -> Self {
        list[((list.firstIndex(of: self) ?? -1) + 1) % list.count]
    }
}

/// Ek key press. Kaunsi key thi, yeh nahi pata.
struct KeyPress {
    let time: Double
    /// Shuru se ab tak kaunse number ki press
    let index: Int
    /// Bina 1.5 second ruke kitni keys ho chuki, 1 se shuru
    let combo: Int
}

/// Typing effect ko itna hi pata hota hai.
struct TypingMoment {
    var now = 0.0
    var presses: [KeyPress] = []
    var held = false
    var releasedAt = -99.0
    /// Aakhri Space ya Return; sirf "Space and Return" effect mein bharta hai
    var bigPressAt = -99.0

    var sinceLast: Double { presses.last.map { now - $0.time } ?? 99 }
    /// 0...1, kitna tez type ho raha hai
    var speed: Double { min(1, presses.reduce(0) { $0 + Wave.decay(now - $1.time, 1.4) } / 5) }

    /// Waisa hi pal, par sab kuch `factor` guna tez beeta hua.
    func faster(by factor: Double) -> TypingMoment {
        func move(_ time: Double) -> Double { now - (now - time) * factor }
        return TypingMoment(now: now, presses: presses.map { KeyPress(time: move($0.time), index: $0.index, combo: $0.combo) },
                            held: held, releasedAt: move(releasedAt), bigPressAt: move(bigPressAt))
    }
}

/// Type karte waqt.
enum TypingEffect: String, CaseIterable, Identifiable {
    // Pehle teen Kreo ke key press modes jaise
    case ripple = "Ripple", pulse = "Pulse", stream = "Stream"
    case dip = "Dip", longGlow = "Long glow"
    case hold = "Hold to glow", heartbeat = "Heartbeat", stepUp = "Step up", random = "Random"
    case bigKeys = "Space and Return"
    case speedGlow = "Speed glow", focus = "Focus", wake = "Wake up", fastBreath = "Fast breath", combo = "Combo"
    case steady = "Steady light"
    var id: Self { self }

    /// Dikhne wala naam, wahi jo Kreo tab mein hai.
    var name: String {
        switch self {
        case .pulse: return "Reactive"
        case .bigKeys: return "Big keys"
        case .steady: return "Static"
        default: return rawValue
        }
    }

    static let likeKreo: [Self] = [.ripple, .pulse, .stream]
    /// Mac tab aur shortcut mein sirf yahi; baaki band hain, wajah `IdleEffect.onMac` jaisi.
    static let onMac: [Self] = [.pulse, .dip, .longGlow, .hold, .heartbeat, .bigKeys, .speedGlow, .focus, .wake, .steady]
    static let perKey: [Self] = likeKreo + [.dip, .longGlow, .hold, .heartbeat, .stepUp, .random, .bigKeys]
    static let bySpeed: [Self] = [.speedGlow, .focus, .wake, .fastBreath, .combo, .steady]

    var detail: String {
        switch self {
        case .ripple: return "One flash, then two smaller ones."
        case .pulse: return "Every key flashes, then fades."
        case .stream: return "Runs at full light, then dies away."
        case .dip: return "Stays on, dips with every key."
        case .longGlow: return "Fades out very slowly after a key."
        case .hold: return "On for as long as a key is down."
        case .heartbeat: return "Two beats for every key."
        case .stepUp: return "Brighter with each key, 8 steps."
        case .random: return "A new brightness for every key."
        case .bigKeys: return "Space and Return glow fully, letters softly."
        case .speedGlow: return "The faster you type, the brighter."
        case .focus: return "Dims while you type, full when you stop."
        case .wake: return "On at the first key, off after 3 seconds."
        case .fastBreath: return "Breathes faster as you type faster."
        case .combo: return "12 keys without a break: 3 flashes."
        case .steady: return "Stays at your brightness."
        }
    }

    /// Aakhri key ke itni der baad idle mode aata hai.
    var holdSeconds: Double { self == .wake ? 4.2 : 2.5 }

    func level(_ m: TypingMoment) -> Double {
        func strongest(_ f: (Double) -> Double) -> Double { m.presses.map { f(m.now - $0.time) }.max() ?? 0 }
        switch self {
        // Lehar: ek badi chamak, phir do chhoti
        case .ripple:
            return 0.06 + 0.94 * strongest { max(Wave.decay($0, 0.12), 0.55 * Wave.decay($0 - 0.35, 0.12), 0.28 * Wave.decay($0 - 0.7, 0.14)) }
        case .pulse: return 0.12 + 0.88 * strongest { Wave.decay($0, 0.32) }
        case .stream: return 0.05 + 0.95 * strongest { $0 < 0.35 ? 1 : Wave.decay($0 - 0.35, 0.3) }
        case .dip: return 1 - 0.88 * strongest { Wave.decay($0, 0.28) }
        case .longGlow: return 0.04 + 0.96 * strongest { Wave.decay($0, 1.8) }
        case .hold: return 0.05 + 0.95 * (m.held ? 1 : Wave.decay(m.now - m.releasedAt, 0.12))
        case .heartbeat: return 0.08 + 0.92 * Wave.thump(m.sinceLast)
        case .stepUp: return m.presses.last.map { Double($0.index % 8 + 1) / 8 } ?? 0.06
        case .random:
            guard let i = m.presses.last?.index else { return 0.3 }
            let a = Wave.hash(Double(i - 1)), b = Wave.hash(Double(i))
            return 0.08 + 0.92 * (a + (b - a) * Wave.smooth(m.sinceLast / 0.12))
        case .bigKeys:
            return 0.08 + 0.92 * max(0.32 * strongest { Wave.decay($0, 0.2) }, Wave.decay(m.now - m.bigPressAt, 0.55))
        case .speedGlow: return 0.08 + 0.92 * m.speed
        case .focus: return 1 - 0.8 * m.speed
        case .wake: return 1 - Wave.smooth((m.sinceLast - 3) / 1.2)
        case .fastBreath:
            // Har press saans ko thoda aage badhati hai; purani presses ka poora hissa index se aata hai
            let old = 0.2 * Double(m.presses.first?.index ?? 0)
            let turns = m.presses.reduce(m.now * 0.22 + old) { $0 + 0.2 * (1 - Wave.decay(m.now - $1.time, 1.4)) }
            return 0.05 + 0.95 * (0.5 - 0.5 * cos(2 * .pi * turns))
        case .combo:
            guard let last = m.presses.last else { return 0.04 }
            if let full = m.presses.last(where: { $0.combo % 12 == 0 }), m.now - full.time < 1.2 {
                return (m.now - full.time).truncatingRemainder(dividingBy: 0.4) < 0.2 ? 1 : 0.1
            }
            return max(0.04, Double(last.combo % 12) / 12 * (1 - Wave.smooth((m.sinceLast - 1.5) / 0.8)))
        case .steady: return 1
        }
    }
}

enum Wave {
    static func smooth(_ x: Double) -> Double { let x = min(max(x, 0), 1); return x * x * (3 - 2 * x) }
    static func bell(_ x: Double, _ center: Double, _ width: Double) -> Double { exp(-pow((x - center) / width, 2)) }
    static func decay(_ age: Double, _ time: Double) -> Double { age < 0 ? 0 : exp(-age / time) }
    /// Dhak-dhak
    static func thump(_ x: Double) -> Double { max(bell(x, 0.12, 0.09), 0.65 * bell(x, 0.44, 0.11)) }
    static func noise(_ t: Double) -> Double {
        let i = t.rounded(.down)
        return hash(i) + (hash(i + 1) - hash(i)) * smooth(t - i)
    }
    static func hash(_ n: Double) -> Double { let x = sin(n * 127.1 + 11.7) * 43758.5453; return x - x.rounded(.down) }
}

/// Idle aur typing ke beech khud badalta hai. Hardware ya UI ka kuch nahi jaanta, isliye test ho sakta hai.
struct EffectEngine {
    var idle: IdleEffect
    var typing: TypingEffect
    var speed = 1.0
    /// Idle effect ki apni ghadi, taaki raftaar badalne par light jhatka na khaaye
    private var idleTime = 0.0
    private(set) var isTyping = false
    private var moment = TypingMoment()
    private var count = 0
    private var mix = 0.0 // 0 = idle, 1 = typing
    private var last: Double?

    init(idle: IdleEffect, typing: TypingEffect) {
        self.idle = idle
        self.typing = typing
    }

    /// Ab tak ki typing bhool kar turant idle effect dikhata hai.
    mutating func showIdle() {
        moment.presses = []
        moment.held = false
        mix = 0
    }

    mutating func level(at now: Double, keys: KeyActivity) -> Double {
        let dt = min(max(now - (last ?? now), 0), 0.1)
        idleTime += last.map { max(now - $0, 0) * speed } ?? now
        last = now
        moment.now = now
        for _ in 0..<min(keys.presses, 5) {
            let combo = moment.presses.last.map { now - $0.time < 1.5 ? $0.combo + 1 : 1 } ?? 1
            moment.presses.append(KeyPress(time: now, index: count, combo: combo))
            count += 1
        }
        moment.presses.removeAll { now - $0.time > 8 }
        if moment.presses.count > 60 { moment.presses.removeFirst(moment.presses.count - 60) }
        if keys.releases > 0 {
            moment.held = false
            moment.releasedAt = now
        } else if keys.presses > 0 { moment.held = true }
        if keys.bigKey { moment.bigPressAt = now }
        // Chhodne ka event chhoot jaye to bhi light hamesha ke liye atke nahi
        let holding = typing == .hold && moment.held && moment.sinceLast < 30
        isTyping = holding || moment.sinceLast < typing.holdSeconds
        // Typing turant pakde, idle par dheere laute
        mix = isTyping ? min(1, mix + dt / 0.08) : max(0, mix - dt / 1.0)
        // "How fast you type" wale effects aapki asli raftaar dikhate hain, isliye unhe tez-dheema nahi karte
        let shown = TypingEffect.perKey.contains(typing) ? moment.faster(by: speed) : moment
        return min(max(idle.level(at: idleTime) * (1 - mix) + typing.level(shown) * mix, 0), 1)
    }
}
