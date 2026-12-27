/// Ways to write a chord for people: spoken by VoiceOver, or typed into the search field.
@MainActor
public enum KeyChordText {
    public static func compact(_ keyChord: KeyChord) -> String {
        KeyboardLayoutLabels.parts(for: keyChord).joined()
    }

    public static func spoken(_ keyChord: KeyChord) -> String {
        let modifiers = KeyModifier.displayOrder.filter(keyChord.modifiers.contains).map(\.displayName)
        return (modifiers + [spokenKey(keyChord.key)]).joined(separator: " ")
    }

    private static func spokenKey(_ key: Key) -> String {
        switch key {
        case .left: return "Left Arrow"
        case .right: return "Right Arrow"
        case .up: return "Up Arrow"
        case .down: return "Down Arrow"
        case .escape: return "Escape"
        case .forwardDelete: return "Forward Delete"
        case .keypad(let keypadKey): return "Keypad \(keypadKey.symbol)"
        default: return KeyboardLayoutLabels.label(for: key)
        }
    }
}
