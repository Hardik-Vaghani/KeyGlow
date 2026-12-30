import AppKit

@main
enum KeyGlowApp {
    @MainActor static func main() {
        guard isOnlyCopy() else {
            // Do copies saath chalein to har button do baar kaam karega.
            NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
                .first { $0.processIdentifier != getpid() }?.activate()
            return
        }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { app.run() }
    }

    /// Lock app band hote hi macOS khud chhod deta hai.
    private static func isOnlyCopy() -> Bool {
        let path = NSTemporaryDirectory() + "com.hardik.KeyGlow.lock"
        let file = open(path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        return file < 0 || flock(file, LOCK_EX | LOCK_NB) == 0
    }
}
