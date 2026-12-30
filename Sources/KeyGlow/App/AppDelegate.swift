import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    private var menuBar: MenuBarController?
    private var touchBar: TouchBarController?
    private var keyMonitor: BrightnessKeyMonitor?
    private var window: NSWindow?
    private let effectHUD = EffectHUD()
    private var awake: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMainMenu()
        // Iske bina macOS peeche chalti KeyGlow ko sula deta hai (App Nap) aur asli light 3-4 second ruk jaati hai.
        // Mac khud so sakta hai.
        awake = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep,
                                                      reason: "Keyboard light effects run while other apps are in front")
        BacklightController.shared.start()
        menuBar = MenuBarController(controller: .shared) { [weak self] in self?.showMainWindow() }
        if TouchBarHardware.isPresent { touchBar = TouchBarController(controller: .shared) }
        keyMonitor = BrightnessKeyMonitor { BacklightController.shared.handleSystemButton($0) }
        HotKeys.register(press: { BacklightController.shared.pressKey($0, from: $1) },
                         release: { BacklightController.shared.releaseKey() },
                         command: { [weak self] command, kreo in
                             self?.effectHUD.show(kreo ? KreoRunner.shared.run(command) : BacklightController.shared.run(command))
                         })
        KreoRunner.shared.start()
        _ = LoginItem.apply(enabled: SettingsStore.shared.launchAtLogin)
        // Login par chupchaap menu bar mein chalta hai; khud kholne par window dikhti hai.
        if !launchedAtLogin { showMainWindow() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showMainWindow()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) { KreoRunner.shared.quit() }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    private var launchedAtLogin: Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent else { return false }
        return event.eventID == kAEOpenApplication
            && event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }

    private func makeMainMenu() -> NSMenu {
        let menu = NSMenu()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        appMenu.addItem(withTitle: "Quit KeyGlow", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(withTitle: "KeyGlow", action: nil, keyEquivalent: "").submenu = appMenu
        return menu
    }

    func showMainWindow() {
        if window == nil {
            let host = NSHostingController(rootView: ContentView(controller: .shared, store: .shared, kreo: .shared))
            host.sizingOptions = .preferredContentSize
            let w = NSWindow(contentViewController: host)
            w.styleMask = [.titled, .closable, .miniaturizable]
            w.isReleasedWhenClosed = false
            w.title = "KeyGlow"
            w.appearance = NSAppearance(named: .darkAqua)
            w.titlebarAppearsTransparent = true
            w.backgroundColor = NSColor(Theme.window)
            w.center()
            window = w
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
