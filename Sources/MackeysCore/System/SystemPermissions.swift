import AppKit
import Carbon
import IOKit.hid

public enum PermissionKind: String, CaseIterable, Identifiable, Sendable {
    case accessibility
    case inputMonitoring
    case spotifyAutomation

    public var id: Self { self }

    public var title: String {
        switch self {
        case .accessibility: return "Accessibility"
        case .inputMonitoring: return "Input Monitoring"
        case .spotifyAutomation: return "Automation for Spotify"
        }
    }

    public var purpose: String {
        switch self {
        case .accessibility: return "Needed to move and resize windows, and for key remaps that hold a combo."
        case .inputMonitoring: return "Needed to remap letters, numbers, punctuation and other typing keys."
        case .spotifyAutomation: return "Needed for Spotify shortcuts."
        }
    }

    var settingsURL: URL? {
        let pane: String
        switch self {
        case .accessibility: pane = "Privacy_Accessibility"
        case .inputMonitoring: pane = "Privacy_ListenEvent"
        case .spotifyAutomation: pane = "Privacy_Automation"
        }
        return URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")
    }
}

public enum PermissionStatus: Equatable, Sendable {
    case granted
    case denied
    case notRequested
    /// macOS cannot tell right now, for the given reason.
    case unknown(String)
}

@MainActor
public protocol SystemPermissions: AnyObject {
    /// Never shows a prompt.
    func status(of kind: PermissionKind) async -> PermissionStatus
    /// May show a macOS prompt, so only call it when the user asked for it.
    func request(_ kind: PermissionKind) async
    func openSettings(for kind: PermissionKind)
}

@MainActor
public final class LiveSystemPermissions: SystemPermissions {
    private nonisolated static let spotifyBundleID = "com.spotify.client"
    private let permissionService: PermissionChecking

    public init(permissionService: PermissionChecking) {
        self.permissionService = permissionService
    }

    public func status(of kind: PermissionKind) async -> PermissionStatus {
        switch kind {
        case .accessibility:
            return permissionService.isAccessibilityGranted ? .granted : .denied
        case .inputMonitoring:
            switch IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) {
            case kIOHIDAccessTypeGranted: return .granted
            case kIOHIDAccessTypeDenied: return .denied
            default: return .notRequested
            }
        case .spotifyAutomation:
            return Self.status(forAutomationResult: await Self.automationResult(asksUser: false))
        }
    }

    public func request(_ kind: PermissionKind) async {
        switch kind {
        case .accessibility:
            permissionService.requestAccessibilityPermission()
        case .inputMonitoring:
            IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
        case .spotifyAutomation:
            _ = await Self.automationResult(asksUser: true)
        }
    }

    public func openSettings(for kind: PermissionKind) {
        if let url = kind.settingsURL {
            NSWorkspace.shared.open(url)
        }
    }

    static func status(forAutomationResult status: OSStatus) -> PermissionStatus {
        switch Int(status) {
        case Int(noErr): return .granted
        case Int(errAEEventNotPermitted): return .denied
        case Int(errAEEventWouldRequireUserConsent): return .notRequested
        case Int(procNotFound): return .unknown("Open Spotify to check")
        default: return .unknown("macOS did not say (\(status))")
        }
    }

    /// Off the main thread, because it blocks until the prompt is answered.
    private static func automationResult(asksUser: Bool) async -> OSStatus {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let target = NSAppleEventDescriptor(bundleIdentifier: spotifyBundleID)
                continuation.resume(returning: AEDeterminePermissionToAutomateTarget(
                    target.aeDesc,
                    AEEventClass(typeWildCard),
                    AEEventID(typeWildCard),
                    asksUser
                ))
            }
        }
    }
}
