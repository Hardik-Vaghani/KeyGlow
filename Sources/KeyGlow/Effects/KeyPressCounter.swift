import Carbon.HIToolbox
import CoreGraphics

/// Pichhli baar poochne ke baad keyboard par kya hua.
struct KeyActivity {
    var presses = 0
    var releases = 0
    /// Space ya Return abhi-abhi dabi
    var bigKey = false
}

/// macOS se sirf itna poochta hai ki ab tak kitni keys dabi aur chhodi gayi. Kaunsi key dabi, yeh pata nahi
/// chalta, isliye Input Monitoring permission nahi chahiye. Sirf "Space and Return" effect chuna ho tab
/// Space aur Return ki haalat bhi dekhta hai, baaki koi key nahi.
struct KeyPressCounter {
    private var downs = Self.total()
    private var ups = Self.count(.keyUp)
    private var bigWasDown = false

    static func total() -> UInt32 { count(.keyDown) }

    private static func count(_ type: CGEventType) -> UInt32 {
        CGEventSource.counterForEventType(.hidSystemState, eventType: type)
    }

    mutating func read(bigKeys: Bool) -> KeyActivity {
        let nowDowns = Self.total(), nowUps = Self.count(.keyUp)
        let bigDown = bigKeys && [kVK_Space, kVK_Return, kVK_ANSI_KeypadEnter].contains {
            CGEventSource.keyState(.hidSystemState, key: CGKeyCode($0))
        }
        defer { downs = nowDowns; ups = nowUps; bigWasDown = bigDown }
        return KeyActivity(presses: Int(nowDowns &- downs), releases: Int(nowUps &- ups), bigKey: bigDown && !bigWasDown)
    }
}
