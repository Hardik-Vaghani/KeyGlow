import AppKit
import Combine

enum InputSource: Equatable { case touchBar, f5, f6, arrowDown, arrowUp }

/// Window aur menu bar dono isi ek controller ko use karte hain.
@MainActor
final class BacklightController: ObservableObject {

    static let shared = BacklightController(service: AutoBacklightService(), store: .shared)

    @Published private(set) var isAvailable = false
    /// Driver ki aakhri padhi hui raw value. 0 = band.
    @Published private(set) var driverRaw: Int?
    /// "Keep the light on" ne aakhri baar kab check kiya.
    @Published private(set) var lastCheck: Date?
    @Published private(set) var lastWriteFailed = false
    /// Test ke dauraan keyboard ko bheji gayi brightness; warna nil.
    @Published private(set) var testPercent: Int?
    /// Abhi-abhi kis raaste se light badli, UI mein "Works" dikhane ke liye.
    @Published private(set) var recentInput: InputSource?

    let store: SettingsStore
    let effects: EffectRunner
    private var effectSettings: AnyCancellable?
    private let service: KeyboardBacklightServiceProtocol
    private let queue = DispatchQueue(label: "com.keyglow.hardware", qos: .userInitiated)
    private var pending: Int?
    private var writing = false
    private var displaysAsleep = false
    private var watchdog: Timer?
    private var testTask: Task<Void, Never>?
    private var inputTask: Task<Void, Never>?
    private let hold = HoldRepeater()
    /// Lagataar kam-zyada shuru hone se pehle ki brightness
    private var runStart = 0
    private var lastChange = Date.distantPast

    var percent: Int { store.brightnessPercent }

