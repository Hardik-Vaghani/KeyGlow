import AppKit
import SwiftUI

struct HUDMessage: Equatable {
    let title: String
    let name: String
    let detail: String
}

/// Shortcut se jo badla uska naam screen par thodi der dikhata hai. Kisi app ka focus nahi leta.
@MainActor
final class EffectHUD {
    private var panel: NSPanel?
    private var hide: DispatchWorkItem?

    func show(_ message: HUDMessage) {
        let host = NSHostingView(rootView: EffectHUDView(message: message))
        host.frame.size = host.fittingSize
        let panel = self.panel ?? makePanel()
        self.panel = panel
        panel.contentView = host
        if let area = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame {
            panel.setFrame(NSRect(x: area.midX - host.frame.width / 2, y: area.minY + 80,
                                  width: host.frame.width, height: host.frame.height), display: true)
        }
        panel.orderFrontRegardless()
        hide?.cancel()
        let work = DispatchWorkItem { [weak panel] in panel?.orderOut(nil) }
        hide = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8, execute: work)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        return panel
    }
}

struct EffectHUDView: View {
    let message: HUDMessage

    var body: some View {
        VStack(spacing: 4) {
            Text(message.title).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.secondary)
            Text(message.name).font(.system(size: 22, weight: .semibold)).foregroundStyle(Theme.text)
            Text(message.detail).font(.system(size: 13)).foregroundStyle(Theme.secondary)
        }
        .padding(.horizontal, 24).padding(.vertical, 16)
        .frame(minWidth: 300)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
        .fixedSize()
    }
}
