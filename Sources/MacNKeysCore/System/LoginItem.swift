import Combine
import Foundation
import ServiceManagement

public enum LoginItemStatus: Equatable, Sendable {
    case enabled
    case disabled
    case requiresApproval
    case unavailable(String)
}

@MainActor
public protocol LoginItemControlling: AnyObject {
    var status: LoginItemStatus { get }
    func setEnabled(_ isEnabled: Bool) throws
    func openSettings()
}

@MainActor
public final class MainAppLoginItem: LoginItemControlling {
    private let isAppBundle: Bool

    public init(bundle: Bundle = .main) {
        isAppBundle = bundle.bundleURL.pathExtension == "app" && bundle.bundleIdentifier != nil
    }

    public var status: LoginItemStatus {
        guard isAppBundle else {
            return .unavailable("Only available when Mac n Keys runs as an installed app.")
        }

        switch SMAppService.mainApp.status {
        case .enabled: return .enabled
        case .requiresApproval: return .requiresApproval
        // Also reported for an app that was simply never registered.
        case .notRegistered, .notFound: return .disabled
        @unknown default: return .disabled
        }
    }

    public func setEnabled(_ isEnabled: Bool) throws {
        guard isAppBundle else {
            return
        }

        if isEnabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }

    public func openSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}

@MainActor
public final class LoginItemModel: ObservableObject {
    @Published public private(set) var status: LoginItemStatus
    @Published public private(set) var errorMessage: String?

    private let loginItem: LoginItemControlling

    public init(loginItem: LoginItemControlling) {
        self.loginItem = loginItem
        status = loginItem.status
    }

    /// The user can also change this in System Settings.
    public func refresh() {
        status = loginItem.status
    }

    public func setEnabled(_ isEnabled: Bool) {
        do {
            try loginItem.setEnabled(isEnabled)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        refresh()
    }

    public func openSettings() {
        loginItem.openSettings()
    }
}
