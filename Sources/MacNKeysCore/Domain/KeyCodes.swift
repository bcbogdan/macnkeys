import AppKit
import Carbon.HIToolbox

extension Key {
    /// The key at a virtual key code, independent of layout and modifiers. `nil` for unsupported keys.
    public init?(keyCode: UInt16) {
        guard let key = KeyCodeTable.keysByCode[keyCode] else {
            return nil
        }

        self = key
    }

    /// `nil` when the key has no ANSI position, such as `.character("é")`.
    public var keyCode: UInt16? {
        KeyCodeTable.codesByKey[self]
    }
}

extension KeyChord {
    public init?(keyCode: UInt16, modifierFlags: NSEvent.ModifierFlags) {
        guard let key = Key(keyCode: keyCode) else {
            return nil
        }

        self.init(key: key, modifiers: Set(modifierFlags: modifierFlags))
    }
}

extension Set where Element == KeyModifier {
    public init(modifierFlags: NSEvent.ModifierFlags) {
        self = []
        if modifierFlags.contains(.command) { insert(.cmd) }
        if modifierFlags.contains(.option) { insert(.option) }
        if modifierFlags.contains(.control) { insert(.ctrl) }
        if modifierFlags.contains(.shift) { insert(.shift) }
    }
}

enum KeyCodeTable {
    static let codesByKey: [Key: UInt16] = entries.mapValues(UInt16.init)
    static let keysByCode = Dictionary(uniqueKeysWithValues: codesByKey.map { ($0.value, $0.key) })

    private static let entries: [Key: Int] = characters
        .merging(punctuation) { first, _ in first }
        .merging(keypad) { first, _ in first }
        .merging(functions) { first, _ in first }
        .merging(named) { first, _ in first }

    private static let characters: [Key: Int] = [
        .character("a"): kVK_ANSI_A, .character("b"): kVK_ANSI_B, .character("c"): kVK_ANSI_C,
        .character("d"): kVK_ANSI_D, .character("e"): kVK_ANSI_E, .character("f"): kVK_ANSI_F,
        .character("g"): kVK_ANSI_G, .character("h"): kVK_ANSI_H, .character("i"): kVK_ANSI_I,
        .character("j"): kVK_ANSI_J, .character("k"): kVK_ANSI_K, .character("l"): kVK_ANSI_L,
        .character("m"): kVK_ANSI_M, .character("n"): kVK_ANSI_N, .character("o"): kVK_ANSI_O,
        .character("p"): kVK_ANSI_P, .character("q"): kVK_ANSI_Q, .character("r"): kVK_ANSI_R,
        .character("s"): kVK_ANSI_S, .character("t"): kVK_ANSI_T, .character("u"): kVK_ANSI_U,
        .character("v"): kVK_ANSI_V, .character("w"): kVK_ANSI_W, .character("x"): kVK_ANSI_X,
        .character("y"): kVK_ANSI_Y, .character("z"): kVK_ANSI_Z,
        .character("0"): kVK_ANSI_0, .character("1"): kVK_ANSI_1, .character("2"): kVK_ANSI_2,
        .character("3"): kVK_ANSI_3, .character("4"): kVK_ANSI_4, .character("5"): kVK_ANSI_5,
        .character("6"): kVK_ANSI_6, .character("7"): kVK_ANSI_7, .character("8"): kVK_ANSI_8,
        .character("9"): kVK_ANSI_9
    ]

    private static let punctuation: [Key: Int] = [
        .punctuation(.minus): kVK_ANSI_Minus,
        .punctuation(.equal): kVK_ANSI_Equal,
        .punctuation(.leftBracket): kVK_ANSI_LeftBracket,
        .punctuation(.rightBracket): kVK_ANSI_RightBracket,
        .punctuation(.backslash): kVK_ANSI_Backslash,
        .punctuation(.semicolon): kVK_ANSI_Semicolon,
        .punctuation(.quote): kVK_ANSI_Quote,
        .punctuation(.comma): kVK_ANSI_Comma,
        .punctuation(.period): kVK_ANSI_Period,
        .punctuation(.slash): kVK_ANSI_Slash,
        .punctuation(.grave): kVK_ANSI_Grave,
        .punctuation(.section): kVK_ISO_Section
    ]

    private static let keypad: [Key: Int] = [
        .keypad(.zero): kVK_ANSI_Keypad0, .keypad(.one): kVK_ANSI_Keypad1,
        .keypad(.two): kVK_ANSI_Keypad2, .keypad(.three): kVK_ANSI_Keypad3,
        .keypad(.four): kVK_ANSI_Keypad4, .keypad(.five): kVK_ANSI_Keypad5,
        .keypad(.six): kVK_ANSI_Keypad6, .keypad(.seven): kVK_ANSI_Keypad7,
        .keypad(.eight): kVK_ANSI_Keypad8, .keypad(.nine): kVK_ANSI_Keypad9,
        .keypad(.decimal): kVK_ANSI_KeypadDecimal,
        .keypad(.plus): kVK_ANSI_KeypadPlus,
        .keypad(.minus): kVK_ANSI_KeypadMinus,
        .keypad(.multiply): kVK_ANSI_KeypadMultiply,
        .keypad(.divide): kVK_ANSI_KeypadDivide,
        .keypad(.equals): kVK_ANSI_KeypadEquals,
        .keypad(.enter): kVK_ANSI_KeypadEnter,
        .keypad(.clear): kVK_ANSI_KeypadClear
    ]

    private static let functions: [Key: Int] = [
        .function(1): kVK_F1, .function(2): kVK_F2, .function(3): kVK_F3, .function(4): kVK_F4,
        .function(5): kVK_F5, .function(6): kVK_F6, .function(7): kVK_F7, .function(8): kVK_F8,
        .function(9): kVK_F9, .function(10): kVK_F10, .function(11): kVK_F11, .function(12): kVK_F12,
        .function(13): kVK_F13, .function(14): kVK_F14, .function(15): kVK_F15, .function(16): kVK_F16,
        .function(17): kVK_F17, .function(18): kVK_F18, .function(19): kVK_F19, .function(20): kVK_F20
    ]

    private static let named: [Key: Int] = [
        .left: kVK_LeftArrow,
        .right: kVK_RightArrow,
        .up: kVK_UpArrow,
        .down: kVK_DownArrow,
        .home: kVK_Home,
        .end: kVK_End,
        .pageUp: kVK_PageUp,
        .pageDown: kVK_PageDown,
        .space: kVK_Space,
        .return: kVK_Return,
        .escape: kVK_Escape,
        .tab: kVK_Tab,
        .delete: kVK_Delete,
        .forwardDelete: kVK_ForwardDelete
    ]
}
