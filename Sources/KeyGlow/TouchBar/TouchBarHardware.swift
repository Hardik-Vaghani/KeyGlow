import Foundation

enum TouchBarHardware {
    /// Touch Bar na ho to uski screen size 0 aati hai.
    static let isPresent: Bool = {
        typealias ScreenSize = @convention(c) () -> CGSize
        guard let dfr = dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_NOW),
              let symbol = dlsym(dfr, "DFRGetScreenSize") else { return false }
        return unsafeBitCast(symbol, to: ScreenSize.self)().width > 0
    }()
}
