import AppKit
import Foundation

public struct InstalledApp: Identifiable, Equatable, Sendable {
    public var id: String { bundleID }
    public var name: String
    public var bundleID: String
    public var url: URL?

    public init(name: String, bundleID: String, url: URL? = nil) {
        self.name = name
        self.bundleID = bundleID
        self.url = url
    }
}

public struct AppCatalogService: Sendable {
    /// Apps that live outside the usual folders: Finder in CoreServices, Safari on its own system volume.
    private static let systemBundleIDs = ["com.apple.finder", "com.apple.Safari"]

    private let directories: [URL]
    private let additionalBundleIDs: [String]

    public init() {
        self.init(
            directories: [
                URL(filePath: "/Applications", directoryHint: .isDirectory),
                URL(filePath: "/System/Applications", directoryHint: .isDirectory),
                FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
            ],
            additionalBundleIDs: Self.systemBundleIDs
        )
    }

    init(directories: [URL], additionalBundleIDs: [String]) {
        self.directories = directories
        self.additionalBundleIDs = additionalBundleIDs
    }

    public func loadInstalledApplications() async -> [InstalledApp] {
        await Task.detached(priority: .userInitiated) { installedApplications() }.value
    }

    /// Reads every app bundle from disk. Use `loadInstalledApplications()` from the main thread.
    public func installedApplications() -> [InstalledApp] {
        let additionalURLs = additionalBundleIDs.compactMap {
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0)
        }
        let apps = (additionalURLs + directories.flatMap(applicationURLs(in:))).compactMap(Self.app(at:))

        return Dictionary(apps.map { ($0.bundleID, $0) }, uniquingKeysWith: { first, _ in first })
            .values
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func applicationURLs(in directory: URL) -> [URL] {
        let enumerator = FileManager.default.enumerator(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        )
        return enumerator?.compactMap { $0 as? URL }.filter { $0.pathExtension == "app" } ?? []
    }

    private static func app(at url: URL) -> InstalledApp? {
        guard let bundle = Bundle(url: url), let bundleID = bundle.bundleIdentifier else {
            return nil
        }

        let name = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? url.deletingPathExtension().lastPathComponent
        return InstalledApp(name: name, bundleID: bundleID, url: url)
    }
}
