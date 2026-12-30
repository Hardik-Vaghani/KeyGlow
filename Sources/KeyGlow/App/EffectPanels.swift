import SwiftUI

private let fiveAcross = Array(repeating: GridItem(.flexible(), spacing: 6), count: 5)

/// Effect ka naam dabao: woh asli keyboard aur upar ke preview, dono par turant chalta hai.
private struct EffectGroup<Chips: View>: View {
    let title: String
    let detail: String
    let active: Bool
    @ViewBuilder let chips: Chips

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(title).font(.system(size: 14, weight: .semibold))
                if active { Proof("Now", Theme.good) }
                Spacer(minLength: 8)
                Text(detail).font(.system(size: 12)).foregroundStyle(Theme.secondary).lineLimit(1)
            }
            LazyVGrid(columns: fiveAcross, spacing: 6) { chips }
        }
    }
}

private struct MoreMenu<Items: View>: View {
    let selected: String?
    @ViewBuilder let items: Items

    var body: some View {
        Menu { items } label: { ChipLabel(title: (selected ?? "More") + " ▾", selected: selected != nil) }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
            .accessibilityLabel(selected.map { "More effects, \($0) selected" } ?? "More effects")
    }
}

struct MacEffects: View {
    let controller: BacklightController
    @ObservedObject var effects: EffectRunner
    @ObservedObject var store: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            EffectGroup(title: EffectSlot.idle.title, detail: store.idleEffect.detail, active: effects.mode == .idle) {
                ForEach(IdleEffect.likeKreo) { item in Chip(title: item.name, selected: item == store.idleEffect) { controller.choose(idle: item) } }
                MoreMenu(selected: IdleEffect.more.contains(store.idleEffect) ? store.idleEffect.name : nil) {
                    ForEach(IdleEffect.more) { item in Button(item.name) { controller.choose(idle: item) } }
                }
            }
            EffectGroup(title: EffectSlot.typing.title, detail: store.typingEffect.detail, active: effects.mode == .typing) {
                ForEach(TypingEffect.likeKreo) { item in Chip(title: item.name, selected: item == store.typingEffect) { controller.choose(typing: item) } }
                MoreMenu(selected: TypingEffect.likeKreo.contains(store.typingEffect) ? nil : store.typingEffect.name) {
                    Section("Every key press") { ForEach(TypingEffect.perKey.dropFirst(3)) { item in Button(item.name) { controller.choose(typing: item) } } }
                    Section("How fast you type") { ForEach(TypingEffect.bySpeed) { item in Button(item.name) { controller.choose(typing: item) } } }
                }
            }
            Text("This keyboard has one white light, so all its keys glow together.")
                .font(.system(size: 12)).foregroundStyle(Theme.faint)
        }
    }
}

struct KreoEffects: View {
    @ObservedObject var kreo: KreoRunner
    @ObservedObject var store: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            EffectGroup(title: EffectSlot.idle.title, detail: store.kreoLook.idle.detail, active: kreo.state == .idle) {
                ForEach(KreoIdle.allCases) { item in Chip(title: item.rawValue, selected: item == store.kreoLook.idle) { kreo.choose(idle: item) } }
            }
            EffectGroup(title: "While you type on the Kreo", detail: store.kreoLook.typing.detail, active: kreo.state == .typing) {
                ForEach(KreoTyping.allCases) { item in Chip(title: item.rawValue, selected: item == store.kreoLook.typing) { kreo.choose(typing: item) } }
            }
            status
        }
    }

    @ViewBuilder private var status: some View {
        switch kreo.state {
        case .idle, .typing: Proof("Running on your Kreo", Theme.good)
        case .starting: Proof("Starting", Theme.faint)
        case .failed: Proof("The Kreo is not answering. Trying again", Theme.warning)
        case .off: Proof("Preview only. Turn Effects on to run it on your Kreo", Theme.faint)
        case .needsPermission:
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Proof("Preview only. macOS must allow KeyGlow first", Theme.warning)
                    Text("Turn KeyGlow on under Input Monitoring, then quit and open KeyGlow. Key presses only place the light and are never saved.")
                        .font(.system(size: 12)).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Button { kreo.openPermissionSettings() } label: {
                    Text("Open settings").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.onAccent)
                        .padding(.horizontal, 14).frame(height: 34).background(Theme.accent, in: RoundedRectangle(cornerRadius: 9))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct SpeedPicker: View {
    @Binding var speed: EffectSpeed

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Speed").font(.system(size: 14, weight: .semibold))
                Spacer()
                Text(speed.name).font(.system(size: 12)).foregroundStyle(Theme.secondary)
            }
            HStack(spacing: 6) {
                ForEach(EffectSpeed.allCases) { item in
                    Chip(title: "\(item.rawValue)", selected: item == speed) { speed = item }.accessibilityLabel(item.name)
                }
            }
        }
    }
}

extension KreoColor {
    var swatch: AnyShapeStyle {
        guard let rgb else {
            return AnyShapeStyle(AngularGradient(colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red], center: .center))
        }
        return AnyShapeStyle(Color(red: rgb.0, green: rgb.1, blue: rgb.2))
    }
}

/// Dabane par "Works" dikhta hai, taaki shortcut yahin aazmaya ja sake.
struct ShortcutList: View {
    @ObservedObject var controller: BacklightController
    let kreoConnected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Work in any app").font(.system(size: 14, weight: .semibold))
            row("⌥ F5   ⌥ F6", "Dimmer, brighter by 1%", [.f5, .f6])
            row("⌃⌥⌘ ↓   ↑", "Dimmer, brighter by 1%", [.arrowDown, .arrowUp])
            row("⌃⌥⌘ ←   →", "Dimmer, brighter by 25%")
            row("⌃⌥⌘ I", "Next effect, not typing")
            row("⌃⌥⌘ T", "Next effect, while typing")
            row("⌃⌥⌘ −   =", "Slower, faster")
            if TouchBarHardware.isPresent { row("Touch Bar", "Keyboard icon, or the Mac's light buttons", [.touchBar]) }
            if kreoConnected {
                Theme.line.frame(height: 1)
                Text("For the Kreo, hold ⇧ too: ⌃⌥⌘⇧ with ← → I T − =").font(.system(size: 12)).foregroundStyle(Theme.secondary)
            }
        }
        .padding(18).frame(width: 400)
        .foregroundStyle(Theme.text).background(Theme.card).preferredColorScheme(.dark)
    }

    private func row(_ keys: String, _ action: String, _ sources: [InputSource] = []) -> some View {
        HStack {
            Text(keys).font(.system(size: 13, weight: .semibold)).frame(width: 110, alignment: .leading)
            Text(action).font(.system(size: 13)).foregroundStyle(Theme.secondary)
            Spacer()
            if let source = controller.recentInput, sources.contains(source) { Proof("Works", Theme.good) }
        }
    }
}
