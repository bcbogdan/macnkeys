import Foundation

/// Tracks what was last loaded from the config file so an edit never overwrites contents MacNKeys has not read.
@MainActor
final class ConfigSession {
    private(set) var config: MacNKeysConfig = .defaultConfig
    private(set) var blockReason: String?

    private let store: ConfigFileStore?
    private var revision: ConfigRevision?
    private var hasLoaded = false

    init(store: ConfigFileStore?, storeError: Error?) {
        self.store = store
        self.blockReason = storeError?.localizedDescription
            ?? (store == nil ? "No config file is available." : nil)
    }

    var hasStore: Bool {
        store != nil
    }

    var canSave: Bool {
        revision != nil
    }

    func load() throws {
        guard let store else {
            return
        }

        do {
            // Recreating a file that disappears while running would drop every shortcut and could
            // get in the way of the tool that is replacing it.
            if !hasLoaded {
                try store.createDefaultConfigIfMissing()
            }

            let snapshot = try store.loadSnapshot()
            config = snapshot.config
            revision = snapshot.revision
            hasLoaded = true
            blockReason = nil
        } catch {
            revision = nil
            blockReason = error.localizedDescription
            throw error
        }
    }

    func save(_ newConfig: MacNKeysConfig) throws {
        guard let store, let revision else {
            throw ConfigError.savingBlocked(blockReason ?? "It has not been loaded yet.")
        }

        self.revision = try store.save(newConfig, replacing: revision)
        config = newConfig
    }
}
