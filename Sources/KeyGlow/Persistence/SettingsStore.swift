import Foundation

/// App settings, UserDefaults mein save hoti hain.
final class SettingsStore: ObservableObject {

    static let shared = SettingsStore()

    private enum Keys {
        static let brightnessPercent = "KeyGlow.brightnessPercent"
        static let lastOnPercent = "KeyGlow.lastOnPercent"
        static let keepLightOn = "KeyGlow.keepLightOn"
        static let effectsOn = "KeyGlow.effectsOn"
        static let idleEffect = "KeyGlow.idleEffect"
        static let typingEffect = "KeyGlow.typingEffect"
        static let effectSpeed = "KeyGlow.effectSpeed"
        static let kreoOn = "KeyGlow.kreoOn"
        static let kreoIdle = "KeyGlow.kreoIdle"
        static let kreoTyping = "KeyGlow.kreoTyping"
        static let kreoColor = "KeyGlow.kreoColor"
        static let kreoSpeed = "KeyGlow.kreoSpeed"
        static let kreoBrightness = "KeyGlow.kreoBrightness"
        static let launchAtLogin = "KeyGlow.launchAtLogin"
    }

    private let defaults: UserDefaults

    /// Pehli baar chalne par false: user ne abhi kuch chuna nahi hai.
    let hadSavedBrightness: Bool
    let hadSavedKeepLightOn: Bool

    @Published var brightnessPercent: Int {
        didSet { defaults.set(brightnessPercent, forKey: Keys.brightnessPercent) }
    }
    /// Off karne se pehle wali brightness.
    @Published var lastOnPercent: Int {
        didSet { defaults.set(lastOnPercent, forKey: Keys.lastOnPercent) }
    }
    @Published var keepLightOn: Bool {
        didSet { defaults.set(keepLightOn, forKey: Keys.keepLightOn) }
    }
    /// Shuru mein Off, taaki app pehle jaisi hi chale.
    @Published var effectsOn: Bool {
        didSet { defaults.set(effectsOn, forKey: Keys.effectsOn) }
    }
    @Published var idleEffect: IdleEffect {
        didSet { defaults.set(idleEffect.rawValue, forKey: Keys.idleEffect) }
    }
    @Published var typingEffect: TypingEffect {
        didSet { defaults.set(typingEffect.rawValue, forKey: Keys.typingEffect) }
    }
    @Published var effectSpeed: EffectSpeed {
        didSet { defaults.set(effectSpeed.rawValue, forKey: Keys.effectSpeed) }
    }
    /// Shuru mein Off: tab Kreo apni hi light chalata hai.
    @Published var kreoOn: Bool {
        didSet { defaults.set(kreoOn, forKey: Keys.kreoOn) }
    }
    @Published var kreoLook: KreoLook {
        didSet {
            defaults.set(kreoLook.idle.rawValue, forKey: Keys.kreoIdle)
            defaults.set(kreoLook.typing.rawValue, forKey: Keys.kreoTyping)
            defaults.set(kreoLook.color.rawValue, forKey: Keys.kreoColor)
            defaults.set(kreoLook.speed.rawValue, forKey: Keys.kreoSpeed)
            defaults.set(kreoLook.brightness, forKey: Keys.kreoBrightness)
        }
    }
    @Published var launchAtLogin: Bool {
        didSet { defaults.set(launchAtLogin, forKey: Keys.launchAtLogin) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        hadSavedBrightness = defaults.object(forKey: Keys.brightnessPercent) != nil
        hadSavedKeepLightOn = defaults.object(forKey: Keys.keepLightOn) != nil
        let saved = min(max(defaults.object(forKey: Keys.brightnessPercent) as? Int ?? 50, 0), 100)
        brightnessPercent = saved
        lastOnPercent = min(max(defaults.object(forKey: Keys.lastOnPercent) as? Int ?? (saved > 0 ? saved : 50), 1), 100)
        keepLightOn = defaults.object(forKey: Keys.keepLightOn) as? Bool ?? true
        effectsOn = defaults.bool(forKey: Keys.effectsOn)
        // Mac par band kiya hua effect saved ho to sabse seedha wala chalta hai
        idleEffect = defaults.string(forKey: Keys.idleEffect).flatMap(IdleEffect.init).flatMap { IdleEffect.onMac.contains($0) ? $0 : nil } ?? .breathe
        typingEffect = defaults.string(forKey: Keys.typingEffect).flatMap(TypingEffect.init).flatMap { TypingEffect.onMac.contains($0) ? $0 : nil } ?? .pulse
        effectSpeed = EffectSpeed(rawValue: defaults.integer(forKey: Keys.effectSpeed)) ?? .normal
        kreoOn = defaults.bool(forKey: Keys.kreoOn)
        kreoLook = KreoLook(idle: defaults.string(forKey: Keys.kreoIdle).flatMap(KreoIdle.init) ?? .wave,
                            typing: defaults.string(forKey: Keys.kreoTyping).flatMap(KreoTyping.init) ?? .ripple,
                            color: defaults.string(forKey: Keys.kreoColor).flatMap(KreoColor.init) ?? .rainbow,
                            speed: EffectSpeed(rawValue: defaults.integer(forKey: Keys.kreoSpeed)) ?? .normal,
                            brightness: (defaults.object(forKey: Keys.kreoBrightness) as? Int).flatMap { KreoLook.levels.contains($0) ? $0 : nil } ?? 100)
        launchAtLogin = defaults.object(forKey: Keys.launchAtLogin) as? Bool ?? true
    }
}
