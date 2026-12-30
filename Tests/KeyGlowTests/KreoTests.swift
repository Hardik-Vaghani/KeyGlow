import XCTest
@testable import KeyGlow

final class KreoTests: XCTestCase {
    private func light(_ frame: [UInt8], _ usage: Int) -> Int {
        let slot = KreoLayout.keys[KreoLayout.keyForUsage[usage]!].slot
        return frame[slot * 3..<slot * 3 + 3].reduce(0) { $0 + Int($1) }
    }

    func testLayoutHasEveryKeyOnce() {
        XCTAssertEqual(KreoLayout.keys.count, 98)
        XCTAssertEqual(Set(KreoLayout.keys.map(\.slot)).count, 98)
        XCTAssertTrue(KreoLayout.keys.allSatisfy { $0.slot < KreoLayout.slots && $0.x + $0.width <= KreoLayout.width && $0.y + $0.height <= KreoLayout.height })
    }

    func testFramePacketsOnlyStreamAndCarryAChecksum() {
        let frame = (0..<384).map { UInt8($0 & 0xFF) }
        let packets = KreoProtocol.framePackets(frame)
        XCTAssertEqual(packets.count, 7)
        XCTAssertEqual(packets.flatMap { $0[8..<8 + Int($0[4])] }, frame)
        for (i, p) in packets.enumerated() {
            XCTAssertEqual(p.count, 64)
            XCTAssertEqual([p[0], p[3]], [4, 0x12]) // live frame; saved settings likhne wala command nahi
            XCTAssertEqual(Int(p[5]) + Int(p[6]) * 256, i * 56)
            XCTAssertEqual(Int(p[1]) + Int(p[2]) * 256, p[3...].reduce(0) { $0 + Int($1) })
        }
        XCTAssertEqual(KreoProtocol.packet(.endFrames)[3], 0x13)
    }

    func testReadsBothKindsOfKeyReports() {
        XCTAssertEqual(KreoProtocol.usages([0x02, 0, 0x04, 0x2C, 0, 0, 0, 0], nkro: false), [0xE1, 0x04, 0x2C])
        XCTAssertNil(KreoProtocol.usages([0, 0, 1, 1, 1, 1, 1, 1], nkro: false))
        XCTAssertEqual(KreoProtocol.usages([1, 0b1, 0, 0, 0, 0, 0b1], nkro: true), [0x04, 0x2C])
    }

    func testIdleEffectsMoveAndLightTheKeyboard() {
        for idle in KreoIdle.allCases {
            for color in [KreoColor.rainbow, .blue] {
                var e = KreoEngine()
                e.look = KreoLook(idle: idle, color: color)
                let frames = (0..<240).map { e.frame(at: 100 + Double($0) / 30) }
                XCTAssertEqual(Set(frames).count > 1, idle != .fixed, "\(idle)")
                XCTAssertGreaterThan(frames.flatMap { $0 }.max()!, 200, "\(idle) \(color)")
            }
        }
    }

    func testRippleStartsAtThePressedKeyAndSpreads() {
        var e = KreoEngine()
        e.look = KreoLook(idle: .wave, typing: .ripple, color: .white)
        let a = KreoLayout.keyForUsage[0x04]! // A
        var frames: [[UInt8]] = []
        for i in 0..<60 {
            if i == 10 { e.press(a, at: Double(i) / 30) }
            frames.append(e.frame(at: Double(i) / 30))
        }
        func peak(_ usage: Int) -> Int { (13..<60).max { light(frames[$0], usage) < light(frames[$1], usage) }! }
        XCTAssertLessThan(peak(0x04), peak(0x09)) // A, phir F
        XCTAssertLessThan(peak(0x09), peak(0x0F)) // phir L
    }

    func testReactiveAndStreamStayWhereTheyShould() {
        for typing in [KreoTyping.reactive, .stream] {
            var e = KreoEngine()
            e.look = KreoLook(idle: .fixed, typing: typing, color: .white)
            _ = e.frame(at: 0)
            e.press(KreoLayout.keyForUsage[0x0A]!, at: 0.03) // G
            var frame: [UInt8] = []
            for i in 1..<8 { frame = e.frame(at: Double(i) / 30) }
            XCTAssertGreaterThan(light(frame, 0x0A), 50)
            XCTAssertEqual(light(frame, 0x17), 0) // T, upar wali line
            XCTAssertEqual(light(frame, 0x0B) > 20, typing == .stream) // H, bagal mein
        }
    }

