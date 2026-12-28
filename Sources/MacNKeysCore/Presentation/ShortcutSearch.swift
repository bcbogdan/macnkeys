import Foundation

/// Matches a search query against a shortcut, either as text or as keys: "linear", "⌥L", "cmd shift l".
@MainActor
struct ShortcutSearch {
    private let words: [String]
    private let chord: (modifiers: Set<KeyModifier>, key: String?)?

    init(_ query: String) {
        let separators = CharacterSet.whitespacesAndNewlines
        words = query.lowercased().components(separatedBy: separators).filter { !$0.isEmpty }
        chord = Self.chord(in: query)
    }

    func matches(text: String, keys: KeyChord) -> Bool {
        let text = text.lowercased()
        return words.allSatisfy(text.contains) || matches(keys)
    }

    private func matches(_ keys: KeyChord) -> Bool {
        guard let chord, chord.modifiers.isSubset(of: keys.modifiers) else {
            return false
        }

        guard let key = chord.key else {
            return true
        }

        let names = [KeyboardLayoutLabels.label(for: keys.key), keys.key.rawValue].map { $0.lowercased() }
        return names.contains { key.count == 1 ? $0 == key : $0.hasPrefix(key) }
    }

    /// `nil` unless the query names at least one modifier and at most one key.
    private static func chord(in query: String) -> (Set<KeyModifier>, String?)? {
        var modifiers = Set<KeyModifier>()
        var spaced = query.lowercased()
        for modifier in KeyModifier.allCases {
            spaced = spaced.replacingOccurrences(of: modifier.symbol, with: " \(modifier.rawValue) ")
        }

        var keys: [String] = []
        for token in spaced.components(separatedBy: CharacterSet(charactersIn: "+").union(.whitespacesAndNewlines))
        where !token.isEmpty {
            if let modifier = KeyModifier(name: token) {
                modifiers.insert(modifier)
            } else {
                keys.append(token)
            }
        }

        return modifiers.isEmpty || keys.count > 1 ? nil : (modifiers, keys.first)
    }
}
