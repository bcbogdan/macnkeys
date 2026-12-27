import AppKit

/// Decides what each key press means while a shortcut is being recorded.
public struct KeyRecorder: Equatable {
    public enum Notice: Equatable {
        case unsupportedKey
        case fnNotSupported
        case needsModifier(String)
        /// Modifiers were pressed, or time passed, without a key arriving.
        case nothingReceived
        /// Another app came to the front while recording.
        case interrupted

        public var message: String {
            switch self {
            case .unsupportedKey:
                return "That key cannot be used in a shortcut."
            case .fnNotSupported:
                return "Fn (Globe) cannot be part of a shortcut. Use Control, Option or Command."
            case .needsModifier(let key):
                return "\(key) alone would block normal typing. Add Control, Option or Command."
            case .nothingReceived:
                return "Nothing received? Another app, such as Raycast, or macOS itself may already use this shortcut."
            case .interrupted:
                return "Recording stopped because another app came to the front. That app may already use this shortcut."
            }
        }
    }

    public enum Input {
        case start
        case keyDown(keyCode: UInt16, modifierFlags: NSEvent.ModifierFlags)
        case modifiersChanged(NSEvent.ModifierFlags)
        case timeout
        case stop
        case interrupt
    }

    public private(set) var isRecording = false
    public private(set) var keys: KeyChord?
    public private(set) var heldModifiers: Set<KeyModifier> = []
    public private(set) var notice: Notice?
    private var receivedKeySinceModifiers = false

    public init(keys: KeyChord? = nil) {
        self.keys = keys
    }

    @MainActor
    public mutating func handle(_ input: Input) {
        switch input {
        case .start:
            isRecording = true
            notice = nil
            heldModifiers = []
        case .stop:
            finish(notice: nil)
        case .interrupt where isRecording:
            finish(notice: .interrupted)
        case .timeout where isRecording && notice == nil:
            notice = .nothingReceived
        case .modifiersChanged(let flags) where isRecording:
            modifiersDidChange(to: Set(modifierFlags: flags))
        case .keyDown(let keyCode, let flags) where isRecording:
            receivedKeySinceModifiers = true
            keyDown(keyCode: keyCode, flags: flags)
        default:
            break
        }
    }

    private mutating func modifiersDidChange(to modifiers: Set<KeyModifier>) {
        if heldModifiers.isEmpty {
            receivedKeySinceModifiers = false
        } else if modifiers.isEmpty, !receivedKeySinceModifiers {
            notice = .nothingReceived
        }
        heldModifiers = modifiers
    }

    @MainActor
    private mutating func keyDown(keyCode: UInt16, flags: NSEvent.ModifierFlags) {
        guard let keyChord = KeyChord(keyCode: keyCode, modifierFlags: flags) else {
            notice = .unsupportedKey
            return
        }

        if keyChord.modifiers.isEmpty {
            switch keyChord.key {
            case .escape:
                return finish(notice: nil)
            case .delete, .forwardDelete:
                keys = nil
                return finish(notice: nil)
            default:
                break
            }
        }

        // macOS sets the Fn flag by itself for keys such as arrows and F1.
        if flags.contains(.function), !keyChord.key.setsFnFlag {
            notice = .fnNotSupported
            return
        }

        guard (try? KeyChordPolicy.validateForEditing(keyChord)) != nil else {
            notice = .needsModifier(KeyChordText.compact(keyChord))
            return
        }

        keys = keyChord
        finish(notice: nil)
    }

    private mutating func finish(notice: Notice?) {
        isRecording = false
        heldModifiers = []
        self.notice = notice
    }
}

private extension Key {
    var setsFnFlag: Bool {
        switch self {
        case .function, .left, .right, .up, .down, .home, .end, .pageUp, .pageDown, .forwardDelete: return true
        default: return false
        }
    }
}
