import XCTest
@testable import MacNKeysCore

@MainActor
final class HotkeyManagementTests: XCTestCase {
    func testFailureIsReadableAndClearedOnceTheChordIsUnwanted() throws {
        let backend = RecordingHotkeyBackend()
        let chord = try KeyChord("cmd+space")
        backend.rejected = [chord]
        let registry = HotkeyRegistry(backend: backend)

        registry.refreshRegistrations(nextKeyChords: [chord])
        XCTAssertEqual(registry.registrationFailures.count, 1)
        XCTAssertTrue(registry.registrationFailures[0].message.contains("already taken"))

        registry.refreshRegistrations(nextKeyChords: [])
        XCTAssertEqual(registry.registrationFailures, [])
    }

    func testRefreshWhileRecordingAppliesAfterwards() throws {
        let backend = RecordingHotkeyBackend()
        let registry = HotkeyRegistry(backend: backend)
        registry.refreshRegistrations(nextKeyChords: [try KeyChord("cmd+1")])

        registry.beginRecording()
        registry.beginRecording()
        registry.refreshRegistrations(nextKeyChords: [try KeyChord("cmd+2")])
        XCTAssertEqual(backend.registered, [])

        registry.endRecording()
        XCTAssertEqual(backend.registered, [try KeyChord("cmd+2")])
    }

    func testDuplicateGlobalsConflictAndEarlierWins() {
        let first = ShortcutRule.fixture(id: "1", scope: .global(exceptApps: ["a"]))
        let second = ShortcutRule.fixture(id: "2")

        let conflicts = ShortcutConflictDetector.conflicts(in: [first, second])
        XCTAssertEqual(conflicts, [ShortcutConflict(winner: first, shadowed: second, kind: .duplicate, isFullyShadowed: false)])
        XCTAssertTrue(ShortcutConflictDetector.conflicts(in: [second, first])[0].isFullyShadowed)
    }

    func testAppRuleOverridesGlobalRegardlessOfOrder() {
        let global = ShortcutRule.fixture(id: "g", scope: .global(exceptApps: ["a"]))
        let app = ShortcutRule.fixture(id: "app", scope: .app(apps: ["a", "b"]))

        XCTAssertEqual(ShortcutConflictDetector.conflicts(in: [global, app]).first?.winner, app)
        XCTAssertEqual(ShortcutConflictDetector.conflicts(in: [global, app]).first?.kind, .appOverride)
        XCTAssertEqual(ShortcutConflictDetector.conflicts(in: [global, .fixture(id: "x", scope: .app(apps: ["a"]))]), [])
    }

    func testNoConflictForOtherAppsKeysOrDisabledRules() {
        let rule = ShortcutRule.fixture(id: "1", scope: .app(apps: ["a"]))

        XCTAssertEqual(ShortcutConflictDetector.conflicts(in: [
            rule,
            .fixture(id: "2", scope: .app(apps: ["b"])),
            .fixture(id: "3", keys: "cmd+1"),
            .fixture(id: "4", enabled: false)
        ]), [])
    }

    func testCandidateIgnoresTheRuleItReplacesAndKeepsItsPosition() {
        let rules = [ShortcutRule.fixture(id: "1"), .fixture(id: "2", keys: "cmd+1")]

        XCTAssertEqual(ShortcutConflictDetector.conflicts(for: rules[0], in: rules, replacingID: "1"), [])
        let edited = ShortcutRule.fixture(id: "1", keys: "cmd+1")
        XCTAssertEqual(ShortcutConflictDetector.conflicts(for: edited, in: rules, replacingID: "1").first?.winner, edited)
        XCTAssertEqual(ShortcutConflictDetector.conflicts(for: .fixture(id: "3"), in: rules).first?.winner, rules[0])
    }

    func testEditingRejectsNewUnsafeChordsButKeepsExistingOnes() throws {
        let state = try makeState([.fixture(id: "old", keys: "a")])
        XCTAssertEqual(state.configWarnings.map(\.shortcutID), ["old"])

        XCTAssertThrowsError(try state.saveShortcut(.fixture(id: "new", keys: "b")))
        XCTAssertThrowsError(try state.saveShortcut(.fixture(id: "old", keys: "b"), replacingID: "old"))
        XCTAssertNoThrow(try state.saveShortcut(.fixture(id: "old", keys: "a", action: .window(.center)), replacingID: "old"))
    }

    private func makeState(_ rules: [ShortcutRule]) throws -> MacNKeysAppState {
        let store = ConfigFileStore(configURL: try makeScratchDirectory().appendingPathComponent("config.json"))
        try store.save(MacNKeysConfig(version: 1, shortcuts: rules))
        return MacNKeysAppState(configStore: store)
    }
}
