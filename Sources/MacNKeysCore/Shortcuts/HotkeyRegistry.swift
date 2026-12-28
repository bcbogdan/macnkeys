import Combine
import Foundation

@MainActor
public protocol HotkeyBackend: AnyObject {
    var onHotkeyPressed: ((KeyChord) -> Void)? { get set }

    func register(_ keyChord: KeyChord, id: UInt32) throws
    func unregister(_ keyChord: KeyChord) throws
}

public struct HotkeyRegistrationDiff: Equatable, Sendable {
    public var toRegister: Set<KeyChord>
    public var toUnregister: Set<KeyChord>
    public var unchanged: Set<KeyChord>

    public init(toRegister: Set<KeyChord>, toUnregister: Set<KeyChord>, unchanged: Set<KeyChord>) {
        self.toRegister = toRegister
        self.toUnregister = toUnregister
        self.unchanged = unchanged
    }

    public static func calculate(current: Set<KeyChord>, next: Set<KeyChord>) -> HotkeyRegistrationDiff {
        HotkeyRegistrationDiff(
            toRegister: next.subtracting(current),
            toUnregister: current.subtracting(next),
            unchanged: current.intersection(next)
        )
    }
}

public struct HotkeyRegistrationFailure: Equatable, Identifiable, Sendable {
    public var id: String { keyChord.rawValue }
    public var keyChord: KeyChord
    public var message: String

    public init(keyChord: KeyChord, message: String) {
        self.keyChord = keyChord
        self.message = message
    }
}

@MainActor
public final class HotkeyRegistry: ObservableObject {
    @Published public private(set) var registeredKeyChords: Set<KeyChord> = []
    @Published public private(set) var registrationFailures: [HotkeyRegistrationFailure] = []
    @Published public private(set) var isRecording = false

    private let backend: HotkeyBackend
    private var nextHotkeyID: UInt32 = 1
    private var wantedKeyChords: Set<KeyChord> = []

    public var onHotkeyPressed: ((KeyChord) -> Void)?

    public init(backend: HotkeyBackend) {
        self.backend = backend
        self.backend.onHotkeyPressed = { [weak self] keyChord in
            self?.onHotkeyPressed?(keyChord)
        }
    }

    public func refreshRegistrations(nextKeyChords: Set<KeyChord>) {
        wantedKeyChords = nextKeyChords
        applyRegistrations()
    }

    /// Releases every hotkey so a key recorder can receive the chords. Refreshes made while
    /// recording take effect in `endRecording()`.
    public func beginRecording() {
        guard !isRecording else {
            return
        }

        isRecording = true
        applyRegistrations()
    }

    public func endRecording() {
        guard isRecording else {
            return
        }

        isRecording = false
        applyRegistrations()
    }

    private func applyRegistrations() {
        let next = isRecording ? [] : wantedKeyChords
        let diff = HotkeyRegistrationDiff.calculate(current: registeredKeyChords, next: next)
        var registered = registeredKeyChords
        var failures: [HotkeyRegistrationFailure] = []

        for keyChord in diff.toUnregister {
            do {
                try backend.unregister(keyChord)
                registered.remove(keyChord)
            } catch {
                failures.append(HotkeyRegistrationFailure(keyChord: keyChord, message: error.localizedDescription))
            }
        }

        for keyChord in diff.toRegister.sorted(by: { $0.rawValue < $1.rawValue }) {
            do {
                try backend.register(keyChord, id: nextHotkeyID)
                nextHotkeyID += 1
                registered.insert(keyChord)
            } catch {
                failures.append(HotkeyRegistrationFailure(keyChord: keyChord, message: error.localizedDescription))
            }
        }

        registeredKeyChords = registered
        if registrationFailures != failures {
            registrationFailures = failures
        }
    }
}
