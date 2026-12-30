import Foundation
import ServiceManagement

enum LoginItem {
    /// Switch ke hisaab se login item on/off. Error ho to dikhane layak message deta hai.
    static func apply(enabled: Bool) -> String? {
        // dist/ ya DMG se chalayi copy ko login item nahi banate.
        guard Bundle.main.bundlePath.hasPrefix("/Applications/") else {
            return enabled ? "Move KeyGlow to Applications to open it at login." : nil
        }
        let service = SMAppService.mainApp
        do {
            if enabled, service.status != .enabled {
                try service.register()
            } else if !enabled, service.status == .enabled || service.status == .requiresApproval {
                try service.unregister()
            }
        } catch {
            return error.localizedDescription
        }
        return enabled && service.status == .requiresApproval
            ? "Allow KeyGlow in System Settings > General > Login Items." : nil
    }

    /// macOS se poochta hai ki login par khulna sach mein set hai ya nahi.
    static var isRegistered: Bool { SMAppService.mainApp.status == .enabled }
}
