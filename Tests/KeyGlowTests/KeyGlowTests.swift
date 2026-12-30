import XCTest
@testable import KeyGlow

private final class MockService: KeyboardBacklightServiceProtocol, @unchecked Sendable {
    var isAvailable = true
    var systemManaged = false
    var range = 32...512
    var accepts = true
    var raw: Int? = 0
    private let lock = NSLock()
    private var _writes: [Int] = []
    var writes: [Int] { lock.withLock { _writes } }
    func readRaw() -> Int? { raw }
    func writeRaw(_ value: Int, fadeMilliseconds: UInt32) -> Bool {
        lock.withLock { _writes.append(value) }
        if accepts { raw = value }
        return accepts
    }
}

final class BrightnessFormatterTests: XCTestCase {
    func testLimits() {
        XCTAssertEqual(BrightnessFormatter.percentToRaw(0, maxRaw: 512), 0)
        XCTAssertEqual(BrightnessFormatter.percentToRaw(-10, maxRaw: 512), 0)
        XCTAssertEqual(BrightnessFormatter.percentToRaw(1, maxRaw: 512), 32)
        XCTAssertEqual(BrightnessFormatter.percentToRaw(100, maxRaw: 512), 512)
        XCTAssertEqual(BrightnessFormatter.percentToRaw(150, maxRaw: 512), 512)
        XCTAssertEqual(BrightnessFormatter.rawToPercent(100, maxRaw: 0), 0)
    }

    func testRoundTrip() {
        for p in 0...100 {
            XCTAssertEqual(BrightnessFormatter.rawToPercent(BrightnessFormatter.percentToRaw(p, maxRaw: 512), maxRaw: 512), p)
        }
    }
}

