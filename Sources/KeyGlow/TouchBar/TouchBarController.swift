import AppKit
import Combine

/// Touch Bar ke Control Strip mein KeyGlow ka button. Dabane par light kam / slider / zyada khulta hai.
/// Control Strip ke liye Apple ka public API nahi hai, isliye har private call pehle check hoti hai.
@MainActor
final class TouchBarController: NSObject, NSTouchBarDelegate {

    private static let trayID = NSTouchBarItem.Identifier("com.hardik.KeyGlow.tray")
    private static let downID = NSTouchBarItem.Identifier("com.hardik.KeyGlow.down")
    private static let titleID = NSTouchBarItem.Identifier("com.hardik.KeyGlow.title")
    private static let valueID = NSTouchBarItem.Identifier("com.hardik.KeyGlow.value")
    private static let sliderID = NSTouchBarItem.Identifier("com.hardik.KeyGlow.slider")
    private static let upID = NSTouchBarItem.Identifier("com.hardik.KeyGlow.up")

    private let controller: BacklightController
    private var trayItem: NSCustomTouchBarItem?
    private var sliderItem: NSSliderTouchBarItem?
    private let valueLabel = NSTextField(labelWithString: "")
    private var subscription: AnyCancellable?
    private var holding = false
    private var holdEnded = Date.distantPast
    private(set) lazy var bar: NSTouchBar = {
        let bar = NSTouchBar()
        bar.delegate = self
        bar.defaultItemIdentifiers = [Self.titleID, Self.downID, Self.sliderID, Self.valueID, Self.upID]
        return bar
    }()

    init(controller: BacklightController) {
        self.controller = controller
        super.init()
        installTrayItem()
        subscription = controller.store.$brightnessPercent.sink { [weak self] value in
            self?.sliderItem?.slider.doubleValue = Double(value)
            self?.valueLabel.stringValue = value == 0 ? "Off" : "\(value)%"
        }
    }

    private func installTrayItem() {
        let add = NSSelectorFromString("addSystemTrayItem:")
        typealias SetPresence = @convention(c) (CFString, Bool) -> Void
        guard NSTouchBarItem.responds(to: add),
              let dfr = dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_NOW),
              let symbol = dlsym(dfr, "DFRElementSetControlStripPresenceForIdentifier") else {
            NSLog("KeyGlow: Control Strip not available")
            return
        }
        let item = NSCustomTouchBarItem(identifier: Self.trayID)
        item.view = NSButton(image: Self.image(NSImage.touchBarKeyboardUp, "Keyboard light"), target: self, action: #selector(open))
        trayItem = item
        _ = (NSTouchBarItem.self as AnyObject).perform(add, with: item)
        unsafeBitCast(symbol, to: SetPresence.self)(Self.trayID.rawValue as CFString, true)
        NSLog("KeyGlow: Control Strip button added")
    }

    @objc private func open() {
        let present = NSSelectorFromString("presentSystemModalTouchBar:systemTrayItemIdentifier:")
        guard NSTouchBar.responds(to: present) else { return }
        _ = (NSTouchBar.self as AnyObject).perform(present, with: bar, with: Self.trayID.rawValue as NSString)
    }

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier id: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        switch id {
        case Self.downID: return button(id, "light.min", "Keyboard light down", #selector(down), hold: #selector(holdDown(_:)))
        case Self.upID: return button(id, "light.max", "Keyboard light up", #selector(up), hold: #selector(holdUp(_:)))
        case Self.titleID:
            let item = NSCustomTouchBarItem(identifier: id)
            item.view = NSTextField(labelWithString: "Keyboard light")
            return item
        case Self.valueID:
            let item = NSCustomTouchBarItem(identifier: id)
            valueLabel.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
            valueLabel.alignment = .center
            valueLabel.widthAnchor.constraint(equalToConstant: 52).isActive = true
            item.view = valueLabel
            return item
        case Self.sliderID:
            let item = NSSliderTouchBarItem(identifier: id)
            item.slider.minValue = 0
            item.slider.maxValue = 100
            item.slider.doubleValue = Double(controller.percent)
            item.slider.trackFillColor = NSColor(srgbRed: 0x58 / 255, green: 0xB0 / 255, blue: 0xEE / 255, alpha: 1)
            item.target = self
            item.action = #selector(slide(_:))
            sliderItem = item
            return item
        default: return nil
        }
    }

    private func button(_ id: NSTouchBarItem.Identifier, _ symbol: String, _ label: String, _ action: Selector, hold: Selector) -> NSTouchBarItem {
        let item = NSCustomTouchBarItem(identifier: id)
        item.view = NSButton(image: NSImage(systemSymbolName: symbol, accessibilityDescription: label) ?? NSImage(), target: self, action: action)
        let press = NSPressGestureRecognizer(target: self, action: hold)
        press.allowedTouchTypes = .direct
        press.minimumPressDuration = 0.4
        item.view.addGestureRecognizer(press)
        return item
    }

    private static func image(_ name: NSImage.Name, _ label: String) -> NSImage {
        NSImage(named: name) ?? NSImage(systemSymbolName: "keyboard", accessibilityDescription: label) ?? NSImage()
    }

    @objc private func down() { tap(.down) }
    @objc private func up() { tap(.up) }
    @objc private func holdDown(_ press: NSGestureRecognizer) { hold(.down, press) }
    @objc private func holdUp(_ press: NSGestureRecognizer) { hold(.up, press) }

    /// Lambe dabav ke baad button apna action bhi bhej sakta hai; use ek aur step nahi ginte.
    private func tap(_ key: BrightnessKey) {
        guard !holding, Date().timeIntervalSince(holdEnded) > 0.2 else { return }
        controller.handle(key, from: .touchBar)
    }

    private func hold(_ key: BrightnessKey, _ press: NSGestureRecognizer) {
        switch press.state {
        case .began:
            NSLog("KeyGlow: Touch Bar hold")
            holding = true
            controller.pressKey(key, from: .touchBar)
        case .ended, .cancelled, .failed:
            guard holding else { return }
            holding = false
            holdEnded = Date()
            controller.releaseKey()
        default: break
        }
    }

    @objc private func slide(_ item: NSSliderTouchBarItem) { controller.setBrightness(Int(item.slider.doubleValue.rounded())) }
}

private extension NSImage {
    static let touchBarKeyboardUp = NSImage.Name("NSTouchBarControlStripKeyboardBacklightUpTemplate")
}
