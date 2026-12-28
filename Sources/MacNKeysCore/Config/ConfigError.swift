import Foundation

public enum ConfigError: LocalizedError, Equatable, Sendable {
    case invalidJSON(String)
    case unsupportedVersion(Int)
    case emptyShortcutID
    case duplicateShortcutID(String)
    case duplicateRemapID(String)
    case invalidKeybinding(String)
    case emptyAppScope(String)
    case invalidAction(String)
    case invalidURL(String)
    case missingFile(String)
    case brokenSymlink(String)
    case symlinkLoop(String)
    case changedOnDisk
    case itemChangedOnDisk
    case savingBlocked(String)

    public var errorDescription: String? {
        switch self {
        case .invalidJSON(let details):
            return "Config JSON is invalid: \(details)"
        case .unsupportedVersion(let version):
            return "Config version \(version) is not supported."
        case .emptyShortcutID:
            return "Shortcut IDs cannot be empty."
        case .duplicateShortcutID(let id):
            return "Shortcut ID \"\(id)\" is used more than once."
        case .duplicateRemapID(let id):
            return "Remap ID \"\(id)\" is used more than once. Give each remap its own ID."
        case .invalidKeybinding(let id):
            return "Shortcut \"\(id)\" has an invalid keybinding."
        case .emptyAppScope(let id):
            return "Shortcut \"\(id)\" has app scope but no apps."
        case .invalidAction(let id):
            return "Shortcut \"\(id)\" has an invalid action."
        case .invalidURL(let id):
            return "Shortcut \"\(id)\" needs a full URL, such as https://example.com."
        case .missingFile(let path):
            return "The config file at \(path) is missing. Restore it, or relaunch Mac n Keys to start with an empty one."
        case .brokenSymlink(let path):
            return "The config file at \(path) is a symlink to a file that does not exist."
        case .symlinkLoop(let path):
            return "The config path \(path) contains a symlink loop."
        case .changedOnDisk:
            return "The config file was changed outside Mac n Keys, so your edit was not saved. Check the reloaded shortcuts and try again."
        case .itemChangedOnDisk:
            return "This was changed or removed outside Mac n Keys while you were editing it, so your edit was not saved. Cancel, then open it again."
        case .savingBlocked(let reason):
            return "Changes cannot be saved until the config file loads. \(reason)"
        }
    }

    static func invalidJSON(_ error: DecodingError) -> ConfigError {
        let context: DecodingError.Context
        switch error {
        case .typeMismatch(_, let value), .valueNotFound(_, let value), .keyNotFound(_, let value), .dataCorrupted(let value):
            context = value
        @unknown default:
            return .invalidJSON(error.localizedDescription)
        }

        let path = context.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue }.joined(separator: ".")
        return .invalidJSON(path.isEmpty ? context.debugDescription : "\(context.debugDescription) (at \(path))")
    }
}