@MainActor
final class ControllerTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "KeyGlowTests.\(UUID().uuidString)"

    override func setUp() async throws { defaults = UserDefaults(suiteName: suite) }
    override func tearDown() async throws { defaults.removePersistentDomain(forName: suite) }

    private func wait(_ condition: @escaping () -> Bool) async {
        for _ in 0..<200 where !condition() { try? await Task.sleep(nanoseconds: 5_000_000) }
        XCTAssertTrue(condition())
    }

    func testBrightnessIsSentAndSaved() async {
        let mock = MockService()
        let c = BacklightController(service: mock, store: SettingsStore(defaults: defaults))
        c.setBrightness(100)
        await wait { mock.writes == [512] }
        XCTAssertEqual(SettingsStore(defaults: defaults).brightnessPercent, 100)
    }

    func testFastSliderEndsOnLastValue() async {
        let mock = MockService()
        let c = BacklightController(service: mock, store: SettingsStore(defaults: defaults))
        for p in 1...100 { c.setBrightness(p) }
        await wait { mock.writes.last == 512 }
        XCTAssertLessThan(mock.writes.count, 100)
    }

    func testRejectedWriteIsReported() async {
        let mock = MockService()
        mock.accepts = false
        let c = BacklightController(service: mock, store: SettingsStore(defaults: defaults))
        c.setBrightness(50)
        await wait { c.lastWriteFailed }
    }

    func testSystemButtonsChangeBrightness() async {
        let mock = MockService()
        let c = BacklightController(service: mock, store: SettingsStore(defaults: defaults))
        c.setBrightness(99)
        c.handle(.up, from: .touchBar)
        XCTAssertEqual(c.percent, 100)
        c.handle(.up, from: .touchBar)
        XCTAssertEqual(c.percent, 100)
        c.handle(.down, from: .touchBar)
        XCTAssertEqual(c.percent, 99)
        c.handle(.toggle, from: .touchBar)
        XCTAssertEqual(c.percent, 0)
        c.handle(.toggle, from: .touchBar)
        XCTAssertEqual(c.percent, 99)
        await wait { mock.writes.last == BrightnessFormatter.percentToRaw(99, maxRaw: 512) }
    }

    func testEveryPercentIsReachableByOnes() {
        let c = BacklightController(service: MockService(), store: SettingsStore(defaults: defaults))
        c.setBrightness(0)
        for p in 1...100 { c.handle(.up, from: .f6); XCTAssertEqual(c.percent, p) }
        for p in (0...99).reversed() { c.handle(.down, from: .f5); XCTAssertEqual(c.percent, p) }
        c.handle(.down, from: .f5)
        XCTAssertEqual(c.percent, 0)
    }

    func testHoldingRepeatsUntilReleased() async {
        let c = BacklightController(service: MockService(), store: SettingsStore(defaults: defaults))
        c.setBrightness(50)
        c.pressKey(.up, from: .f6)
        c.releaseKey()
        try? await Task.sleep(nanoseconds: 600_000_000)
        XCTAssertEqual(c.percent, 51) // chhota dabav = theek ek step
        c.pressKey(.up, from: .f6)
        await wait { c.percent >= 55 }
        c.releaseKey()
        let stopped = c.percent
        try? await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(c.percent, stopped)
    }

    func testHoldingStopsAtTheEnds() async {
        let c = BacklightController(service: MockService(), store: SettingsStore(defaults: defaults))
        c.setBrightness(3)
        c.pressKey(.down, from: .f5)
        await wait { c.percent == 0 }
        c.setBrightness(40) // ab timer band hona chahiye
        try? await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(c.percent, 40)
    }

    func testBlinkTestKeepsSavedBrightness() async {
        let mock = MockService()
        let c = BacklightController(service: mock, store: SettingsStore(defaults: defaults))
        c.runTest()
        c.runTest() // doosri baar dabane se kuch nahi hota
        try? await Task.sleep(nanoseconds: 2_400_000_000)
        let on = BrightnessFormatter.percentToRaw(50, maxRaw: 512)
        XCTAssertEqual(mock.writes, [0, on, 0, on, on])
        XCTAssertEqual(c.percent, 50)
        XCTAssertNil(c.testPercent)
    }

    func testChangingBrightnessStopsBlinkTest() async {
        let mock = MockService()
        let c = BacklightController(service: mock, store: SettingsStore(defaults: defaults))
        c.runTest()
        try? await Task.sleep(nanoseconds: 100_000_000)
        c.setBrightness(100)
        try? await Task.sleep(nanoseconds: 700_000_000)
        XCTAssertEqual(mock.writes, [0, 512])
    }

    func testSwitchReturnsToLastBrightnessAfterRestart() {
        let c = BacklightController(service: MockService(), store: SettingsStore(defaults: defaults))
        c.setBrightness(80)
        c.setOn(false)
        let again = BacklightController(service: MockService(), store: SettingsStore(defaults: defaults))
        XCTAssertEqual(again.percent, 0)
        again.setOn(true)
        XCTAssertEqual(again.percent, 80)
    }

    func testPicksFirstMethodThatWorksAndKeepsLooking() {
        let a = MockService(), b = MockService()
        a.isAvailable = false
        b.isAvailable = false
        let auto = AutoBacklightService(candidates: [a, b])
        XCTAssertFalse(auto.isAvailable)
        b.isAvailable = true
        XCTAssertTrue(auto.isAvailable)
        a.isAvailable = true
        XCTAssertTrue(auto.writeRaw(100, fadeMilliseconds: 0))
        XCTAssertEqual(b.writes, [100])
        XCTAssertTrue(a.writes.isEmpty)
    }

    func testSystemManagedMacKeepsItsOwnBrightnessOnFirstRun() async {
        let mock = MockService()
        mock.systemManaged = true
        mock.raw = 512
        let c = BacklightController(service: mock, store: SettingsStore(defaults: defaults))
        XCTAssertEqual(c.percent, 100)
        XCTAssertFalse(c.store.keepLightOn)
        mock.raw = 32 // macOS ke button se badla
        c.handleSystemButton(.down)
        await wait { c.percent == 1 }
        XCTAssertTrue(mock.writes.isEmpty) // KeyGlow ne dobara nahi badla
    }

    func testSystemButtonChangesLightWhereMacOSDoesNot() async {
        let mock = MockService()
        let c = BacklightController(service: mock, store: SettingsStore(defaults: defaults))
        c.handleSystemButton(.up)
        await wait { mock.writes.count == 1 }
        XCTAssertEqual(c.percent, 51)
        XCTAssertTrue(c.store.keepLightOn)
    }

    func testEngineSwitchesBetweenIdleAndTyping() {
        var e = EffectEngine(idle: .steady, typing: .pulse)
        var t = 0.0
        func run(_ seconds: Double, presses: Int = 0) -> Double {
            var level = e.level(at: t, keys: KeyActivity(presses: presses, releases: presses))
            for _ in 0..<Int(seconds * 30) { t += 1.0 / 30; level = e.level(at: t, keys: KeyActivity()) }
            return level
        }
        XCTAssertEqual(run(1), 1, accuracy: 0.001)
        XCTAssertFalse(e.isTyping)
        XCTAssertLessThan(run(1.5, presses: 1), 0.2) // pulse bujh chuka
        XCTAssertTrue(e.isTyping)
        XCTAssertEqual(run(3), 1, accuracy: 0.001) // wapas idle
        XCTAssertFalse(e.isTyping)
    }

    func testEveryEffectStaysInRange() {
        for i in 0..<2000 {
            let t = Double(i) / 30
            for e in IdleEffect.allCases { XCTAssertTrue((0...1.0001).contains(e.level(at: t)), e.rawValue) }
            for e in TypingEffect.allCases {
                let presses = (0..<20).map { KeyPress(time: t - Double(20 - $0) * 0.1, index: i + $0, combo: $0 + 1) }
                for held in [true, false] {
                    let m = TypingMoment(now: t, presses: presses, held: held, releasedAt: t - 0.05, bigPressAt: t - 0.2)
                    XCTAssertTrue((0...1.0001).contains(e.level(m)), e.rawValue)
                }
                XCTAssertTrue((0...1.0001).contains(e.level(TypingMoment(now: t))), e.rawValue)
            }
        }
        XCTAssertEqual(Set(TypingEffect.perKey + TypingEffect.bySpeed), Set(TypingEffect.allCases)) // menu mein sab hain
        XCTAssertEqual(TypingEffect.perKey.count + TypingEffect.bySpeed.count, TypingEffect.allCases.count)
    }

    /// 30 fps par chalata hai. `keys` = kis second par kya hua.
    private func play(_ typing: TypingEffect, idle: IdleEffect = .dim, seconds: Double, keys: [(Double, KeyActivity)]) -> [Double] {
        var e = EffectEngine(idle: idle, typing: typing)
        var left = keys
        return (0..<Int(seconds * 30)).map { frame in
            let t = Double(frame) / 30
            var now = KeyActivity()
            while let next = left.first, next.0 <= t + 0.0001 { now = next.1; left.removeFirst() }
            return e.level(at: t, keys: now)
        }
    }
    private let tap = KeyActivity(presses: 1, releases: 1)

    func testHoldGlowsUntilRelease() {
        let l = play(.hold, seconds: 7, keys: [(1, KeyActivity(presses: 1)), (5, KeyActivity(releases: 1))])
        XCTAssertEqual(l[4 * 30], 1, accuracy: 0.001) // 3 second baad bhi dabi hui hai
        XCTAssertLessThan(l[6 * 30], 0.1)
    }

    func testStepUpWrapsAfterEight() {
        let l = play(.stepUp, seconds: 6, keys: (0..<9).map { (1 + Double($0) * 0.5, tap) })
        XCTAssertEqual(l[30 + 7 * 15 + 10], 1, accuracy: 0.001)
        XCTAssertEqual(l[30 + 8 * 15 + 10], 0.125, accuracy: 0.001)
    }

    func testComboFlashesOnTwelfthKeyOnly() {
        let l = play(.combo, seconds: 5, keys: (0..<12).map { (1 + Double($0) * 0.2, tap) })
        XCTAssertLessThan(l[30 + 10 * 6 + 5], 1)
        let flash = l[(30 + 11 * 6)..<(30 + 11 * 6 + 36)].map { $0 > 0.5 }
        XCTAssertEqual(zip([false] + flash, flash).filter { !$0 && $1 }.count, 3)
        let broken = play(.combo, seconds: 30, keys: (0..<12).map { (1 + Double($0) * 2, tap) })
        XCTAssertLessThan(broken.max()!, 0.2) // ruk-ruk kar combo nahi banta
    }

    func testSpaceAndReturnAreBrighterThanLetters() {
        XCTAssertLessThan(play(.bigKeys, seconds: 2, keys: [(1, tap)]).max()!, 0.45)
        XCTAssertGreaterThan(play(.bigKeys, seconds: 2, keys: [(1, KeyActivity(presses: 1, bigKey: true))]).max()!, 0.8)
    }

    func testFocusWakeAndFastBreath() {
        let fast = (0..<30).map { (1 + Double($0) * 0.1, tap) }
        XCTAssertLessThan(play(.focus, idle: .steady, seconds: 4, keys: fast)[115], 0.3)
        let wake = play(.wake, seconds: 8, keys: [(1, tap)])
        XCTAssertEqual(wake[30 * 3], 1, accuracy: 0.001)
        XCTAssertLessThan(wake[30 * 7], 0.01)
        let turns = { (l: ArraySlice<Double>) in zip(l, l.dropFirst()).filter { $0 < 0.5 && $1 >= 0.5 }.count }
        let slow = play(.fastBreath, seconds: 13, keys: (0..<8).map { (1 + Double($0) * 1.5, tap) })
        let quick = play(.fastBreath, seconds: 13, keys: (0..<120).map { (1 + Double($0) * 0.1, tap) })
        XCTAssertGreaterThan(turns(quick[60...]), turns(slow[60...]))
    }

    func testOldSavedEffectNamesStillLoad() {
        for n in ["Breathe", "Deep breath", "Heartbeat", "Candle", "Lighthouse", "Steady light"] { XCTAssertNotNil(IdleEffect(rawValue: n)) }
        for n in ["Ripple", "Pulse", "Dip", "Long glow", "Speed glow", "Steady light"] { XCTAssertNotNil(TypingEffect(rawValue: n)) }
    }

    func testEffectsAreOffByDefaultAndRestoreBrightnessWhenStopped() async {
        let mock = MockService()
        let c = BacklightController(service: mock, store: SettingsStore(defaults: defaults))
        XCTAssertFalse(c.store.effectsOn)
        XCTAssertFalse(c.effects.isRunning)
        c.store.effectsOn = true
        await wait { mock.writes.count > 5 }
        XCTAssertTrue(c.effects.isRunning)
        XCTAssertTrue(mock.writes.allSatisfy { (32...512).contains($0) })
        XCTAssertEqual(c.percent, 50)
        c.store.effectsOn = false
        await wait { !c.effects.isRunning && mock.writes.last == BrightnessFormatter.percentToRaw(50, maxRaw: 512) }
    }

    func testSteppingDownToOffRemembersWhereItStarted() {
        let c = BacklightController(service: MockService(), store: SettingsStore(defaults: defaults))
        c.setBrightness(69)
        c.setBrightness(30)
        c.setBrightness(69)
        while c.percent > 0 { c.step(-1) }
        c.setOn(true)
        XCTAssertEqual(c.percent, 69)
        c.setBrightness(5)
        c.setOn(false)
        XCTAssertEqual(c.run(.nextEffect(.idle)).name, "Breathing")
        XCTAssertEqual(c.percent, 50)
        c.effects.stop()
    }

    func testShortcutPicksNextEffect() {
        let c = BacklightController(service: MockService(), store: SettingsStore(defaults: defaults))
        c.setBrightness(40)
        c.setBrightness(0)
        // Light aur effects band the: pehli baar wahi effect chalu hota hai
        XCTAssertEqual(c.run(.nextEffect(.typing)).name, "Reactive")
        XCTAssertEqual(c.percent, 40)
        XCTAssertTrue(c.store.effectsOn && c.effects.isRunning)
        XCTAssertEqual(c.run(.nextEffect(.typing)).name, "Dip")
        XCTAssertEqual(c.run(.nextEffect(.idle)).name, "Deep breath")
        XCTAssertEqual(c.store.typingEffect, .dip)
        for _ in TypingEffect.onMac { c.run(.nextEffect(.typing)) }
        for _ in IdleEffect.onMac { c.run(.nextEffect(.idle)) }
        XCTAssertEqual(c.store.typingEffect, .dip)
        XCTAssertEqual(SettingsStore(defaults: defaults).idleEffect, .deepBreath)
        c.effects.stop()
    }

    func testMacShowsOnlyEffectsThatSuitOneLight() {
        XCTAssertEqual([IdleEffect.onMac.count, TypingEffect.onMac.count], [10, 10])
        let c = BacklightController(service: MockService(), store: SettingsStore(defaults: defaults))
        c.setBrightness(40)
        var seen: Set<IdleEffect> = [], typed: Set<TypingEffect> = []
        for _ in 0..<30 { c.run(.nextEffect(.idle)); c.run(.nextEffect(.typing)); seen.insert(c.store.idleEffect); typed.insert(c.store.typingEffect) }
        XCTAssertEqual(seen, Set(IdleEffect.onMac))
        XCTAssertEqual(typed, Set(TypingEffect.onMac))
        c.effects.stop()
        // Pehle se saved band effect: app sabse milta-julta wala chalati hai
        c.store.idleEffect = .wheel
        c.store.typingEffect = .ripple
        let again = SettingsStore(defaults: defaults)
        XCTAssertEqual(again.idleEffect, .breathe)
        XCTAssertEqual(again.typingEffect, .pulse)
    }

    func testLevelShortcutStopsAtOffAndFull() {
        let c = BacklightController(service: MockService(), store: SettingsStore(defaults: defaults))
        c.setBrightness(69)
        XCTAssertEqual((0..<3).map { _ in c.run(.level(up: true)).name }, ["75%", "100%", "100%"])
        XCTAssertEqual((0..<5).map { _ in c.run(.level(up: false)).name }, ["75%", "50%", "25%", "Off", "Off"])
        XCTAssertEqual(c.run(.level(up: true)).name, "25%")
    }

    func testSpeedShortcutIsSavedAndStopsAtEnds() {
        let c = BacklightController(service: MockService(), store: SettingsStore(defaults: defaults))
        XCTAssertEqual(c.store.effectSpeed, .normal)
        XCTAssertEqual((0..<3).map { _ in c.run(.speed(1)).name }, ["Fast", "Very fast", "Very fast"])
        XCTAssertEqual(SettingsStore(defaults: defaults).effectSpeed, .veryFast)
        for _ in 0..<9 { c.run(.speed(-1)) }
        XCTAssertEqual(c.store.effectSpeed, .verySlow)
    }

    func testSpeedChangesEffectsWithoutAJump() {
        var e = EffectEngine(idle: .breathe, typing: .longGlow)
        var t = 0.0
        func step(_ keys: KeyActivity = KeyActivity()) -> Double { t += 1.0 / 30; return e.level(at: t, keys: keys) }
        var before = 0.0
        for _ in 0..<1000 { before = step() }
        e.speed = EffectSpeed.veryFast.factor
        XCTAssertEqual(step(), before, accuracy: 0.13) // ek frame ka farak, nayi jagah par koodna nahi
        // Key ki chamak dheemi speed par der tak rehti hai
        func glow(_ speed: EffectSpeed, _ effect: TypingEffect) -> Double {
            e = EffectEngine(idle: .dim, typing: effect)
            e.speed = speed.factor
            _ = step(KeyActivity(presses: 1, releases: 1))
            return (0..<30).map { _ in step() }.last!
        }
        XCTAssertGreaterThan(glow(.verySlow, .longGlow), glow(.veryFast, .longGlow) + 0.2)
        XCTAssertEqual(glow(.verySlow, .speedGlow), glow(.veryFast, .speedGlow), accuracy: 0.0001)
    }

    func testMacHasEveryKreoMode() {
        XCTAssertEqual(IdleEffect.likeKreo.map(\.name), KreoIdle.allCases.map(\.rawValue))
        XCTAssertEqual(Set(TypingEffect.likeKreo.map(\.name)), Set(KreoTyping.allCases.map(\.rawValue)))
        // Har mode ki chaal alag hai, aur Static ke alawa sab ujale-andhere dono tak jaate hain
        let shapes = IdleEffect.likeKreo.map { e in (0..<400).map { (e.level(at: 50 + Double($0) / 30) * 50).rounded() } }
        XCTAssertEqual(Set(shapes).count, 15)
        for (e, shape) in zip(IdleEffect.likeKreo, shapes) where e != .steady {
            XCTAssertGreaterThan(shape.max()! - shape.min()!, 25, e.name)
        }
    }

    func testShowIdleEndsTypingAtOnce() {
        var engine = EffectEngine(idle: .dim, typing: .steady)
        for i in 0..<10 { _ = engine.level(at: Double(i) / 30, keys: KeyActivity(presses: 1)) }
        XCTAssertTrue(engine.isTyping)
        engine.showIdle()
        XCTAssertEqual(engine.level(at: 0.4, keys: KeyActivity()), 0, accuracy: 0.001)
        XCTAssertFalse(engine.isTyping)
    }

    func testTurningLightOffStopsEffects() async {
        let mock = MockService()
        let store = SettingsStore(defaults: defaults)
        store.effectsOn = true
        let c = BacklightController(service: mock, store: store)
        c.setBrightness(50)
        await wait { mock.writes.count > 3 }
        c.setBrightness(0)
        await wait { mock.writes.last == 0 }
        try? await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertFalse(c.effects.isRunning)
        XCTAssertEqual(mock.writes.last, 0)
    }

    func testKeyDecodingIgnoresReleaseAndOtherKeys() {
        XCTAssertEqual(BrightnessKey(subtype: 8, data1: 21 << 16 | 0x0A00), .up)
        XCTAssertEqual(BrightnessKey(subtype: 8, data1: 22 << 16 | 0x0A00), .down)
        XCTAssertNil(BrightnessKey(subtype: 8, data1: 21 << 16 | 0x0B00))
        XCTAssertNil(BrightnessKey(subtype: 8, data1: 0 << 16 | 0x0A00))
        XCTAssertNil(BrightnessKey(subtype: 7, data1: 21 << 16 | 0x0A00))
    }

    func testRestoresOnlyWhenFullyOff() async {
        let mock = MockService()
        let c = BacklightController(service: mock, store: SettingsStore(defaults: defaults))
        mock.raw = 100
        c.check()
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertTrue(mock.writes.isEmpty)
        mock.raw = 0
        c.check()
        try? await Task.sleep(nanoseconds: 50_000_000)
        await wait { mock.writes.count == 1 }
    }

    func testDoesNotRestoreWhenDisabledOrSetToOff() async {
        let mock = MockService()
        let store = SettingsStore(defaults: defaults)
        let c = BacklightController(service: mock, store: store)
        store.keepLightOn = false
        c.check()
        try? await Task.sleep(nanoseconds: 50_000_000)
        store.keepLightOn = true
        store.brightnessPercent = 0
        c.check()
        try? await Task.sleep(nanoseconds: 50_000_000)
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertTrue(mock.writes.isEmpty)
    }
}

