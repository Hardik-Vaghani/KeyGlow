import AppKit
import Combine

/// Window ke keyboard preview ke liye, 0...100. Window chhupi ho to nil.
@MainActor
final class PreviewLevel: ObservableObject {
    @Published fileprivate(set) var percent: Int?
}

/// Engine ko 30 baar per second chalata hai aur keyboard ko brightness bhejta hai.
@MainActor
final class EffectRunner: ObservableObject {
    enum Mode { case stopped, idle, typing }

    @Published private(set) var mode = Mode.stopped
    /// Alag object, taaki har frame par sirf keyboard ki tasveer bane, poora card nahi.
    let preview = PreviewLevel()

    private let service: KeyboardBacklightServiceProtocol
    private let queue: DispatchQueue
    private let peak: () -> Int
    private var counter = KeyPressCounter()
    private var engine: EffectEngine
    private var timer: Timer?
    private var range = 32...512
    private var writer: BacklightWriter?
    private var opening = false
    private var busy = false
    private var lastRaw: Int?
    private var frame = 0
    /// Shortcut ki apni key ko typing na ginein
    private var ignoreKeysUntil = 0.0
    private var demoKey = false
    /// Purane (band kiye gaye) run ka write naye state ko na chhede.
    private var generation = 0

    init(service: KeyboardBacklightServiceProtocol, queue: DispatchQueue, idle: IdleEffect, typing: TypingEffect,
         peak: @escaping () -> Int) {
        self.service = service
        self.queue = queue
        self.peak = peak
        engine = EffectEngine(idle: idle, typing: typing)
    }

    var isRunning: Bool { timer != nil }

    func choose(idle: IdleEffect, typing: TypingEffect, speed: EffectSpeed) {
        engine.speed = speed.factor
        engine.idle = idle
        engine.typing = typing
    }

    /// Naya idle effect chunte hi dikhe, typing khatm hone ka intezaar na ho.
    func showIdle() {
        engine.showIdle()
        ignoreKeysUntil = ProcessInfo.processInfo.systemUptime + 0.3
    }

    /// Naya typing effect chunte hi dikhe, jaise ek key dabi.
    func showTyping() { demoKey = true }

    func start() {
        guard timer == nil else { return }
        counter = KeyPressCounter() // band rehte waqt ki keys na ginein
        NSLog("KeyGlow: effects started, key press counter %u", KeyPressCounter.total())
        mode = .idle
        let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        guard timer != nil else { return }
        timer?.invalidate()
        timer = nil
        generation += 1
        writer = nil
        opening = false
        busy = false
        lastRaw = nil
        mode = .stopped
        preview.percent = nil
    }

    /// Agli baar device naye sire se kholta hai aur light ko phir On bolta hai (sleep/wake ya macOS ke band karne par).
    func reconnect() {
        writer = nil
        lastRaw = nil
    }

    private func tick() {
        let time = ProcessInfo.processInfo.systemUptime
        var keys = counter.read(bigKeys: engine.typing == .bigKeys)
        if demoKey { keys.presses += 1; keys.releases += 1; keys.bigKey = true; demoKey = false }
        let level = engine.level(at: time, keys: time < ignoreKeysUntil ? KeyActivity() : keys)
        let now: Mode = engine.isTyping ? .typing : .idle
        if mode != now { mode = now }
        let percent = level * Double(peak())
        frame += 1
        if frame % 2 == 0 { updatePreview(Int(percent.rounded())) }
        guard !busy else { return }
        guard let writer else { return open() }
        // Off nahi bhejte, warna dheemi light par jhatka lagta hai; sabse kam On level tak jaate hain.
        let raw = range.lowerBound + Int((percent / 100 * Double(range.upperBound - range.lowerBound)).rounded())
        guard raw != lastRaw else { return }
        lastRaw = raw
        busy = true
        let run = generation
        queue.async {
            let ok = writer.write(raw, fadeMilliseconds: 40)
            DispatchQueue.main.async {
                guard run == self.generation else { return }
                self.busy = false
                if !ok { self.reconnect() }
            }
        }
    }

    private func open() {
        guard !opening else { return }
        opening = true
        let run = generation
        let service = self.service
        queue.async {
            let range = service.range
            let writer = service.makeWriter()
            // Device na mile to har frame par nahi, ek second baad phir koshish
            DispatchQueue.main.asyncAfter(deadline: .now() + (writer == nil ? 1 : 0)) {
                guard run == self.generation else { return }
                self.opening = false
                self.range = range
                self.writer = writer
            }
        }
    }

    private func updatePreview(_ percent: Int) {
        let visible = NSApp?.windows.contains { $0.isVisible && $0.styleMask.contains(.titled) && $0.occlusionState.contains(.visible) } ?? false
        let value = visible ? percent : nil
        if preview.percent != value { preview.percent = value }
    }
}
