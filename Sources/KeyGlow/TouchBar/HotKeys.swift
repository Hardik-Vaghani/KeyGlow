import AppKit
import Carbon.HIToolbox

enum KeyCommand { case nextEffect(EffectSlot), level(up: Bool), speed(Int) }

/// Poore Mac mein chalne wale shortcuts. Carbon hot keys ko Accessibility permission nahi chahiye.
///   Option+F5 / Option+F6, aur Control+Option+Command+Down / Up
///   Control+Option+Command+I / T: agla effect (I = idle, T = typing)
///   Control+Option+Command+Left / Right: ek level (25%) dim / full ki taraf, aur - / =: effects dheeme / tez
/// Inhi effect shortcuts mein Shift jodo to wahi kaam external Kreo Hive 98 par hota hai.
/// Akele F5/F6 nahi liye, kyunki Xcode, VS Code aur browser unhe apne kaam ke liye use karte hain.
@MainActor
final class HotKeys {
    private enum Action { case light(BrightnessKey, InputSource), command(KeyCommand, kreo: Bool) }

    private static var press: ((BrightnessKey, InputSource) -> Void)?
    private static var command: ((KeyCommand, Bool) -> Void)?
    private static var release: (() -> Void)?
    private static var held: UInt32?
    private static let signature: OSType = 0x4B47_4C57 // "KGLW"
    private static let keys: [(code: Int, modifiers: Int, action: Action)] = [
        (kVK_F5, optionKey, .light(.down, .f5)), (kVK_F6, optionKey, .light(.up, .f6)),
        (kVK_DownArrow, controlKey | optionKey | cmdKey, .light(.down, .arrowDown)),
        (kVK_UpArrow, controlKey | optionKey | cmdKey, .light(.up, .arrowUp)),
        (kVK_ANSI_I, controlKey | optionKey | cmdKey, .command(.nextEffect(.idle), kreo: false)),
        (kVK_ANSI_T, controlKey | optionKey | cmdKey, .command(.nextEffect(.typing), kreo: false)),
        (kVK_LeftArrow, controlKey | optionKey | cmdKey, .command(.level(up: false), kreo: false)),
        (kVK_RightArrow, controlKey | optionKey | cmdKey, .command(.level(up: true), kreo: false)),
        (kVK_ANSI_Minus, controlKey | optionKey | cmdKey, .command(.speed(-1), kreo: false)),
        (kVK_ANSI_Equal, controlKey | optionKey | cmdKey, .command(.speed(1), kreo: false)),
    ] + [ // Shift ke saath wahi shortcut Kreo ke liye
        (kVK_ANSI_I, controlKey | optionKey | cmdKey | shiftKey, .command(.nextEffect(.idle), kreo: true)),
        (kVK_ANSI_T, controlKey | optionKey | cmdKey | shiftKey, .command(.nextEffect(.typing), kreo: true)),
        (kVK_LeftArrow, controlKey | optionKey | cmdKey | shiftKey, .command(.level(up: false), kreo: true)),
        (kVK_RightArrow, controlKey | optionKey | cmdKey | shiftKey, .command(.level(up: true), kreo: true)),
        (kVK_ANSI_Minus, controlKey | optionKey | cmdKey | shiftKey, .command(.speed(-1), kreo: true)),
        (kVK_ANSI_Equal, controlKey | optionKey | cmdKey | shiftKey, .command(.speed(1), kreo: true)),
    ]

    static func register(press: @escaping (BrightnessKey, InputSource) -> Void, release: @escaping () -> Void,
                         command: @escaping (KeyCommand, Bool) -> Void) {
        guard self.press == nil else { return }
        self.press = press
        self.release = release
        self.command = command
        let types = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            MainActor.assumeIsolated {
                guard id.signature == HotKeys.signature, HotKeys.keys.indices.contains(Int(id.id)) else { return }
                if GetEventKind(event) == UInt32(kEventHotKeyReleased) {
                    // Pehli key chhodne se doosri dabi hui key na ruke
                    if HotKeys.held == id.id { HotKeys.held = nil; HotKeys.release?() }
                    return
                }
                NSLog("KeyGlow: shortcut %d", id.id)
                switch HotKeys.keys[Int(id.id)].action {
                case let .light(key, source):
                    HotKeys.held = id.id
                    HotKeys.press?(key, source)
                case let .command(command, kreo): HotKeys.command?(command, kreo)
                }
            }
            return noErr
        }, types.count, types, nil, nil)
        for (index, key) in keys.enumerated() {
            var ref: EventHotKeyRef?
            let status = RegisterEventHotKey(UInt32(key.code), UInt32(key.modifiers),
                                             EventHotKeyID(signature: signature, id: UInt32(index)),
                                             GetApplicationEventTarget(), 0, &ref)
            NSLog("KeyGlow: shortcut %d registered, status %d", index, status)
        }
    }
}
