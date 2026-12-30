import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

enum Theme {
    static let window = Color(hex: 0x0F1115), card = Color(hex: 0x181B21), line = Color(hex: 0x2A2F38), raised = Color(hex: 0x262B34)
    static let accent = Color(hex: 0xFFC857), onAccent = Color(hex: 0x1C1402)
    static let text = Color(hex: 0xF2F4F7), secondary = Color(hex: 0xB4BBC6), faint = Color(hex: 0x98A1AE)
    static let track = Color(hex: 0x262B34), good = Color(hex: 0x7FD6A4), warning = Color(hex: 0xFF9F6B)
}

/// Mota brightness bar: kahin bhi click ya drag karo. Tab ke baad arrow keys bhi chalti hain.
struct BrightnessBar: View {
    let percent: Int
    var height: CGFloat = 60
    let onChange: (Int) -> Void
    private let grip: CGFloat = 28
    @FocusState private var focused: Bool
    /// Outline sirf keyboard (Tab / arrow keys) se chalane par; mouse se ya window khulte hi nahi.
    @State private var showOutline = false

    var body: some View {
        GeometryReader { geo in
            let usable = max(geo.size.width - grip, 1)
            ZStack(alignment: .leading) {
                Theme.track
                if percent > 0 {
                    RoundedRectangle(cornerRadius: 14).fill(Theme.accent)
                        .overlay(alignment: .trailing) {
                            Capsule().fill(Theme.onAccent).frame(width: 4, height: height / 2).padding(.trailing, 10)
                        }
                        .frame(width: grip + usable * CGFloat(percent) / 100)
                }
                Image(systemName: "sun.max").font(.system(size: 18, weight: .medium))
                    .foregroundStyle(percent > 12 ? Theme.onAccent : Color(hex: 0xDBE4EE))
                    .padding(.leading, 16)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                showOutline = false
                onChange(min(max(Int(((drag.location.x - grip / 2) / usable * 100).rounded()), 0), 100))
            })
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .focusable()
        .focused($focused)
        .focusEffectDisabled() // macOS ki chaukor outline gol bar par theek nahi baithti
        .overlay {
            if focused, showOutline {
                RoundedRectangle(cornerRadius: 18).strokeBorder(.white, lineWidth: 2).padding(-4)
            }
        }
        .onChange(of: focused) { _, now in showOutline = now && NSApp.currentEvent?.type == .keyDown }
        .onMoveCommand { direction in
            showOutline = true
            switch direction {
            case .left, .down: onChange(percent - 1)
            case .right, .up: onChange(percent + 1)
            @unknown default: break
            }
        }
        .accessibilityRepresentation {
            Slider(value: Binding(get: { Double(percent) }, set: { onChange(Int($0.rounded())) }), in: 0...100, step: 1) {
                Text("Keyboard brightness")
            }
        }
    }
}