    func testReturnsToIdleAndBrightnessLimitsLight() {
        var e = KreoEngine()
        e.look = KreoLook(idle: .fixed, typing: .reactive, color: .white, brightness: 25)
        e.press(0, at: 0)
        _ = e.frame(at: 0.01)
        XCTAssertTrue(e.isTyping)
        e.release(0)
        var frame: [UInt8] = []
        for i in 1..<150 { frame = e.frame(at: Double(i) / 30) }
        XCTAssertFalse(e.isTyping)
        XCTAssertEqual(frame.max(), 64)
        e.look.brightness = 0
        XCTAssertEqual(e.frame(at: 5.1).max(), 0)
    }

    @MainActor func testShortcutsAndSavedLook() {
        let defaults = UserDefaults(suiteName: "KreoTests")!
        defaults.removePersistentDomain(forName: "KreoTests")
        let store = SettingsStore(defaults: defaults)
        XCTAssertFalse(store.kreoOn)
        var there = false
        let runner = KreoRunner(store: store, find: { there }, allowed: { true })
        runner.start()
        XCTAssertEqual(runner.run(.nextEffect(.idle)).name, "Not connected")
        XCTAssertFalse(store.kreoOn)
        _ = there
        store.kreoLook = KreoLook(idle: .visor, typing: .stream, color: .pink, speed: .fast, brightness: 50)
        XCTAssertEqual(SettingsStore(defaults: defaults).kreoLook, store.kreoLook)
        there = true
        runner.quit()
    }

    @MainActor func testAsksForPermissionInsteadOfRunning() {
        let defaults = UserDefaults(suiteName: "KreoTests2")!
        defaults.removePersistentDomain(forName: "KreoTests2")
        let store = SettingsStore(defaults: defaults)
        store.kreoOn = true
        var asked = 0
        let runner = KreoRunner(store: store, find: { true }, allowed: { false }, ask: { asked += 1 })
        runner.start()
        XCTAssertEqual(runner.state, .needsPermission)
        runner.refresh()
        XCTAssertEqual(asked, 1) // pehle se On ho tab bhi poochta hai, par baar-baar nahi
        runner.quit()
    }

    @MainActor func testPreviewShowsTheChosenEffectWithoutTheKeyboard() {
        let defaults = UserDefaults(suiteName: "KreoTests3")!
        defaults.removePersistentDomain(forName: "KreoTests3")
        let store = SettingsStore(defaults: defaults)
        let runner = KreoRunner(store: store, find: { true }, allowed: { false }, ask: {})
        runner.start()
        runner.choose(idle: .fixed)
        XCTAssertTrue(store.kreoOn) // chunte hi chalu
        XCTAssertGreaterThan(runner.previewFrame().max()!, 200)
        store.kreoLook.brightness = 0
        XCTAssertEqual(runner.previewFrame().max(), 0)
        store.kreoLook.brightness = 100
        runner.choose(typing: .reactive)
        XCTAssertEqual(store.kreoLook.typing, .reactive)
        let g = KreoLayout.keys[KreoLayout.keyForUsage[0x0A]!].slot * 3
        Thread.sleep(forTimeInterval: 0.05)
        _ = runner.previewFrame()
        Thread.sleep(forTimeInterval: 0.09)
        let frame = runner.previewFrame()
        XCTAssertGreaterThan(frame[g..<g + 3].max()!, 60) // namoone ki G key
        runner.quit()
    }

    func testMacPreviewHasTheSpaceBarRow() {
        XCTAssertEqual(Set(MacLayout.keys.map { Int($0.y) }), [0, 1, 2, 3, 4])
        XCTAssertTrue(MacLayout.keys.contains { $0.y == 4 && $0.width == 5 })
        for y in 0...4 { XCTAssertEqual(MacLayout.keys.filter { Int($0.y) == y }.map { $0.x + $0.width }.max(), MacLayout.width) }
    }
}
