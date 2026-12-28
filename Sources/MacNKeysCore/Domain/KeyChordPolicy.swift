import Foundation

/// Rules for chords chosen in the editor. Config files that break them still load, with a warning.
public enum KeyChordPolicy {
    public static func validateForEditing(_ keyChord: KeyChord) throws {
        guard keyChord.key.isFunctionKey || !keyChord.modifiers.isDisjoint(with: [.cmd, .option, .ctrl]) else {
            throw KeyChordPolicyError.needsModifier(keyChord)
        }
    }
}

public enum KeyChordPolicyError: LocalizedError, Equatable, Sendable {
    case needsModifier(KeyChord)

    public var errorDescription: String? {
        switch self {
        case .needsModifier(let keyChord):
            return "\"\(keyChord.rawValue)\" would block normal typing. Add Command, Option or Control, or use a function key."
        }
    }
}
