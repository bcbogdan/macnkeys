import Carbon
import Foundation

@MainActor
public final class CarbonHotkeyBackend: HotkeyBackend {
    public var onHotkeyPressed: ((KeyChord) -> Void)?

    private var registeredHotkeys: [KeyChord: EventHotKeyRef] = [:]
    private var hotkeyIDs: [UInt32: KeyChord] = [:]
    private var eventHandler: EventHandlerRef?

    public init() {
        CarbonHotkeyBackend.current = self
        installEventHandler()
    }

    deinit {
        for hotkeyRef in registeredHotkeys.values {
            UnregisterEventHotKey(hotkeyRef)
        }

        if let eventHandler {
            RemoveEventHandler(eventHandler)
        }

        if CarbonHotkeyBackend.current === self {
            CarbonHotkeyBackend.current = nil
        }
    }

    public func register(_ keyChord: KeyChord, id: UInt32) throws {
        guard registeredHotkeys[keyChord] == nil else {
            return
        }

        guard let keyCode = keyChord.key.keyCode else {
            throw HotkeyRegistryError.unsupportedKey(keyChord.key.rawValue)
        }
        let modifiers = Self.modifierFlags(for: keyChord.modifiers)
        let hotkeyID = EventHotKeyID(signature: CarbonHotkeyBackend.signature, id: id)
        var hotkeyRef: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(keyCode),
            modifiers,
            hotkeyID,
            GetApplicationEventTarget(),
            0,
            &hotkeyRef
        )

        guard status == noErr, let hotkeyRef else {
            throw HotkeyRegistryError.registrationFailed(keyChord.rawValue, status)
        }

        registeredHotkeys[keyChord] = hotkeyRef
        hotkeyIDs[id] = keyChord
    }

    public func unregister(_ keyChord: KeyChord) throws {
        guard let hotkeyRef = registeredHotkeys.removeValue(forKey: keyChord) else {
            return
        }

        let status = UnregisterEventHotKey(hotkeyRef)
        hotkeyIDs = hotkeyIDs.filter { $0.value != keyChord }

        guard status == noErr else {
            throw HotkeyRegistryError.unregistrationFailed(keyChord.rawValue, status)
        }
    }

    private func installEventHandler() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ in
                CarbonHotkeyBackend.handleHotkeyEvent(event)
                return noErr
            },
            1,
            &eventType,
            nil,
            &eventHandler
        )
    }

    private static func handleHotkeyEvent(_ event: EventRef?) {
        guard let event, let current else {
            return
        }

        var hotkeyID = EventHotKeyID()
        let status = GetEventParameter(
            event,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &hotkeyID
        )

        guard status == noErr, let keyChord = current.hotkeyIDs[hotkeyID.id] else {
            return
        }

        current.onHotkeyPressed?(keyChord)
    }

    private static func modifierFlags(for modifiers: Set<KeyModifier>) -> UInt32 {
        modifiers.reduce(UInt32(0)) { flags, modifier in
            switch modifier {
            case .cmd:
                return flags | UInt32(cmdKey)
            case .option:
                return flags | UInt32(optionKey)
            case .ctrl:
                return flags | UInt32(controlKey)
            case .shift:
                return flags | UInt32(shiftKey)
            }
        }
    }

    nonisolated(unsafe) private static weak var current: CarbonHotkeyBackend?
    private static let signature: OSType = 0x4D4B5953
}

public enum HotkeyRegistryError: LocalizedError, Equatable, Sendable {
    case unsupportedKey(String)
    case registrationFailed(String, OSStatus)
    case unregistrationFailed(String, OSStatus)

    public var errorDescription: String? {
        switch self {
        case .unsupportedKey(let key):
            return "The key \"\(key)\" cannot be used in a shortcut."
        case .registrationFailed(let keyChord, OSStatus(eventHotKeyExistsErr)):
            return "\"\(keyChord)\" is already taken by another app or by macOS. Choose different keys, or free it there."
        case .registrationFailed(let keyChord, let status):
            return "macOS did not accept \"\(keyChord)\" as a shortcut (error \(status)). Choose different keys."
        case .unregistrationFailed(let keyChord, let status):
            return "\"\(keyChord)\" could not be released (error \(status)). Relaunch Mac n Keys to free it."
        }
    }
}
