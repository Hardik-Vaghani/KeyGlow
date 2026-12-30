import Foundation

/// Percent (0-100) aur hardware ki raw value ke beech conversion.
/// Hardware 0 = off, aur on hone par minRaw...maxRaw (is Mac par 32...512) leta hai.
enum BrightnessFormatter {

    static func percentToRaw(_ percent: Int, minRaw: Int = 32, maxRaw: Int) -> Int {
        let p = min(max(percent, 0), 100)
        guard p > 0, maxRaw > minRaw else { return 0 }
        return minRaw + Int((Double(p - 1) / 99.0 * Double(maxRaw - minRaw)).rounded())
    }

    static func rawToPercent(_ raw: Int, minRaw: Int = 32, maxRaw: Int) -> Int {
        guard raw > 0, maxRaw > minRaw else { return 0 }
        let r = min(max(raw, minRaw), maxRaw)
        return 1 + Int((Double(r - minRaw) / Double(maxRaw - minRaw) * 99.0).rounded())
    }
}