/// Bada switch jiske andar On/Off likha hota hai.
struct WordToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn
        Button { configuration.isOn.toggle() } label: {
            ZStack(alignment: on ? .trailing : .leading) {
                Capsule().fill(on ? Theme.accent : Color(hex: 0x4A5565))
                Text(on ? "On" : "Off").font(.system(size: 13, weight: .bold))
                    .foregroundStyle(on ? Theme.onAccent : .white)
                    .frame(maxWidth: .infinity, alignment: on ? .leading : .trailing).padding(.horizontal, 12)
                Circle().fill(.white).shadow(color: .black.opacity(0.4), radius: 1.5, y: 1).frame(width: 26).padding(4)
            }
            .frame(width: 72, height: 34)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

struct PresetButton: View {
    let value: Int
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(value == 0 ? "Off" : "\(value)%").font(.system(size: 14, weight: .semibold))
                .foregroundStyle(selected ? Theme.onAccent : Color(hex: 0xDBE4EE))
                .frame(maxWidth: .infinity).frame(height: 44)
                .background(selected ? Theme.accent : Theme.raised, in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// MacBook ke keyboard ki poori tasveer, space bar wali line ke saath. 1 = ek key ki chaudai.
enum MacLayout {
    static let width = 14.5
    struct Key { let label: String, x: Double, y: Double, width: Double, height: Double }
    static let keys: [Key] = {
        func row(_ y: Int, _ items: [(String, Double)]) -> [Key] {
            var x = 0.0
            return items.map { item in
                defer { x += item.1 }
                return Key(label: item.0, x: x, y: Double(y), width: item.1, height: 1)
            }
        }
        func letters(_ text: String) -> [(String, Double)] { text.map { (String($0), 1) } }
        return row(0, letters("`1234567890-=") + [("delete", 1.5)])
            + row(1, [("tab", 1.5)] + letters("QWERTYUIOP[]\\"))
            + row(2, [("caps", 1.75)] + letters("ASDFGHJKL;'") + [("return", 1.75)])
            + row(3, [("shift", 2.25)] + letters("ZXCVBNM,./") + [("shift", 2.25)])
            + row(4, [("fn", 1), ("⌃", 1), ("⌥", 1), ("⌘", 1.25), ("", 5), ("⌘", 1.25), ("⌥", 1), ("◀", 1)])
            + [Key(label: "▲", x: 12.5, y: 4, width: 1, height: 0.5), Key(label: "▼", x: 12.5, y: 4.5, width: 1, height: 0.5),
               Key(label: "▶", x: 13.5, y: 4, width: 1, height: 1)]
    }()
}

/// Effects chalte waqt preview asli light ke saath chalta hai. Sirf yahi view baar-baar banta hai.
struct LivePreview: View {
    @ObservedObject var level: PreviewLevel
    let percent: Int
    var body: some View { KeyboardPreview(percent: level.percent ?? percent) }
}

/// Jali hui tasveer ek hi baar banti hai, phir sirf uski opacity badalti hai. Isse effects mein CPU kam lagta hai.
struct KeyboardPreview: View {
    let percent: Int
    var unit: CGFloat = 52

    var body: some View {
        ZStack {
            KeyboardPicture(lit: false, unit: unit).equatable()
            KeyboardPicture(lit: true, unit: unit).equatable()
                .opacity(percent == 0 ? 0 : 0.12 + 0.88 * Double(percent) / 100)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(percent == 0 ? "Keyboard preview, light off" : "Keyboard preview, light at \(percent)%")
    }
}

private struct KeyboardPicture: View, Equatable {
    let lit: Bool
    let unit: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(MacLayout.keys.indices, id: \.self) { i in
                let key = MacLayout.keys[i]
                RoundedRectangle(cornerRadius: unit * 0.12).fill(Color(hex: lit ? 0x2A313C : 0x1A1D23))
                    .shadow(color: Color(hex: 0xDCEBFF).opacity(lit ? 0.75 : 0), radius: lit ? unit * 0.09 : 0)
                    .overlay {
                        Text(key.label)
                            .font(.system(size: unit * (key.label.count > 1 || key.height < 1 ? 0.19 : 0.27), weight: .medium))
                            .foregroundStyle(Color(hex: lit ? 0xFFFFFF : 0x4A515C))
                            .shadow(color: Color(hex: 0xDCEBFF).opacity(lit ? 1 : 0), radius: lit ? 5 : 0)
                    }
                    .frame(width: unit * key.width - unit * 0.12, height: unit * key.height - (key.height < 1 ? unit * 0.06 : unit * 0.12))
                    .offset(x: unit * key.x + unit * 0.06, y: unit * key.y + unit * (key.height < 1 ? 0.03 : 0.06))
            }
        }
        .frame(width: unit * MacLayout.width, height: unit * 5, alignment: .topLeading)
        .padding(10)
        .drawingGroup()
    }
}

/// Kreo ki har key apne rang mein, wahi jo keyboard par ja raha hai.
struct KreoPreview: View {
    let frame: () -> [UInt8]
    var unit: CGFloat = 39.5
    /// Window band ya poori dhaki ho to tasveer nahi banti
    @State private var visible = true

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: !visible)) { context in
            Canvas(rendersAsynchronously: false) { canvas, _ in
                _ = context.date
                let frame = frame()
                for key in KreoLayout.keys {
                    let rect = CGRect(x: key.x * unit + 2, y: key.y * unit + 2, width: key.width * unit - 4, height: key.height * unit - 4)
                    func part(_ i: Int) -> Double { Double(frame[key.slot * 3 + i]) / 255 }
                    let r = part(0), g = part(1), b = part(2)
                    let shape = Path(roundedRect: rect, cornerRadius: 5)
                    if max(r, g, b) > 0.05 {
                        canvas.fill(Path(roundedRect: rect.insetBy(dx: -2.5, dy: -2.5), cornerRadius: 7), with: .color(Color(red: r, green: g, blue: b).opacity(0.3)))
                    }
                    canvas.fill(shape, with: .color(Color(red: 0.1 + 0.9 * r, green: 0.11 + 0.89 * g, blue: 0.14 + 0.86 * b)))
                }
            }
        }
        .frame(width: unit * KreoLayout.width, height: unit * KreoLayout.height)
        .overlay { KreoLabels(unit: unit).equatable() }
        .padding(10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kreo keyboard preview")
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didChangeOcclusionStateNotification)) { note in
            guard let window = note.object as? NSWindow, window.styleMask.contains(.titled) else { return }
            visible = window.occlusionState.contains(.visible)
        }
    }
}

