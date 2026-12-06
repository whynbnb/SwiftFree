import Foundation
import ServiceManagement

/// Small wrapper around `SMAppService` used by the Settings window.
///
/// The login item is owned by the system, so its status is read from
/// `SMAppService.mainApp.status` instead of being cached in `UserDefaults`.
/// This keeps the toggle honest when the user removes the item in System
/// Settings or when the app is moved to another folder.
@MainActor
enum LaunchAtLogin {
    enum State: Equatable {
        /// The app is registered and allowed to open at login.
        case enabled
        /// The app is not registered.
        case disabled
        /// Registered, but waiting for the user to allow it in System Settings.
        case requiresApproval

        var isOn: Bool { self == .enabled }
    }

    static var state: State {
        switch SMAppService.mainApp.status {
        case .enabled:
            return .enabled
        case .requiresApproval:
            return .requiresApproval
        case .notRegistered, .notFound:
            return .disabled
        @unknown default:
            return .disabled
        }
    }

    /// Registers or unregisters the main app and returns the resulting state.
    ///
    /// Registering always points the login item at the current bundle path, so
    /// the user should keep the app in a stable location (usually
    /// `/Applications`).
    @discardableResult
    static func setEnabled(_ enabled: Bool) throws -> State {
        let service = SMAppService.mainApp

        if enabled {
            if service.status != .enabled {
                try service.register()
            }
        } else if service.status != .notRegistered {
            try service.unregister()
        }

        return state
    }

    /// Opens **System Settings > General > Login Items** so the user can
    /// approve a registration that macOS is holding back.
    static func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
