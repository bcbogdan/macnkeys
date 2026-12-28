import Foundation

public struct KeyChord: Codable, Hashable, Sendable {
    public var key: Key
    public var modifiers: Set<KeyModifier>

    public init(key: Key, modifiers: Set<KeyModifier>) {
        self.key = key
        self.modifiers = modifiers
    }

    public init(_ string: String) throws {
        self = try KeyChordParser.parse(string)
    }

    public var rawValue: String {
        (KeyModifier.canonicalOrder.filter { modifiers.contains($0) }.map(\.rawValue) + [key.rawValue])
            .joined(separator: "+")
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let string = try container.decode(String.self)
        self = try KeyChordParser.parse(string)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

public enum KeyModifier: String, CaseIterable, Hashable, Sendable {
    case cmd
    case option
    case ctrl
    case shift

    /// The order used in config files.
    public static let canonicalOrder: [KeyModifier] = [.cmd, .option, .ctrl, .shift]
    /// The order Apple uses in menus: ⌃⌥⇧⌘.
    public static let displayOrder: [KeyModifier] = [.ctrl, .option, .shift, .cmd]

    init?(name: String) {
        switch name {
        case "cmd", "command": self = .cmd
        case "option", "opt", "alt": self = .option
        case "ctrl", "control": self = .ctrl
        case "shift": self = .shift
        default: return nil
        }
    }

    public var displayName: String {
        switch self {
        case .cmd: return "Command"
        case .option: return "Option"
        case .ctrl: return "Control"
        case .shift: return "Shift"
        }
    }
}

public enum KeyChordParseError: LocalizedError, Equatable, Sendable {
    case empty
    case missingBaseKey
    case unknownModifier(String)
    case duplicateModifier(String)
    case repeatedKey
    case unsupportedKey(String)

    public var errorDescription: String? {
        switch self {
        case .empty:
            return "Keybinding cannot be empty."
        case .missingBaseKey:
            return "Keybinding is missing a base key."
        case .unknownModifier(let token):
            return "\"\(token)\" is not a supported modifier."
        case .duplicateModifier(let token):
            return "Modifier \"\(token)\" appears more than once."
        case .repeatedKey:
            return "Keybinding can only contain one base key."
        case .unsupportedKey(let token):
            return "\"\(token)\" is not a supported key."
        }
    }
}

public enum KeyChordParser {
    public static func parse(_ string: String) throws -> KeyChord {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw KeyChordParseError.empty
        }

        let tokens = trimmed
            .split(separator: "+", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }

        guard !tokens.contains("") else {
            throw KeyChordParseError.missingBaseKey
        }

        var modifiers = Set<KeyModifier>()
        var baseKey: Key?

        for (index, token) in tokens.enumerated() {
            if let modifier = KeyModifier(name: token) {
                guard baseKey == nil else {
                    throw KeyChordParseError.repeatedKey
                }

                guard modifiers.insert(modifier).inserted else {
                    throw KeyChordParseError.duplicateModifier(token)
                }

                continue
            }

            guard let parsedKey = Key(token: token) else {
                if baseKey == nil && index < tokens.index(before: tokens.endIndex) {
                    throw KeyChordParseError.unknownModifier(token)
                }

                throw KeyChordParseError.unsupportedKey(token)
            }

            guard baseKey == nil else {
                throw KeyChordParseError.repeatedKey
            }

            baseKey = parsedKey
        }

        guard let baseKey else {
            throw KeyChordParseError.missingBaseKey
        }

        return KeyChord(key: baseKey, modifiers: modifiers)
    }
}
