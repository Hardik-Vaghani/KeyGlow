import SwiftUI

/// Upar keyboard, neeche usi keyboard ke controls. Kreo lagi ho to upar se keyboard badalta hai.
struct ContentView: View {
    @ObservedObject var controller: BacklightController
    @ObservedObject var store: SettingsStore
    @ObservedObject var kreo: KreoRunner
    @State var showKreo = false
    @State private var showShortcuts = false
    @State private var loginMessage: String?
    @State private var loginRegistered = false

    private var onKreo: Bool { kreo.isConnected && (showKreo || !controller.isAvailable) }

    var body: some View {
        Group {
            if controller.isAvailable || kreo.isConnected { main } else { notFound }
        }
        .foregroundStyle(Theme.text)
        .background(Theme.window)
        .preferredColorScheme(.dark)
        .onAppear(perform: refreshLogin)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refreshLogin() }
    }

    private var main: some View {
        VStack(spacing: 14) {
            header
            Group {
                if onKreo { KreoPreview(frame: kreo.previewFrame) } else {
                    LivePreview(level: controller.effects.preview, percent: controller.testPercent ?? store.brightnessPercent)
                }
            }
            .frame(width: 816, height: 284)
            .background(Color(hex: 0x07080A), in: RoundedRectangle(cornerRadius: 16))
            HStack(alignment: .top, spacing: 14) {
                (onKreo ? AnyView(KreoEffects(kreo: kreo, store: store)) : AnyView(MacEffects(controller: controller, effects: controller.effects, store: store)))
                    .card().frame(width: 516)
                (onKreo ? AnyView(kreoLight) : AnyView(macLight)).card().frame(width: 286)
            }
            .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top, spacing: 14) {
                optionCard("Keep the light on", isOn: $store.keepLightOn, about: "This Mac's keyboard only") {
                    TimelineView(.periodic(from: .now, by: 1)) { context in keepProof(now: context.date) }
                }
                optionCard("Open at login", isOn: $store.launchAtLogin, about: "Brings your light back after you sign in") { loginProof }
                    .onChange(of: store.launchAtLogin) { _, on in
                        loginMessage = LoginItem.apply(enabled: on)
                        loginRegistered = LoginItem.isRegistered
                    }
            }
        }
        .frame(width: 816)
        .padding(EdgeInsets(top: 6, leading: 24, bottom: 22, trailing: 24))
    }

    private var header: some View {
        HStack(spacing: 12) {
            if kreo.isConnected, controller.isAvailable {
                HStack(spacing: 4) {
                    tab("This Mac", kreo: false)
                    tab("Kreo Hive 98", kreo: true)
                }
                .padding(4).background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
            } else {
                Text(onKreo ? "Kreo Hive 98" : "This Mac's keyboard").font(.system(size: 17, weight: .semibold))
            }
            Spacer()
            Button { showShortcuts.toggle() } label: {
                Label("Shortcuts", systemImage: "command").font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 14).frame(height: 36).background(Theme.card, in: RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showShortcuts, arrowEdge: .bottom) { ShortcutList(controller: controller, kreoConnected: kreo.isConnected) }
            Text("Effects").font(.system(size: 14, weight: .semibold))
            Toggle("Effects", isOn: onKreo ? Binding(get: { store.kreoOn }, set: { kreo.setOn($0) }) : $store.effectsOn)
                .toggleStyle(WordToggleStyle())
        }
    }

    private func tab(_ title: String, kreo: Bool) -> some View {
        let selected = onKreo == kreo
        return Button { showKreo = kreo } label: {
            Text(title).font(.system(size: 14, weight: .semibold))
                .foregroundStyle(selected ? Theme.onAccent : Theme.secondary)
                .padding(.horizontal, 18).frame(height: 34)
                .background(selected ? Theme.accent : .clear, in: RoundedRectangle(cornerRadius: 9))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - Light

    private var macLight: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Brightness").font(.system(size: 14, weight: .semibold))
                Spacer()
                Text(store.brightnessPercent == 0 ? "Off" : "\(store.brightnessPercent)%").font(.system(size: 24, weight: .semibold)).monospacedDigit()
            }
            BrightnessBar(percent: store.brightnessPercent, height: 48) { controller.setBrightness($0) }
            HStack(spacing: 6) {
                ForEach(KreoLook.levels, id: \.self) { value in
                    Chip(title: value == 0 ? "Off" : "\(value)", selected: value == store.brightnessPercent) { controller.setBrightness(value) }
                }
            }
            SpeedPicker(speed: $store.effectSpeed)
            Spacer(minLength: 0)
            HStack {
                caption(status)
                Spacer(minLength: 8)
                Button { controller.runTest() } label: {
                    Text(controller.testPercent == nil ? "Test light" : "Blinking").font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 14).frame(height: 34).background(Theme.raised, in: RoundedRectangle(cornerRadius: 9))
                }
                .buttonStyle(.plain)
                .help("Blinks the keyboard twice")
            }
        }
    }

    private var kreoLight: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Brightness").font(.system(size: 14, weight: .semibold))
                Spacer()
                Text(store.kreoLook.brightness == 0 ? "Off" : "\(store.kreoLook.brightness)%").font(.system(size: 24, weight: .semibold)).monospacedDigit()
            }
            HStack(spacing: 6) {
                ForEach(KreoLook.levels, id: \.self) { value in
                    Chip(title: value == 0 ? "Off" : "\(value)", selected: value == store.kreoLook.brightness) { store.kreoLook.brightness = value }
                }
            }
            SpeedPicker(speed: $store.kreoLook.speed)
            HStack {
                Text("Color").font(.system(size: 14, weight: .semibold))
                Spacer()
                caption(store.kreoLook.color.rawValue)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
                ForEach(KreoColor.allCases) { color in
                    let selected = color == store.kreoLook.color
                    Button { store.kreoLook.color = color } label: {
                        Circle().fill(color.swatch).frame(width: 30, height: 30)
                            .padding(4).overlay { Circle().strokeBorder(selected ? Theme.text : .clear, lineWidth: 2) }
                    }
                    .buttonStyle(.plain).help(color.rawValue)
                    .accessibilityLabel(color.rawValue).accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            Spacer(minLength: 0)
        }
    }

    /// Driver ki asli value se, sirf slider se nahi.
    private var status: String {
        if controller.testPercent != nil { return "Testing the light" }
        if controller.lastWriteFailed { return "The keyboard did not accept the change" }
        if store.brightnessPercent == 0 { return "Light is off" }
        if store.effectsOn { return "Effects go up to \(store.brightnessPercent)%" }
        return controller.driverRaw == 0 ? "macOS turned the light off" : "Light is on"
    }

    // MARK: - Settings

    private func optionCard(_ title: String, isOn: Binding<Bool>, about: String, @ViewBuilder proof: () -> some View) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 14, weight: .semibold))
                caption(about)
                proof()
            }
            Spacer()
            Toggle(title, isOn: isOn).toggleStyle(WordToggleStyle())
        }
        .card()
    }

    private func keepProof(now: Date) -> some View {
        if !store.keepLightOn { return Proof("Not checking", Theme.faint) }
        if store.brightnessPercent == 0 { return Proof("Waiting: you turned the light off", Theme.faint) }
        guard let last = controller.lastCheck else { return Proof("Starting the first check", Theme.faint) }
        let seconds = max(0, Int(now.timeIntervalSince(last)))
        if seconds > 15 { return Proof("Not working: no check for \(seconds) seconds", Theme.warning) }
        return Proof(seconds == 0 ? "Working: checked just now" : "Working: last check \(seconds) second\(seconds == 1 ? "" : "s") ago", Theme.good)
    }

    private var loginProof: some View {
        if !store.launchAtLogin { return Proof("Will not start by itself", Theme.faint) }
        if let loginMessage { return Proof(loginMessage, Theme.warning) }
        return loginRegistered ? Proof("Ready for your next sign-in", Theme.good) : Proof("Not set up in macOS yet", Theme.warning)
    }

    private func refreshLogin() {
        loginMessage = LoginItem.apply(enabled: store.launchAtLogin)
        loginRegistered = LoginItem.isRegistered
    }

    // MARK: - Light nahi mili

    private var notFound: some View {
        VStack(alignment: .leading, spacing: 12) {
            KeyboardPreview(percent: 0, unit: 26).background(Color(hex: 0x07080A), in: RoundedRectangle(cornerRadius: 12))
            Label {
                Text("Keyboard backlight not found").font(.system(size: 17, weight: .semibold))
            } icon: {
                Image(systemName: "exclamationmark.triangle").foregroundStyle(Theme.warning)
            }
            Text("KeyGlow can't reach the light in this Mac's built-in keyboard. The only external keyboard it supports is the Kreo Hive 98.")
                .font(.system(size: 14)).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
            Button { controller.reapply() } label: {
                Text("Check again").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, 20).frame(height: 44).background(Theme.accent, in: RoundedRectangle(cornerRadius: 9))
            }
            .buttonStyle(.plain).padding(.top, 8)
        }
        .frame(width: 397)
        .padding(EdgeInsets(top: 4, leading: 24, bottom: 24, trailing: 24))
    }

    private func caption(_ text: String) -> some View {
        Text(text).font(.system(size: 12)).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
    }
}

struct Proof: View {
    let text: String
    let color: Color
    init(_ text: String, _ color: Color) { self.text = text; self.color = color }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(text).font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(color)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension View {
    func card() -> some View {
        padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
    }
}