/// Asli hardware par: raw value wapas padhkar check karta hai, phir pehle wali value lauta deta hai.
/// Chalane ke liye KEYGLOW_HARDWARE_TEST=1. Light jali ya nahi, yeh aankh se hi dekhna hoga.
final class HardwareTests: XCTestCase {
    func testDriverValueFollowsWrites() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["KEYGLOW_HARDWARE_TEST"] == "1")
        let s = AutoBacklightService()
        XCTAssertFalse(s.systemManaged) // is Mac par HID wala tareeka hi chalta hai
        XCTAssertTrue(s.isAvailable)
        let original = try XCTUnwrap(s.readRaw())
        defer { _ = s.writeRaw(original, fadeMilliseconds: 0) }
        for percent in 0...100 { // har 1% keyboard tak pahunchta hai
            let raw = BrightnessFormatter.percentToRaw(percent, maxRaw: 512)
            XCTAssertTrue(s.writeRaw(raw, fadeMilliseconds: 0))
            usleep(60_000)
            XCTAssertEqual(s.readRaw(), raw, "\(percent)%")
        }
        for raw in [32, 256, 0, 512] {
            XCTAssertTrue(s.writeRaw(raw, fadeMilliseconds: 0))
            usleep(400_000)
            XCTAssertEqual(s.readRaw(), raw)
        }
    }
}
