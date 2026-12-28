import AppKit
import MacNKeysCore
import SwiftUI

/// Names and icons for bundle IDs, and the apps to offer in pickers.
@MainActor
final class AppDirectory: ObservableObject {
    @Published private(set) var installed: [InstalledApp] = []
    /// Goes up when names may have changed or apps may have gone missing.
    private(set) var revision = 0

    /// The icon macOS has for this is a white sheet of paper, which stands out more than any real app.
    private static let missingIcon = NSImage(size: NSSize(width: 32, height: 32), flipped: false) { bounds in
        let style = NSImage.SymbolConfiguration(pointSize: 26, weight: .regular)
            .applying(NSImage.SymbolConfiguration(paletteColors: [NSColor(Theme.textDim)]))
        guard let symbol = NSImage(systemSymbolName: "app.dashed", accessibilityDescription: nil)?
            .withSymbolConfiguration(style) else {
            return false
        }
        symbol.draw(at: NSPoint(x: bounds.midX - symbol.size.width / 2, y: bounds.midY - symbol.size.height / 2),
                    from: .zero, operation: .sourceOver, fraction: 1)
        return true
    }

    private let loadInstalled: () async -> [InstalledApp]
    private var isLoaded = false
    private var lookups: [String: InstalledApp?] = [:]
    private var icons: [String: NSImage] = [:]
    private var linkIcons: [String: NSImage?] = [:]

    init(loadInstalled: @escaping () async -> [InstalledApp] = {
        await AppCatalogService().loadInstalledApplications()
    }) {
        self.loadInstalled = loadInstalled
    }

    func load() async {
        let apps = await loadInstalled()
        lookups = [:]
        isLoaded = true
        revision += 1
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
            return Self.missingIcon
        }

        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icons[bundleID] = icon
        return icon
    }

    /// `nil` for web links, which say nothing about where they lead by showing the browser.
    func icon(forLink link: String) -> NSImage? {
        guard let url = URL(string: link), let scheme = url.scheme?.lowercased(), !["http", "https"].contains(scheme) else {
            return nil
        }

        if let icon = linkIcons[scheme] {
            return icon
        }

        let icon = NSWorkspace.shared.urlForApplication(toOpen: url).map { NSWorkspace.shared.icon(forFile: $0.path) }
        linkIcons[scheme] = .some(icon)
        return icon
    }

    func isInstalled(_ bundleID: String) -> Bool {
        app(for: bundleID) != nil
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
