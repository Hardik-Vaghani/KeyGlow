import AppKit
import SwiftUI

@MainActor
final class MenuBarController: NSObject {

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let popover = NSPopover()

    init(controller: BacklightController, openWindow: @escaping () -> Void) {
        super.init()
        let popover = self.popover
        let host = NSHostingController(rootView: MenuView(controller: controller, store: controller.store, openWindow: {
            popover.performClose(nil)
            openWindow()
        }, quit: { NSApp.terminate(nil) }))
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
        popover.behavior = .transient
        popover.appearance = NSAppearance(named: .darkAqua)
        statusItem.button?.image = NSImage(systemSymbolName: "keyboard.fill", accessibilityDescription: "KeyGlow")
        statusItem.button?.target = self
        statusItem.button?.action = #selector(toggle)
    }

    @objc private func toggle() {
        guard let button = statusItem.button else { return }
        if popover.isShown { return popover.performClose(nil) }
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }
}
