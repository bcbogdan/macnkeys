import ApplicationServices
import Foundation
import IOKit.hid
import IOKit.hidsystem

/// Read-only checks. Nothing here shows a permission prompt except the two `request` functions.
@MainActor
public protocol RemapEnvironment: AnyObject {
    /// Needed for the combo event tap, which changes events.
    var isAccessibilityGranted: Bool { get }
    /// Whether macOS will honour mappings that touch character keys.
    var canRemapCharacters: Bool { get }
    var usesStandardFunctionKeys: Bool { get }
    var isKarabinerRunning: Bool { get }
    /// macOS 14.2 stores mappings without applying them. Apple fixed it in 14.3.
    var hasBrokenKeyMapping: Bool { get }

    func requestAccessibility()
    func requestInputMonitoring()
}

@MainActor
public final class SystemRemapEnvironment: RemapEnvironment {
    private let karabinerDetector: KarabinerDetector
    private let permissionService: PermissionChecking

    public init(
        permissionService: PermissionChecking,
        karabinerDetector: KarabinerDetector = KarabinerDetector()
    ) {
        self.permissionService = permissionService
        self.karabinerDetector = karabinerDetector
    }

    public var isAccessibilityGranted: Bool {
        permissionService.isAccessibilityGranted
    }

    public var canRemapCharacters: Bool {
        guard #available(macOS 14.2, *) else {
            return true
        }

        return IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
    }

    public var usesStandardFunctionKeys: Bool {
        CFPreferencesCopyAppValue(
            "com.apple.keyboard.fnState" as CFString,
            kCFPreferencesAnyApplication
        ) as? Bool ?? false
    }

    public var isKarabinerRunning: Bool {
        karabinerDetector.isRunning
    }

    public var hasBrokenKeyMapping: Bool {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return version.majorVersion == 14 && version.minorVersion == 2
    }

    public func requestAccessibility() {
        permissionService.requestAccessibilityPermission()
    }

    public func requestInputMonitoring() {
        IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
    }
}
