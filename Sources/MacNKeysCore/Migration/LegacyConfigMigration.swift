import Foundation

/// Brings over the config of the app's old name when there is none for the new one. The old file is never changed.
struct LegacyConfigMigration {
    let fileManager: FileManager
    /// Holds one folder per app, usually `~/.config`.
    let configHome: URL

    func run(to newURL: URL) throws {
        let oldDirectory = configHome.appendingPathComponent(LegacyApp.configDirectoryName, isDirectory: true)
        let oldURL = oldDirectory.appendingPathComponent(newURL.lastPathComponent)

        guard !itemExists(at: newURL) else {
            return
        }

        if isSymlink(oldDirectory) || isSymlink(oldURL) {
            // The file is managed elsewhere, such as in a dotfiles repo. A copy would silently stop following it.
            try fileManager.createSymbolicLink(at: newURL, withDestinationURL: ResolvedConfigPath(oldURL).target)
        } else if itemExists(at: oldURL) {
            try fileManager.copyItem(at: oldURL, to: newURL)
        }
    }

    /// Unlike `fileExists`, also true for a symlink that leads nowhere.
    private func itemExists(at url: URL) -> Bool {
        (try? fileManager.attributesOfItem(atPath: url.path)) != nil
    }

    private func isSymlink(_ url: URL) -> Bool {
        (try? fileManager.destinationOfSymbolicLink(atPath: url.path)) != nil
    }
}
