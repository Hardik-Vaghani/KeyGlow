import AppKit
import Combine
import IOKit.hid

/// Kreo lagi hai ya nahi dekhta hai, aur chuna hua look us par chalata hai.
@MainActor
final class KreoRunner: ObservableObject {
    enum State { case off, needsPermission, failed, starting, idle, typing }

    static let shared = KreoRunner(store: .shared)

    @Published private(set) var isConnected = false
    @Published private(set) var state = State.off

    private let store: SettingsStore
    private let find: () -> Bool
    private let allowed: () -> Bool
    private var stream: KreoStream?
    private var timer: Timer?
    private var settings: AnyCancellable?
    private var displaysAsleep = false
    /// Jab KeyGlow Kreo ko nahi chala raha, tab bhi preview chuna hua effect dikhaye
    private var sample = KreoEngine()
    private var asked = false
    private let ask: () -> Void

    init(store: SettingsStore, find: @escaping () -> Bool = { !KreoStream.devices().isEmpty },
         allowed: @escaping () -> Bool = { IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted },
         ask: @escaping () -> Void = { IOHIDRequestAccess(kIOHIDRequestTypeListenEvent) }) {
        self.ask = ask
        self.store = store
        self.find = find
        self.allowed = allowed
    }

    func start() {
        // @Published badalne se pehle batata hai, isliye agle chakkar mein padhte hain
        settings = store.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        let center = NSWorkspace.shared.notificationCenter
        for (name, asleep) in [(NSWorkspace.screensDidSleepNotification, true), (NSWorkspace.screensDidWakeNotification, false),
                               (NSWorkspace.didWakeNotification, false)] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.displaysAsleep = asleep
                    self?.refresh()
                }
            }
        }
        // Lagana-nikalna, permission milna, aur ruk jaane par dobara chalana
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.look() }
        }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        look()
    }

    private func look() {
        let found = find()
        if isConnected != found { isConnected = found }
        refresh()
    }

    func refresh() {
        guard store.kreoOn, isConnected, !displaysAsleep else {
            stream?.stop()
            stream = nil
            return set(.off)
        }
        if let stream { return stream.update(store.kreoLook) }
        guard allowed() else {
            set(.needsPermission)
            // Nayi build ke baad purani permission nahi chalti, isliye har baar khulne par ek baar poochte hain
            if !asked { asked = true; ask() }
            return
        }
        let stream = KreoStream(look: store.kreoLook) { [weak self] typing in
            DispatchQueue.main.async { self?.set(typing ? .typing : .idle) }
        } onEnd: { [weak self] worked in
            DispatchQueue.main.async { self?.ended(worked: worked) }
        }
        self.stream = stream
        if state != .failed { set(.starting) }
        stream.start { [weak self] in
            DispatchQueue.main.async { self?.set(.idle) }
        }
    }

    private func set(_ new: State) {
        if new != .off, new != .needsPermission, new != .starting, stream == nil { return } // purani stream ka der se aaya jawab
        if state != new {
            NSLog("KeyGlow: Kreo %@", String(describing: new))
            state = new
        }
    }

    /// Khud band ki thi to `stream` pehle hi nil hai. Warna timer 2 second mein phir koshish karega.
    private func ended(worked: Bool) {
        guard stream?.isFinished == true else { return }
        NSLog("KeyGlow: Kreo stream ended, had worked %d", worked ? 1 : 0)
        state = .failed
        stream = nil
    }

    /// Switch On karte hi, taaki macOS ka sawaal tabhi aaye jab uski wajah saamne ho.
    func setOn(_ on: Bool) {
        store.kreoOn = on
        if on { asked = false }
        refresh()
    }

    func choose(idle: KreoIdle) {
        store.kreoLook.idle = idle
        if !store.kreoOn { setOn(true) }
        sample.showIdle()
        refresh()
        stream?.update(store.kreoLook, showIdle: true)
    }

    func choose(typing: KreoTyping) {
        store.kreoLook.typing = typing
        if !store.kreoOn { setOn(true) }
        sample.look = store.kreoLook
        sample.pressDemoKey(at: ProcessInfo.processInfo.systemUptime)
        refresh()
        stream?.update(store.kreoLook, demoKey: true)
    }

    /// Kreo par chal raha ho to wahi asli rang, warna chune hue effect ka namoona.
    func previewFrame() -> [UInt8] {
        if state == .idle || state == .typing, let frame = stream?.latestFrame, !frame.isEmpty { return frame }
        sample.look = store.kreoLook
        return sample.frame(at: ProcessInfo.processInfo.systemUptime)
    }

    func openPermissionSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
    }

    /// App band hone se pehle keyboard ko uski apni light par lautana.
    func quit() {
        timer?.invalidate()
        stream?.stop(wait: true)
        stream = nil
    }

    func run(_ command: KeyCommand) -> HUDMessage {
        guard isConnected else {
            return HUDMessage(title: "Kreo Hive 98", name: "Not connected", detail: "Plug it in with its cable.")
        }
        // Pehli baar sirf chalu karta hai, wahi effect rakh kar
        let wasOn = store.kreoOn
        if !wasOn { setOn(true) }
        guard allowed() else {
            return HUDMessage(title: "Kreo Hive 98", name: "Needs permission", detail: "Open KeyGlow to see how to allow it.")
        }
        var message: HUDMessage
        switch command {
        case .nextEffect(.idle):
            if wasOn { store.kreoLook.idle = store.kreoLook.idle.next }
            message = HUDMessage(title: "Kreo, not typing", name: store.kreoLook.idle.rawValue, detail: store.kreoLook.idle.detail)
        case .nextEffect(.typing):
            if wasOn { store.kreoLook.typing = store.kreoLook.typing.next }
            message = HUDMessage(title: "Kreo, while you type", name: store.kreoLook.typing.rawValue, detail: store.kreoLook.typing.detail)
        case let .speed(steps):
            store.kreoLook.speed = store.kreoLook.speed.moved(steps)
            message = HUDMessage(title: "Kreo effect speed", name: store.kreoLook.speed.name, detail: "Speed \(store.kreoLook.speed.rawValue) of 5")
        case let .level(up):
            store.kreoLook.brightness = min(max(store.kreoLook.brightness + (up ? 25 : -25), 0), 100)
            let level = store.kreoLook.brightness
            message = HUDMessage(title: "Kreo light", name: level == 0 ? "Off" : "\(level)%", detail: level == 100 ? "Full light" : "4 levels, then off")
        }
        refresh()
        if case .nextEffect(.idle) = command { stream?.update(store.kreoLook, showIdle: true) }
        return message
    }
}
