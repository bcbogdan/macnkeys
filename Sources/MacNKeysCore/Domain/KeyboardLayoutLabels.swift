import Carbon.HIToolbox
import Foundation

extension KeyModifier {
    public var symbol: String {
        switch self {
        case .cmd: return "⌘"
        case .option: return "⌥"
        case .ctrl: return "⌃"
        case .shift: return "⇧"
        }
    }
}

extension Key {
    /// Label for the key on a US keyboard.
    public var ansiLabel: String {
        switch self {
        case .character(let character): return character.uppercased()
        case .punctuation(let key): return key.symbol
        case .keypad(let key): return "Num \(key.symbol)"
        case .function(let number): return "F\(number)"
        case .left: return "←"
        case .right: return "→"
        case .up: return "↑"
        case .down: return "↓"
        case .home: return "Home"
        case .end: return "End"
        case .pageUp: return "Page Up"
        case .pageDown: return "Page Down"
        case .space: return "Space"
        case .return: return "Return"
        case .escape: return "Esc"
        case .tab: return "Tab"
        case .delete: return "Delete"
        case .forwardDelete: return "Fwd Delete"
        }
    }
}

private extension Key {
    /// The sign macOS uses for the key in menus, for keys whose name is long.
    var symbol: String? {
        switch self {
        case .return: return "↩"
        case .tab: return "⇥"
        case .delete: return "⌫"
        case .forwardDelete: return "⌦"
        default: return nil
        }
    }
}

/// Labels keys with what the active keyboard layout prints on them. Main actor because Text Input
/// Sources may only be used on the main thread.
@MainActor
public enum KeyboardLayoutLabels {
    public static func parts(for keyChord: KeyChord) -> [String] {
        KeyModifier.displayOrder.filter(keyChord.modifiers.contains).map(\.symbol)
            + [keyChord.key.symbol ?? label(for: keyChord.key)]
    }

    /// Changes whenever the labels may.
    public static var layoutID: String? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else {
            return nil
        }

        return Unmanaged<CFString>.fromOpaque(property).takeUnretainedValue() as String
    }

    public static func label(for key: Key) -> String {
        switch key {
        case .character, .punctuation:
            return key.keyCode.flatMap(character(forKeyCode:))?.uppercased() ?? key.ansiLabel
        default:
            return key.ansiLabel
        }
    }

    private static func character(forKeyCode keyCode: UInt16) -> String? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else {
            return nil
        }

        let layoutData = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        var deadKeyState: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)

        let status = layoutData.withUnsafeBytes { buffer -> OSStatus in
            guard let layout = buffer.bindMemory(to: UCKeyboardLayout.self).baseAddress else {
                return OSStatus(paramErr)
            }

            return UCKeyTranslate(
                layout,
                keyCode,
                UInt16(kUCKeyActionDisplay),
                0,
                UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysMask),
                &deadKeyState,
                characters.count,
                &length,
                &characters
            )
        }

        let label = String(utf16CodeUnits: characters, count: length)
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters))
        return status == noErr && !label.isEmpty ? label : nil
    }
}