    init(service: KeyboardBacklightServiceProtocol, store: SettingsStore) {
        self.service = service
        self.store = store
        effects = EffectRunner(service: service, queue: queue, idle: store.idleEffect, typing: store.typingEffect,
                               peak: { store.brightnessPercent })
        isAvailable = service.isAvailable
        driverRaw = service.readRaw()
        // Jahan macOS khud light sambhalta hai, wahan pehli baar uski setting nahi badalte.
        if isAvailable, service.systemManaged {
            if !store.hadSavedKeepLightOn { store.keepLightOn = false }
            if !store.hadSavedBrightness, let raw = driverRaw { follow(raw) }
        }
        // $-publisher naya value set hone se pehle aata hai, isliye agle runloop par padhte hain
        effectSettings = store.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] in
            MainActor.assumeIsolated { self?.updateEffects() }
        }
    }

    /// Effects tabhi chalte hain jab light On ho, display jaaga ho aur test na chal raha ho.
    private func updateEffects() {
        effects.choose(idle: store.idleEffect, typing: store.typingEffect, speed: store.effectSpeed)
        let run = store.effectsOn && percent > 0 && !displaysAsleep && testTask == nil
        if run { effects.start() } else if effects.isRunning {
            effects.stop()
            if testTask == nil, !displaysAsleep { reapply() }
        }
    }

    /// macOS ne jo brightness rakhi hai, use bina kuch bheje app mein dikhata hai.
    private func follow(_ raw: Int) {
        let range = service.range
        let value = BrightnessFormatter.rawToPercent(raw, minRaw: range.lowerBound, maxRaw: range.upperBound)
        if store.brightnessPercent != value { store.brightnessPercent = value }
        if value > 0, store.lastOnPercent != value { store.lastOnPercent = value }
    }

    /// Mac ke apne light buttons. macOS khud badalta ho to KeyGlow sirf nayi value padhta hai.
    func handleSystemButton(_ key: BrightnessKey) {
        guard service.systemManaged, !effects.isRunning else { return handle(key, from: .touchBar) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, let raw = self.service.readRaw() else { return }
                self.driverRaw = raw
                self.follow(raw)
            }
        }
    }

    func setBrightness(_ value: Int) {
        let clamped = min(max(value, 0), 100)
        testTask?.cancel()
        testTask = nil
        testPercent = nil
        let old = percent
        if old != clamped {
            // Button daba kar ya slider kheench kar 0 tak aaye to "On" 1% par nahi, shuru wali brightness par laute
            if abs(old - clamped) >= 10 {
                runStart = clamped > 0 ? clamped : old
            } else if Date().timeIntervalSince(lastChange) > 1 { runStart = old }
            lastChange = Date()
            store.brightnessPercent = clamped
        }
        let lastOn = clamped > 0 ? clamped : old > 0 && runStart > 0 ? runStart : store.lastOnPercent
        if store.lastOnPercent != lastOn { store.lastOnPercent = lastOn }
        updateEffects()
        if !effects.isRunning { send(clamped) }
    }

    func step(_ delta: Int) { setBrightness(percent + delta) }

    func setOn(_ on: Bool) { setBrightness(on ? store.lastOnPercent : 0) }

    /// Light do baar blink karti hai, phir chuni hui brightness wapas. Saved value nahi badalti.
    func runTest() {
        guard testTask == nil else { return }
        let level = percent > 0 ? percent : 100
        effects.stop()
        testTask = Task { [weak self] in
            for value in [0, level, 0, level] {
                self?.testPercent = value
                self?.send(value)
                try? await Task.sleep(nanoseconds: 500_000_000)
                if Task.isCancelled { return }
            }
            guard let self else { return }
            self.testTask = nil
            self.testPercent = nil
            self.reapply()
        }
    }

    func handle(_ key: BrightnessKey, from source: InputSource) {
        recentInput = source
        inputTask?.cancel()
        inputTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 900_000_000)
            if !Task.isCancelled { self?.recentInput = nil }
        }
        switch key {
        case .up: step(1)
        case .down: step(-1)
        case .toggle: setOn(percent == 0)
        }
    }

    /// Key dabi: ek step, phir `releaseKey()` tak lagataar. Mac ke apne buttons ko macOS khud repeat karta hai.
    func pressKey(_ key: BrightnessKey, from source: InputSource) {
        hold.press { [weak self] in
            guard let self else { return false }
            self.handle(key, from: source)
            return key == .up ? self.percent < 100 : key == .down && self.percent > 0
        }
    }

    func releaseKey() { hold.release() }

    /// Poore Mac ke shortcuts. Jo lautata hai wahi screen par dikhta hai.
    @discardableResult
    func run(_ command: KeyCommand) -> HUDMessage {
        switch command {
        case let .nextEffect(slot): return nextEffect(slot)
        case let .speed(steps):
            store.effectSpeed = store.effectSpeed.moved(steps)
            updateEffects()
            return HUDMessage(title: "Effect speed", name: store.effectSpeed.name,
                              detail: !store.effectsOn ? "Light effects are off." : "Speed \(store.effectSpeed.rawValue) of 5")
        case let .level(up):
            let levels = [0, 25, 50, 75, 100]
            setBrightness((up ? levels.first { $0 > percent } : levels.last { $0 < percent }) ?? percent)
            return HUDMessage(title: "Keyboard light", name: percent == 0 ? "Off" : "\(percent)%",
                              detail: percent == 100 ? "Full light" : percent == 0 ? "Press ⌃⌥⌘ → to turn it on." : "4 levels, then off")
        }
    }

    /// Window mein effect chuna: light aur effects band hon to chalu ho jaate hain.
    func choose(idle: IdleEffect) {
        store.idleEffect = idle
        turnEffectsOn()
        effects.showIdle()
    }

    func choose(typing: TypingEffect) {
        store.typingEffect = typing
        turnEffectsOn()
        effects.showTyping()
    }

    private func turnEffectsOn() {
        if percent == 0 { setBrightness(store.lastOnPercent >= 20 ? store.lastOnPercent : 50) }
        if !store.effectsOn { store.effectsOn = true }
        updateEffects()
    }

    /// Agla effect. Effects ya light band ho to pehli baar unhe wahi effect rakh kar chalu karta hai.
    private func nextEffect(_ slot: EffectSlot) -> HUDMessage {
        // Bahut dheemi light par effect dikhta hi nahi
        if percent == 0 { setBrightness(store.lastOnPercent >= 20 ? store.lastOnPercent : 50) }
        if !store.effectsOn {
            store.effectsOn = true
        } else if slot == .idle {
            store.idleEffect = store.idleEffect.next(in: IdleEffect.onMac)
        } else {
            store.typingEffect = store.typingEffect.next(in: TypingEffect.onMac)
        }
        updateEffects()
        if slot == .idle { effects.showIdle() }
        return slot == .idle
            ? HUDMessage(title: slot.title, name: store.idleEffect.name, detail: store.idleEffect.detail)
            : HUDMessage(title: slot.title, name: store.typingEffect.name, detail: store.typingEffect.detail)
    }

    /// Saved brightness dobara bhejta hai.
    func reapply() { setBrightness(percent) }

    /// Login ke baad macOS light band kar deta hai, isliye shuru mein kuch baar dobara bhejte hain.
    func start() {
        for delay in service.systemManaged ? [0.0] : [0.0, 2, 5, 10, 20] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                MainActor.assumeIsolated { self?.reapply() }
            }
        }
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.sessionDidBecomeActiveNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.displaysAsleep = false
                    self.updateEffects()
                    self.effects.reconnect()
                    if self.service.systemManaged { self.check() } else { self.reapply() }
                }
            }
        }
        center.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.displaysAsleep = true
                self?.updateEffects()
            }
        }
        let timer = Timer(timeInterval: 4, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        watchdog = timer
    }

    /// Driver ki value padhta hai. Light poori band mile to hi dobara on karta hai; keyboard ki
    /// keys se kam-zyada ki gayi brightness ko nahi chhedta.
    func check() {
        guard !displaysAsleep, !writing, testTask == nil else { return }
        let service = self.service
        queue.async {
            let available = service.isAvailable
            let raw = service.readRaw()
            DispatchQueue.main.async {
                guard !self.writing, self.testTask == nil else { return }
                self.isAvailable = available
                self.driverRaw = raw
                if self.effects.isRunning {
                    if self.store.keepLightOn, available, raw != nil { self.lastCheck = Date() }
                    if raw == 0 { self.effects.reconnect() }
                    return
                }
                if service.systemManaged, let raw, raw > 0 || !self.store.keepLightOn { self.follow(raw) }
                guard self.store.keepLightOn, available, raw != nil else { return }
                self.lastCheck = Date()
                if raw == 0, self.percent > 0 { self.reapply() }
            }
        }
    }

    private func send(_ value: Int) {
        pending = value
        writeNext()
    }

    /// Slider tezi se chale to beech ki values chhod kar sirf aakhri value bhejta hai.
    private func writeNext() {
        guard !writing, let target = pending else { return }
        pending = nil
        writing = true
        let service = self.service
        queue.async {
            let range = service.range
            let raw = BrightnessFormatter.percentToRaw(target, minRaw: range.lowerBound, maxRaw: range.upperBound)
            let sent = service.writeRaw(raw, fadeMilliseconds: 150)
            let available = sent || service.isAvailable
            let now = service.readRaw()
            DispatchQueue.main.async {
                self.writing = false
                self.isAvailable = available
                self.lastWriteFailed = !sent
                self.driverRaw = now
                self.writeNext()
            }
        }
    }
}
