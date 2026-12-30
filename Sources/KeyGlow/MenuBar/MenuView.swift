import SwiftUI

struct MenuView: View {
    @ObservedObject var controller: BacklightController
    @ObservedObject var store: SettingsStore
    let openWindow: () -> Void
    let quit: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Keyboard light").font(.system(size: 15, weight: .semibold))
                        Text(status).font(.system(size: 13)).foregroundStyle(Theme.secondary)
                    }
                    Spacer()
                    Toggle("Keyboard light", isOn: Binding(get: { store.brightnessPercent > 0 }, set: { controller.setOn($0) }))
                        .toggleStyle(WordToggleStyle())
                }
                BrightnessBar(percent: store.brightnessPercent, height: 48) { controller.setBrightness($0) }
                HStack(spacing: 8) {
                    ForEach([25, 50, 75, 100], id: \.self) { value in
                        PresetButton(value: value, selected: value == store.brightnessPercent) { controller.setBrightness(value) }
                    }
                }
            }
            .padding(16)
            .disabled(!controller.isAvailable)
            Theme.line.frame(height: 1)
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Keep the light on").font(.system(size: 14, weight: .semibold))
                    Text(store.keepLightOn ? "Turns it back on if macOS turns it off." : "Stays off if macOS turns it off.")
                        .font(.system(size: 12)).foregroundStyle(Theme.secondary)
                }
                Spacer()
                Toggle("Keep the light on", isOn: $store.keepLightOn).toggleStyle(WordToggleStyle())
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            Theme.line.frame(height: 1)
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Light effects").font(.system(size: 14, weight: .semibold))
                    Text("\(store.idleEffect.name), then \(store.typingEffect.name) when you type.")
                        .font(.system(size: 12)).foregroundStyle(Theme.secondary)
                }
                Spacer()
                Toggle("Light effects", isOn: $store.effectsOn).toggleStyle(WordToggleStyle())
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            Theme.line.frame(height: 1)
            VStack(spacing: 0) {
                row("Open KeyGlow", action: openWindow)
                row("Quit KeyGlow", shortcut: "⌘Q", action: quit)
            }
            .padding(6)
        }
        .frame(width: 336)
        .foregroundStyle(Theme.text)
        .background(Theme.window)
        .preferredColorScheme(.dark)
    }

    private var status: String {
        if !controller.isAvailable { return "Keyboard backlight not found" }
        return store.brightnessPercent > 0 ? "On at \(store.brightnessPercent)%" : "Off. Turn on to go back to \(store.lastOnPercent)%."
    }

    private func row(_ title: String, shortcut: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer()
                if let shortcut { Text(shortcut).foregroundStyle(Theme.faint) }
            }
            .font(.system(size: 14)).padding(.horizontal, 10).frame(height: 36).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