/// Akshar alag se, ek hi baar bante hain; rang neeche badalte rehte hain.
private struct KreoLabels: View, Equatable {
    let unit: CGFloat
    private static let names: [Int: String] = {
        var names = Dictionary(uniqueKeysWithValues: zip(0x04...0x27, "ABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890".map(String.init)))
        for (usage, name) in zip([0x29, 0x2A, 0x2B, 0x28, 0x2D, 0x2E, 0x2F, 0x30, 0x31, 0x33, 0x34, 0x35, 0x36, 0x37, 0x38, 0x4C, 0x4F, 0x50, 0x51, 0x52],
                                 ["esc", "⌫", "tab", "enter", "-", "=", "[", "]", "\\", ";", "'", "`", ",", ".", "/", "del", "▶", "◀", "▼", "▲"]) { names[usage] = name }
        for i in 1...12 { names[0x39 + i] = "F\(i)" }
        for i in 1...9 { names[0x58 + i] = "\(i)" }
        names[0x62] = "0"
        for (usage, name) in [0x39: "caps", 0xE1: "shift", 0xE5: "shift", 0xE0: "ctrl", 0xE4: "ctrl", 0xE2: "alt", 0xE6: "alt", 0xE3: "win",
                              0x49: "ins", 0x4B: "pg↑", 0x4E: "pg↓", 0x53: "num", 0x54: "/", 0x55: "*", 0x56: "-", 0x57: "+", 0x58: "enter", 0x63: "."] {
            names[usage] = name
        }
        return names
    }()

    var body: some View {
        Canvas { canvas, _ in
            for key in KreoLayout.keys {
                guard let name = Self.names[key.usage] else { continue }
                let text = Text(name).font(.system(size: name.count > 1 ? 10 : 13, weight: .semibold)).foregroundStyle(.white)
                var shaded = canvas
                shaded.addFilter(.shadow(color: .black.opacity(0.9), radius: 2))
                shaded.draw(text, at: CGPoint(x: key.cx * unit, y: key.cy * unit))
            }
        }
    }
}

struct Chip: View {
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) { ChipLabel(title: title, selected: selected) }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct ChipLabel: View {
    let title: String
    let selected: Bool

    var body: some View {
        Text(title).font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
            .foregroundStyle(selected ? Theme.onAccent : Theme.text)
            .padding(.horizontal, 4).frame(maxWidth: .infinity).frame(height: 34)
            .background(selected ? Theme.accent : Theme.raised, in: RoundedRectangle(cornerRadius: 9))
            .contentShape(RoundedRectangle(cornerRadius: 9))
    }
}
