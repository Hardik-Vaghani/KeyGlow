import Foundation

/// Button dabate hi ek step, aur dabaye rakhne par chhodne tak lagataar steps.
@MainActor
final class HoldRepeater {
    private var timer: Timer?
    private let delay: TimeInterval
    private let interval: TimeInterval

    init(delay: TimeInterval = 0.4, interval: TimeInterval = 0.05) {
        self.delay = delay
        self.interval = interval
    }

    /// `action` false lautaye (0 ya 100 par pahunch gaye) to repeat ruk jaata hai.
    func press(_ action: @escaping @MainActor () -> Bool) {
        release()
        guard action() else { return }
        let timer = Timer(fire: Date() + delay, interval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { if !action() { self?.release() } }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func release() {
        timer?.invalidate()
        timer = nil
    }
}
