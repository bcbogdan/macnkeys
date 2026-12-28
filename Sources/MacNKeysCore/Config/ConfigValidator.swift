import Foundation

public struct ConfigValidator: Sendable {
    public init() {}

    public func validate(_ config: MacNKeysConfig) throws {
        guard config.version == 1 else {
            throw ConfigError.unsupportedVersion(config.version)
        }

        var seenIDs = Set<String>()

        for shortcut in config.shortcuts {
            let id = shortcut.id.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !id.isEmpty else {
                throw ConfigError.emptyShortcutID
            }

            guard seenIDs.insert(shortcut.id).inserted else {
                throw ConfigError.duplicateShortcutID(shortcut.id)
            }

            guard !shortcut.keys.rawValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw ConfigError.invalidKeybinding(shortcut.id)
            }

            try validate(scope: shortcut.scope, shortcutID: shortcut.id)
            try validate(action: shortcut.action, shortcutID: shortcut.id)
        }

        // The list and every edit find a remap by its ID, so with duplicates an edit could hit the wrong one.
        var seenRemapIDs = Set<String>()
        for remap in config.remaps where !seenRemapIDs.insert(remap.id).inserted {
            throw ConfigError.duplicateRemapID(remap.id)
        }
    }

    /// Problems worth showing that do not stop the config from loading.
    public func warnings(for config: MacNKeysConfig) -> [ConfigWarning] {
        config.shortcuts.compactMap { shortcut in
            do {
                try KeyChordPolicy.validateForEditing(shortcut.keys)
                return nil
            } catch {
                return ConfigWarning(shortcutID: shortcut.id, message: error.localizedDescription)
            }
        }
    }

    private func validate(scope: ShortcutScope, shortcutID: String) throws {
        switch scope {
        case .global:
            return
        case .app(let apps):
            guard !apps.isEmpty else {
                throw ConfigError.emptyAppScope(shortcutID)
            }
        }
    }

    private func validate(action: ShortcutAction, shortcutID: String) throws {
        switch action {
        case .openApp(let bundleID, _):
            guard !bundleID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw ConfigError.invalidAction(shortcutID)
            }
        case .openURL(let string, _):
            guard URLActionParser.url(from: string) != nil else {
                throw ConfigError.invalidURL(shortcutID)
            }
        case .window, .spotify, .system:
            return
        }
    }
}

public struct ConfigWarning: Equatable, Identifiable, Sendable {
    public var id: String { shortcutID }
    public var shortcutID: String
    public var message: String

    public init(shortcutID: String, message: String) {
        self.shortcutID = shortcutID
        self.message = message
    }
}
