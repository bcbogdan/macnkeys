import Foundation

public struct ConfigPathResolver {
    private let fileManager: FileManager
    private let homeDirectory: URL

    public init(
        fileManager: FileManager = .default,
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser
    ) {
        self.fileManager = fileManager
        self.homeDirectory = homeDirectory
    }

    /// Creates the config folder, and brings over the config from before the app was renamed if there is no other.
    public func resolveConfigURL() throws -> URL {
        let configHome = homeDirectory.appendingPathComponent(".config", isDirectory: true)
        let directory = configHome.appendingPathComponent("macnkeys", isDirectory: true)
        let configURL = directory.appendingPathComponent("config.json", isDirectory: false)

        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        try LegacyConfigMigration(fileManager: fileManager, configHome: configHome).run(to: configURL)
        return configURL
    }
}
