import AppKit
import MacNKeysCore

/// Names and icons for bundle IDs, and the apps to offer in pickers.
@MainActor
final class AppDirectory: ObservableObject {
    @Published private(set) var installed: [InstalledApp] = []

    private let loadInstalled: () async -> [InstalledApp]
    private var isLoaded = false
    private var lookups: [String: InstalledApp?] = [:]
    private var icons: [String: NSImage] = [:]

    init(loadInstalled: @escaping () async -> [InstalledApp] = {
        await AppCatalogService().loadInstalledApplications()
    }) {
        self.loadInstalled = loadInstalled
    }

    func load() async {
        let apps = await loadInstalled()
        lookups = [:]
        isLoaded = true
        installed = apps
    }

    func name(for bundleID: String) -> String {
        app(for: bundleID)?.name ?? bundleID
    }

    func icon(for bundleID: String) -> NSImage {
        if let icon = icons[bundleID] {
            return icon
        }

        guard let url = app(for: bundleID)?.url else {
            return NSWorkspace.shared.icon(for: .application)
        }

        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icons[bundleID] = icon
        return icon
    }

    func isMissing(_ bundleID: String) -> Bool {
        isLoaded && app(for: bundleID) == nil
    }

    func runningApps() -> [InstalledApp] {
        NSWorkspace.shared.runningApplications.compactMap { application in
            guard application.activationPolicy == .regular,
                  application.processIdentifier != ProcessInfo.processInfo.processIdentifier,
                  let bundleID = application.bundleIdentifier else {
                return nil
            }

            return InstalledApp(
                name: application.localizedName ?? bundleID,
                bundleID: bundleID,
                url: application.bundleURL
            )
        }
    }

    func app(at url: URL) -> InstalledApp? {
        guard let bundleID = Bundle(url: url)?.bundleIdentifier else {
            return nil
        }

        return InstalledApp(name: Self.name(at: url), bundleID: bundleID, url: url)
    }

    private func app(for bundleID: String) -> InstalledApp? {
        if let known = installed.first(where: { $0.bundleID == bundleID }) {
            return known
        }

        if let lookup = lookups[bundleID] {
            return lookup
        }

        let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID).map {
            InstalledApp(name: Self.name(at: $0), bundleID: bundleID, url: $0)
        }
        lookups[bundleID] = .some(app)
        return app
    }

    private static func name(at url: URL) -> String {
        let name = FileManager.default.displayName(atPath: url.path)
        return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
    }
}
