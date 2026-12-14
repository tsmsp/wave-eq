import AppKit
import ServiceManagement
import SwiftUI

/// Preferences for the application shell only. Never enables audio implicitly.
@MainActor
final class NativePreferences: ObservableObject {
    @Published private(set) var showDock = UserDefaults.standard.object(forKey: "waveeq.app.showDock.v1") as? Bool ?? true
    @Published private(set) var loginStatus: SMAppService.Status = .notRegistered
    @Published private(set) var loginError: String?
    @Published private(set) var dockError: String?

    init() { refreshLogin() }

    func refreshLogin() { loginStatus = SMAppService.mainApp.status }
    var loginEnabled: Bool { loginStatus == .enabled || loginStatus == .requiresApproval }
    var loginStatusText: String {
        switch loginStatus {
        case .enabled: return "Enabled"
        case .requiresApproval: return "Approval required in System Settings"
        case .notRegistered: return "Disabled"
        case .notFound: return "Application not found"
        @unknown default: return "Unknown"
        }
    }
    func setLogin(_ enabled: Bool) {
        loginError = nil
        do {
            if enabled {
                // Register the installed copy, not a temporary development bundle.
                let url = Bundle.main.bundleURL.standardizedFileURL
                guard url.path.hasPrefix("/Applications/") ||
                    url.path.hasPrefix(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications").path + "/") else {
                    loginError = "Install WaveEQ.app in Applications before enabling Launch at Login."
                    refreshLogin()
                    return
                }
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch { loginError = error.localizedDescription }
        refreshLogin()
    }
    func applyDockPolicy() {
        let policy: NSApplication.ActivationPolicy = showDock ? .regular : .accessory
        if NSApp.activationPolicy() != policy && !NSApp.setActivationPolicy(policy) {
            dockError = "macOS could not change Dock visibility."
        }
    }
    func setShowDock(_ value: Bool) {
        dockError = nil
        let policy: NSApplication.ActivationPolicy = value ? .regular : .accessory
        guard NSApp.setActivationPolicy(policy) else {
            dockError = "macOS could not change Dock visibility."
            return
        }
        showDock = value
        UserDefaults.standard.set(value,forKey: "waveeq.app.showDock.v1")
        NSApp.activate(ignoringOtherApps: true)
    }
}
