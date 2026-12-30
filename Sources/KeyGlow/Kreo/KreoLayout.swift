import Foundation

/// Kreo Hive 98 ki ek key: light ka number, USB code (0 = key ka code nahi aata) aur jagah (1 = ek key ki chaudai).
struct KreoKey {
    let slot: Int, usage: Int
    let x: Double, y: Double, width: Double, height: Double
    var cx: Double { x + width / 2 }
    var cy: Double { y + height / 2 }
}

/// Key positions aur light numbers hivectl project se liye hain:
/// https://github.com/omsingh02/hivectl, MIT License, Copyright (c) 2026 Om Singh
/// Upar ki line V1 ki official PDF ke hisaab se: F12 ke paas Del, phir Ins, PgUp, PgDn aur knob.
enum KreoLayout {
    static let slots = 128, width = 19.25, height = 6.0
    static let keyForUsage: [Int: Int] = Dictionary(uniqueKeysWithValues: keys.indices.filter { keys[$0].usage > 0 }.map { (keys[$0].usage, $0) })

    static let keys: [KreoKey] = [
        KreoKey(slot: 0, usage: 0x29, x: 0.0, y: 0.0, width: 1.0, height: 1.0), // ESC
        KreoKey(slot: 8, usage: 0x3A, x: 1.5, y: 0.0, width: 1.0, height: 1.0), // F1
        KreoKey(slot: 16, usage: 0x3B, x: 2.5, y: 0.0, width: 1.0, height: 1.0), // F2
        KreoKey(slot: 24, usage: 0x3C, x: 3.5, y: 0.0, width: 1.0, height: 1.0), // F3
        KreoKey(slot: 32, usage: 0x3D, x: 4.5, y: 0.0, width: 1.0, height: 1.0), // F4
        KreoKey(slot: 40, usage: 0x3E, x: 5.75, y: 0.0, width: 1.0, height: 1.0), // F5
        KreoKey(slot: 48, usage: 0x3F, x: 6.75, y: 0.0, width: 1.0, height: 1.0), // F6
        KreoKey(slot: 56, usage: 0x40, x: 7.75, y: 0.0, width: 1.0, height: 1.0), // F7
        KreoKey(slot: 64, usage: 0x41, x: 8.75, y: 0.0, width: 1.0, height: 1.0), // F8
        KreoKey(slot: 72, usage: 0x42, x: 10.0, y: 0.0, width: 1.0, height: 1.0), // F9
        KreoKey(slot: 80, usage: 0x43, x: 11.0, y: 0.0, width: 1.0, height: 1.0), // F10
        KreoKey(slot: 88, usage: 0x44, x: 12.0, y: 0.0, width: 1.0, height: 1.0), // F11
        KreoKey(slot: 96, usage: 0x45, x: 13.0, y: 0.0, width: 1.0, height: 1.0), // F12
        KreoKey(slot: 123, usage: 0x49, x: 15.25, y: 0.0, width: 1.0, height: 1.0), // INSERT
        KreoKey(slot: 104, usage: 0x4C, x: 14.0, y: 0.0, width: 1.0, height: 1.0), // DELETE
        KreoKey(slot: 122, usage: 0x4B, x: 16.25, y: 0.0, width: 1.0, height: 1.0), // PAGEUP
        KreoKey(slot: 115, usage: 0x4E, x: 17.25, y: 0.0, width: 1.0, height: 1.0), // PAGEDOWN
        KreoKey(slot: 1, usage: 0x35, x: 0.0, y: 1.0, width: 1.0, height: 1.0), // GRAVE
        KreoKey(slot: 9, usage: 0x1E, x: 1.0, y: 1.0, width: 1.0, height: 1.0), // 1
        KreoKey(slot: 17, usage: 0x1F, x: 2.0, y: 1.0, width: 1.0, height: 1.0), // 2
        KreoKey(slot: 25, usage: 0x20, x: 3.0, y: 1.0, width: 1.0, height: 1.0), // 3
        KreoKey(slot: 33, usage: 0x21, x: 4.0, y: 1.0, width: 1.0, height: 1.0), // 4
        KreoKey(slot: 41, usage: 0x22, x: 5.0, y: 1.0, width: 1.0, height: 1.0), // 5
        KreoKey(slot: 49, usage: 0x23, x: 6.0, y: 1.0, width: 1.0, height: 1.0), // 6
        KreoKey(slot: 57, usage: 0x24, x: 7.0, y: 1.0, width: 1.0, height: 1.0), // 7
        KreoKey(slot: 65, usage: 0x25, x: 8.0, y: 1.0, width: 1.0, height: 1.0), // 8
        KreoKey(slot: 73, usage: 0x26, x: 9.0, y: 1.0, width: 1.0, height: 1.0), // 9
        KreoKey(slot: 81, usage: 0x27, x: 10.0, y: 1.0, width: 1.0, height: 1.0), // 0
        KreoKey(slot: 89, usage: 0x2D, x: 11.0, y: 1.0, width: 1.0, height: 1.0), // MINUS
        KreoKey(slot: 97, usage: 0x2E, x: 12.0, y: 1.0, width: 1.0, height: 1.0), // EQUAL
        KreoKey(slot: 105, usage: 0x2A, x: 13.0, y: 1.0, width: 2.0, height: 1.0), // BACKSPACE
        KreoKey(slot: 6, usage: 0x53, x: 15.25, y: 1.0, width: 1.0, height: 1.0), // NUMLOCK
        KreoKey(slot: 14, usage: 0x54, x: 16.25, y: 1.0, width: 1.0, height: 1.0), // KP_DIVIDE
        KreoKey(slot: 22, usage: 0x55, x: 17.25, y: 1.0, width: 1.0, height: 1.0), // KP_MULTIPLY
        KreoKey(slot: 30, usage: 0x56, x: 18.25, y: 1.0, width: 1.0, height: 1.0), // KP_SUBTRACT
        KreoKey(slot: 2, usage: 0x2B, x: 0.0, y: 2.0, width: 1.5, height: 1.0), // TAB
        KreoKey(slot: 10, usage: 0x14, x: 1.5, y: 2.0, width: 1.0, height: 1.0), // Q
        KreoKey(slot: 18, usage: 0x1A, x: 2.5, y: 2.0, width: 1.0, height: 1.0), // W
        KreoKey(slot: 26, usage: 0x08, x: 3.5, y: 2.0, width: 1.0, height: 1.0), // E
        KreoKey(slot: 34, usage: 0x15, x: 4.5, y: 2.0, width: 1.0, height: 1.0), // R
        KreoKey(slot: 42, usage: 0x17, x: 5.5, y: 2.0, width: 1.0, height: 1.0), // T
        KreoKey(slot: 50, usage: 0x1C, x: 6.5, y: 2.0, width: 1.0, height: 1.0), // Y
        KreoKey(slot: 58, usage: 0x18, x: 7.5, y: 2.0, width: 1.0, height: 1.0), // U
        KreoKey(slot: 66, usage: 0x0C, x: 8.5, y: 2.0, width: 1.0, height: 1.0), // I
        KreoKey(slot: 74, usage: 0x12, x: 9.5, y: 2.0, width: 1.0, height: 1.0), // O
        KreoKey(slot: 82, usage: 0x13, x: 10.5, y: 2.0, width: 1.0, height: 1.0), // P
        KreoKey(slot: 90, usage: 0x2F, x: 11.5, y: 2.0, width: 1.0, height: 1.0), // LBRACKET
        KreoKey(slot: 98, usage: 0x30, x: 12.5, y: 2.0, width: 1.0, height: 1.0), // RBRACKET
        KreoKey(slot: 106, usage: 0x31, x: 13.5, y: 2.0, width: 1.5, height: 1.0), // BACKSLASH
        KreoKey(slot: 38, usage: 0x5F, x: 15.25, y: 2.0, width: 1.0, height: 1.0), // KP_7
        KreoKey(slot: 46, usage: 0x60, x: 16.25, y: 2.0, width: 1.0, height: 1.0), // KP_8
        KreoKey(slot: 54, usage: 0x61, x: 17.25, y: 2.0, width: 1.0, height: 1.0), // KP_9
        KreoKey(slot: 86, usage: 0x57, x: 18.25, y: 2.0, width: 1.0, height: 2.0), // KP_ADD
        KreoKey(slot: 3, usage: 0x39, x: 0.0, y: 3.0, width: 1.75, height: 1.0), // CAPSLOCK
        KreoKey(slot: 11, usage: 0x04, x: 1.75, y: 3.0, width: 1.0, height: 1.0), // A
        KreoKey(slot: 19, usage: 0x16, x: 2.75, y: 3.0, width: 1.0, height: 1.0), // S
        KreoKey(slot: 27, usage: 0x07, x: 3.75, y: 3.0, width: 1.0, height: 1.0), // D
        KreoKey(slot: 35, usage: 0x09, x: 4.75, y: 3.0, width: 1.0, height: 1.0), // F
        KreoKey(slot: 43, usage: 0x0A, x: 5.75, y: 3.0, width: 1.0, height: 1.0), // G
        KreoKey(slot: 51, usage: 0x0B, x: 6.75, y: 3.0, width: 1.0, height: 1.0), // H
        KreoKey(slot: 59, usage: 0x0D, x: 7.75, y: 3.0, width: 1.0, height: 1.0), // J
        KreoKey(slot: 67, usage: 0x0E, x: 8.75, y: 3.0, width: 1.0, height: 1.0), // K
        KreoKey(slot: 75, usage: 0x0F, x: 9.75, y: 3.0, width: 1.0, height: 1.0), // L
        KreoKey(slot: 83, usage: 0x33, x: 10.75, y: 3.0, width: 1.0, height: 1.0), // SEMICOLON
        KreoKey(slot: 91, usage: 0x34, x: 11.75, y: 3.0, width: 1.0, height: 1.0), // QUOTE
        KreoKey(slot: 107, usage: 0x28, x: 12.75, y: 3.0, width: 2.25, height: 1.0), // ENTER
        KreoKey(slot: 62, usage: 0x5C, x: 15.25, y: 3.0, width: 1.0, height: 1.0), // KP_4
        KreoKey(slot: 70, usage: 0x5D, x: 16.25, y: 3.0, width: 1.0, height: 1.0), // KP_5
        KreoKey(slot: 78, usage: 0x5E, x: 17.25, y: 3.0, width: 1.0, height: 1.0), // KP_6
        KreoKey(slot: 4, usage: 0xE1, x: 0.0, y: 4.0, width: 2.25, height: 1.0), // LSHIFT
        KreoKey(slot: 20, usage: 0x1D, x: 2.25, y: 4.0, width: 1.0, height: 1.0), // Z
        KreoKey(slot: 28, usage: 0x1B, x: 3.25, y: 4.0, width: 1.0, height: 1.0), // X
        KreoKey(slot: 36, usage: 0x06, x: 4.25, y: 4.0, width: 1.0, height: 1.0), // C
        KreoKey(slot: 44, usage: 0x19, x: 5.25, y: 4.0, width: 1.0, height: 1.0), // V
        KreoKey(slot: 52, usage: 0x05, x: 6.25, y: 4.0, width: 1.0, height: 1.0), // B
        KreoKey(slot: 60, usage: 0x11, x: 7.25, y: 4.0, width: 1.0, height: 1.0), // N
        KreoKey(slot: 68, usage: 0x10, x: 8.25, y: 4.0, width: 1.0, height: 1.0), // M
        KreoKey(slot: 76, usage: 0x36, x: 9.25, y: 4.0, width: 1.0, height: 1.0), // COMMA
        KreoKey(slot: 84, usage: 0x37, x: 10.25, y: 4.0, width: 1.0, height: 1.0), // DOT
        KreoKey(slot: 92, usage: 0x38, x: 11.25, y: 4.0, width: 1.0, height: 1.0), // SLASH
        KreoKey(slot: 108, usage: 0xE5, x: 12.25, y: 4.0, width: 1.75, height: 1.0), // RSHIFT
        KreoKey(slot: 116, usage: 0x52, x: 14.15, y: 4.0, width: 1.0, height: 1.0), // UP
        KreoKey(slot: 124, usage: 0x59, x: 15.25, y: 4.0, width: 1.0, height: 1.0), // KP_1
        KreoKey(slot: 94, usage: 0x5A, x: 16.25, y: 4.0, width: 1.0, height: 1.0), // KP_2
        KreoKey(slot: 102, usage: 0x5B, x: 17.25, y: 4.0, width: 1.0, height: 1.0), // KP_3
        KreoKey(slot: 126, usage: 0x58, x: 18.25, y: 4.0, width: 1.0, height: 2.0), // KP_ENTER
        KreoKey(slot: 5, usage: 0xE0, x: 0.0, y: 5.0, width: 1.25, height: 1.0), // LCTRL
        KreoKey(slot: 13, usage: 0xE3, x: 1.25, y: 5.0, width: 1.25, height: 1.0), // LGUI
        KreoKey(slot: 21, usage: 0xE2, x: 2.5, y: 5.0, width: 1.25, height: 1.0), // LALT
        KreoKey(slot: 45, usage: 0x2C, x: 3.75, y: 5.0, width: 6.25, height: 1.0), // SPACE
        KreoKey(slot: 77, usage: 0xE6, x: 10.0, y: 5.0, width: 1.0, height: 1.0), // RALT
        KreoKey(slot: 85, usage: 0x00, x: 11.0, y: 5.0, width: 1.0, height: 1.0), // FN
        KreoKey(slot: 101, usage: 0xE4, x: 12.0, y: 5.0, width: 1.0, height: 1.0), // RCTRL
        KreoKey(slot: 109, usage: 0x50, x: 13.1, y: 5.0, width: 1.0, height: 1.0), // LEFT
        KreoKey(slot: 117, usage: 0x51, x: 14.15, y: 5.0, width: 1.0, height: 1.0), // DOWN
        KreoKey(slot: 125, usage: 0x4F, x: 15.2, y: 5.0, width: 1.0, height: 1.0), // RIGHT
        KreoKey(slot: 110, usage: 0x62, x: 16.25, y: 5.0, width: 1.0, height: 1.0), // KP_0
        KreoKey(slot: 118, usage: 0x63, x: 17.25, y: 5.0, width: 1.0, height: 1.0), // KP_DECIMAL
    ]
}
