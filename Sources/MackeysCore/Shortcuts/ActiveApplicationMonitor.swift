import AppKit
import Combine

public struct ActiveApplicationInfo {
    public var name: String
    public var bundleID: String?
    public var icon: NSImage?
    /// True for Mackeys itself. Not derived from the bundle ID, which an unbundled build lacks.
    public var isMackeys: Bool

    public init(name: String, bundleID: String?, icon: NSImage?, isMackeys: Bool = false) {
        self.name = name
        self.bundleID = bundleID
        self.icon = icon
        self.isMackeys = isMackeys
    }
}

@MainActor
public final class ActiveApplicationMonitor: NSObject, ObservableObject {
    @Published public private(set) var activeApplicationInfo: ActiveApplicationInfo?
    /// The last active app other than Mackeys.
    @Published public private(set) var lastExternalApplicationInfo: ActiveApplicationInfo?

    public var activeBundleID: String? {
        activeApplicationInfo?.bundleID
    }

    private let notificationCenter: NotificationCenter
    private let ownProcessID: pid_t

    public override convenience init() {
        let workspace = NSWorkspace.shared
        self.init(
            notificationCenter: workspace.notificationCenter,
            frontmostApplication: workspace.frontmostApplication,
            menuBarOwningApplication: workspace.menuBarOwningApplication,
            ownProcessID: ProcessInfo.processInfo.processIdentifier
        )
    }

    init(
        notificationCenter: NotificationCenter,
        frontmostApplication: NSRunningApplication?,
        menuBarOwningApplication: NSRunningApplication?,
        ownProcessID: pid_t
    ) {
        self.notificationCenter = notificationCenter
        self.ownProcessID = ownProcessID
        super.init()

        // Mackeys can be frontmost while launching. The menu bar still belongs to the previous app then.
        menuBarOwningApplication.map(updateLastExternalApplication(with:))
        frontmostApplication.map(applicationDidActivate(_:))

        notificationCenter.addObserver(
            self,
            selector: #selector(handleActivation(_:)),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
    }

    deinit {
        notificationCenter.removeObserver(self)
    }

    @objc private func handleActivation(_ notification: Notification) {
        guard let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
            activeApplicationInfo = nil
            return
        }

        applicationDidActivate(application)
    }

    private func applicationDidActivate(_ application: NSRunningApplication) {
        updateLastExternalApplication(with: application)
        activeApplicationInfo = info(for: application)
    }

    private func updateLastExternalApplication(with application: NSRunningApplication) {
        let info = info(for: application)
        if !info.isMackeys, info.bundleID != nil {
            lastExternalApplicationInfo = info
        }
    }

    private func info(for application: NSRunningApplication) -> ActiveApplicationInfo {
        ActiveApplicationInfo(
            name: application.localizedName ?? application.bundleIdentifier ?? "Unknown App",
            bundleID: application.bundleIdentifier,
            icon: application.icon,
            isMackeys: application.processIdentifier == ownProcessID
        )
    }
}
