import Foundation

public struct RemapKeySection: Identifiable, Equatable, Sendable {
    public var id: RemapKeyCategory { category }
    public var category: RemapKeyCategory
    public var keys: [RemapKeyDefinition]

    /// The keys people remap most come first.
    private static let order: [RemapKeyCategory] = [
        .modifier, .editing, .function, .media, .navigation, .letter, .digit, .punctuation, .keypad
    ]

    public static func sections(of keys: [RemapKeyDefinition], matching query: String = "") -> [RemapKeySection] {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace)
        let matching = keys.filter { key in
            let text = [key.displayName, key.key.rawValue, key.category.title, aliases[key.key.rawValue] ?? ""]
                .joined(separator: " ")
                .lowercased()
            return words.allSatisfy { text.contains($0) }
        }

        return order.compactMap { category in
            let keys = matching.filter { $0.category == category }
            return keys.isEmpty ? nil : RemapKeySection(category: category, keys: keys)
        }
    }

    private static let aliases = [
        "fn": "function",
        "escape": "esc",
        "delete": "backspace",
        "returnKey": "enter",
        "leftOption": "alt",
        "rightOption": "alt",
        "leftCommand": "cmd windows",
        "rightCommand": "cmd windows",
        "leftControl": "ctrl",
        "rightControl": "ctrl",
        "graveAccent": "backtick tilde",
        "hyphen": "minus dash",
        "equalSign": "plus",
        "nonUSBackslash": "section non-us backslash"
    ]
}

extension RemapKeyCategory {
    public var title: String {
        switch self {
        case .letter: return "Letters"
        case .digit: return "Numbers"
        case .punctuation: return "Punctuation"
        case .editing: return "Editing"
        case .modifier: return "Modifiers"
        case .function: return "Function Keys"
        case .navigation: return "Navigation"
        case .keypad: return "Keypad"
        case .media: return "Media and System"
        }
    }
}
