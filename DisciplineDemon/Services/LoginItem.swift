import Foundation
import ServiceManagement

/// "Open at login", using the system's login items.
enum LoginItem {
    static let didSetDefaultKey = "didSetLoginDefault"

    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    static func set(_ on: Bool) throws {
        if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
    }

    /// Turns it on once, the first time the installed app runs (not for builds run from Xcode).
    static func applyDefaultOnce(_ defaults: UserDefaults = .standard) {
        guard Bundle.main.bundlePath.hasPrefix("/Applications/"), !defaults.bool(forKey: didSetDefaultKey) else { return }
        defaults.set(true, forKey: didSetDefaultKey)
        try? set(true)
    }
}
