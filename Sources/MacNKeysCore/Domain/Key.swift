import Foundation

/// A physical key, named after its position on an ANSI US keyboard.
///
/// The stored meaning is the key code, not the character: `.character("q")` is the key that types
/// "q" on a US layout, whatever the active layout prints on it. Use `KeyboardLayoutLabels` to show
/// the character the current layout produces.
public enum Key: Hashable, Sendable {
    case character(String)
    case punctuation(PunctuationKey)
    case keypad(KeypadKey)
    case function(Int)
    case left
    case right
    case up
    case down
    case home
    case end
    case pageUp
    case pageDown
    case space
    case `return`
    case escape
    case tab
    case delete
    case forwardDelete

    public static let functionKeyNumbers = 1...20

    public var rawValue: String {
        switch self {
        case .character(let character): return character
        case .punctuation(let key): return key.rawValue
        case .keypad(let key): return key.rawValue
        case .function(let number): return "f\(number)"
        case .left: return "left"
        case .right: return "right"
        case .up: return "up"
        case .down: return "down"
        case .home: return "home"
        case .end: return "end"
        case .pageUp: return "pageup"
        case .pageDown: return "pagedown"
        case .space: return "space"
        case .return: return "return"
        case .escape: return "escape"
        case .tab: return "tab"
        case .delete: return "delete"
        case .forwardDelete: return "forwarddelete"
        }
    }

    public var isFunctionKey: Bool {
        if case .function = self {
            return true
        }

        return false
    }

    /// Parses a config token. Symbols and common synonyms are accepted, `rawValue` is canonical.
    init?(token: String) {
        if let key = Self.namedKeys[token] {
            self = key
        } else if let punctuation = PunctuationKey(token: token) {
            self = .punctuation(punctuation)
        } else if let keypad = KeypadKey(rawValue: token) {
            self = .keypad(keypad)
        } else if token.count == 1,
                  let scalar = token.unicodeScalars.first,
                  CharacterSet.alphanumerics.contains(scalar) {
            self = .character(token)
        } else if token.first == "f",
                  let number = Int(token.dropFirst()),
                  Self.functionKeyNumbers.contains(number) {
            self = .function(number)
        } else {
            return nil
        }
    }

    private static let namedKeys: [String: Key] = [
        "left": .left,
        "right": .right,
        "up": .up,
        "down": .down,
        "home": .home,
        "end": .end,
        "pageup": .pageUp,
        "pagedown": .pageDown,
        "space": .space,
        "return": .return,
        "enter": .return,
        "escape": .escape,
        "esc": .escape,
        "tab": .tab,
        "delete": .delete,
        "backspace": .delete,
        "forwarddelete": .forwardDelete,
        "del": .forwardDelete
    ]
}

public enum PunctuationKey: String, CaseIterable, Hashable, Sendable {
    case minus
    case equal
    case leftBracket = "leftbracket"
    case rightBracket = "rightbracket"
    case backslash
    case semicolon
    case quote
    case comma
    case period
    case slash
    case grave
    /// The extra key on ISO keyboards.
    case section

    public var symbol: String {
        switch self {
        case .minus: return "-"
        case .equal: return "="
        case .leftBracket: return "["
        case .rightBracket: return "]"
        case .backslash: return "\\"
        case .semicolon: return ";"
        case .quote: return "'"
        case .comma: return ","
        case .period: return "."
        case .slash: return "/"
        case .grave: return "`"
        case .section: return "§"
        }
    }

    init?(token: String) {
        // "+" separates tokens, so the =/+ key can only be written by name.
        if token == "plus" {
            self = .equal
        } else if let key = PunctuationKey(rawValue: token) ?? Self.allCases.first(where: { $0.symbol == token }) {
            self = key
        } else {
            return nil
        }
    }
}

public enum KeypadKey: String, CaseIterable, Hashable, Sendable {
    case zero = "keypad0"
    case one = "keypad1"
    case two = "keypad2"
    case three = "keypad3"
    case four = "keypad4"
    case five = "keypad5"
    case six = "keypad6"
    case seven = "keypad7"
    case eight = "keypad8"
    case nine = "keypad9"
    case decimal = "keypaddecimal"
    case plus = "keypadplus"
    case minus = "keypadminus"
    case multiply = "keypadmultiply"
    case divide = "keypaddivide"
    case equals = "keypadequals"
    case enter = "keypadenter"
    case clear = "keypadclear"

    public var symbol: String {
        switch self {
        case .decimal: return "."
        case .plus: return "+"
        case .minus: return "-"
        case .multiply: return "*"
        case .divide: return "/"
        case .equals: return "="
        case .enter: return "Enter"
        case .clear: return "Clear"
        default: return String(rawValue.suffix(1))
        }
    }
}
