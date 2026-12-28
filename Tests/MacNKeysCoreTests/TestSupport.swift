import XCTest
@testable import MacNKeysCore

func assertThrows(
    _ operation: () async throws -> Void,
    file: StaticString = #filePath,
    line: UInt = #line,
    _ check: (Error) -> Void
) async {
    do {
        try await operation()
        XCTFail("Expected an error.", file: file, line: line)
    } catch {
        check(error)
    }
}

extension XCTestCase {
    /// Symlink-free, and removed after the test.
    func makeScratchDirectory() throws -> URL {
        let directory = URL(fileURLWithPath: "/private" + FileManager.default.temporaryDirectory.path)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        return directory
    }
}

extension ShortcutRule {
    static func fixture(
        id: String = "rule",
        enabled: Bool = true,
        keys: String = "option+l",
        scope: ShortcutScope = .global(exceptApps: []),
        action: ShortcutAction = .openApp(bundleId: "com.linear")
    ) -> ShortcutRule {
        ShortcutRule(id: id, enabled: enabled, keys: try! KeyChord(keys), scope: scope, action: action)
    }
}

@MainActor
final class RecordingHotkeyBackend: HotkeyBackend {
    var onHotkeyPressed: ((KeyChord) -> Void)?
    var rejected: Set<KeyChord> = []
    private(set) var registered: Set<KeyChord> = []

    func register(_ keyChord: KeyChord, id: UInt32) throws {
        if rejected.contains(keyChord) {
            throw HotkeyRegistryError.registrationFailed(keyChord.rawValue, -9878)
        }

        registered.insert(keyChord)
    }

    func unregister(_ keyChord: KeyChord) {
        registered.remove(keyChord)
    }
}
