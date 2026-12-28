import XCTest
@testable import MacNKeysCore

@MainActor
final class KeyMappingSessionTests: XCTestCase {
    private let backend = FakeKeyMappingBackend()
    private let store = InMemorySnapshotStore()
    private let id: UInt64 = 1
    private let foreign = RemapFixtures.mapping("f13", "f14")
    private let capsToF18 = RemapFixtures.mapping("capsLock", "f18")
    private let capsToControl = RemapFixtures.mapping("capsLock", "leftControl")
    private let graveMapping = RemapFixtures.mapping("nonUSBackslash", "graveAccent")

    override func setUp() async throws {
        backend.devices = [RemapFixtures.builtIn()]
    }

    private func makeSession(boot: String = "boot") -> KeyMappingSession {
        KeyMappingSession(backend: backend, store: store, bootSessionID: boot)
    }

    func testKeepsForeignMappingsAndRestoresThem() throws {
        backend.stored[id] = [foreign]
        let session = makeSession()

        _ = try session.apply([capsToF18], to: id, canRemapCharacters: true)
        XCTAssertEqual(Set(backend.stored[id] ?? []), [foreign, capsToF18])

        _ = try session.apply([capsToControl], to: id, canRemapCharacters: true)
        XCTAssertEqual(Set(backend.stored[id] ?? []), [foreign, capsToControl])

        XCTAssertTrue(session.restoreAll(canRemapCharacters: true).isEmpty)
        XCTAssertEqual(backend.stored[id], [foreign])
        XCTAssertNil(store.snapshot)
    }

    func testOwnRuleOverridesForeignOneForTheSameKeyUntilRestored() throws {
        backend.stored[id] = [capsToControl]
        let session = makeSession()
        _ = try session.apply([capsToF18], to: id, canRemapCharacters: true)
        XCTAssertEqual(backend.stored[id], [capsToF18])
        _ = try session.apply([], to: id, canRemapCharacters: true)
        XCTAssertEqual(backend.stored[id], [capsToControl])
    }

    func testDoesNotTouchAKeyboardWithoutRules() throws {
        backend.stored[id] = [foreign]
        _ = try makeSession().apply([], to: id, canRemapCharacters: true)
        XCTAssertTrue(backend.writes.isEmpty)
    }

    func testSnapshotIsSavedBeforeTheKeyboardChanges() throws {
        var snapshotAtWrite: KeyMappingSnapshot?
        backend.onWrite = { [store] in snapshotAtWrite = store.snapshot }
        _ = try makeSession().apply([capsToF18], to: id, canRemapCharacters: true)
        XCTAssertEqual(snapshotAtWrite?.records.first?.applied, [[capsToF18]])
    }

    func testNothingIsAppliedWhenTheSnapshotCannotBeSaved() {
        store.saveError = CocoaError(.fileWriteNoPermission)
        XCTAssertThrowsError(try makeSession().apply([capsToF18], to: id, canRemapCharacters: true))
        XCTAssertTrue(backend.writes.isEmpty)
    }

    func testRecoversAfterACrash() throws {
        backend.stored[id] = [foreign]
        _ = try makeSession().apply([capsToF18], to: id, canRemapCharacters: true)

        try makeSession().recover(canRemapCharacters: true)

        XCTAssertEqual(backend.stored[id], [foreign])
        XCTAssertNil(store.snapshot)
    }

    func testRecoversFromACrashWhileReplacingAMapping() throws {
        store.snapshot = KeyMappingSnapshot(bootSessionID: "boot", records: [
            .init(registryID: id, original: [foreign], applied: [[capsToF18], [capsToControl]])
        ])

        for leftover in [capsToF18, capsToControl] {
            let snapshot = store.snapshot
            backend.stored[id] = [leftover]
            try makeSession().recover(canRemapCharacters: true)
            XCTAssertEqual(backend.stored[id], [foreign])
            store.snapshot = snapshot
        }
    }

    func testRecoveryLeavesMappingsFromOtherToolsAlone() throws {
        _ = try makeSession().apply([capsToF18], to: id, canRemapCharacters: true)
        backend.stored[id] = [foreign]
        try makeSession().recover(canRemapCharacters: true)
        XCTAssertEqual(backend.stored[id], [foreign])
    }

    func testSnapshotFromAnotherBootIsDiscarded() throws {
        _ = try makeSession(boot: "old").apply([capsToF18], to: id, canRemapCharacters: true)
        let writes = backend.writes.count
        try makeSession(boot: "new").recover(canRemapCharacters: true)
        XCTAssertEqual(backend.writes.count, writes)
        XCTAssertNil(store.snapshot)
    }

    func testUnpluggedKeyboardDoesNotBlockRestore() throws {
        let session = makeSession()
        _ = try session.apply([capsToF18], to: id, canRemapCharacters: true)
        backend.devices = []
        XCTAssertTrue(session.restoreAll(canRemapCharacters: true).isEmpty)
        XCTAssertNil(store.snapshot)
    }

    func testFailedRestoreKeepsTheSnapshotForNextTime() throws {
        let session = makeSession()
        _ = try session.apply([capsToF18], to: id, canRemapCharacters: true)
        backend.rejectedIDs = [id]
        XCTAssertEqual(session.restoreAll(canRemapCharacters: true).count, 1)
        XCTAssertNotNil(store.snapshot)
    }

    func testWithholdsCharacterKeysWithoutPermission() throws {
        let withheld = try makeSession().apply([capsToF18, graveMapping], to: id, canRemapCharacters: false)
        XCTAssertEqual(withheld, [graveMapping])
        XCTAssertEqual(backend.stored[id], [capsToF18])
    }

    func testForeignCharacterMappingWithoutPermissionIsLeftIntact() {
        backend.stored[id] = [graveMapping]
        XCTAssertThrowsError(try makeSession().apply([capsToF18], to: id, canRemapCharacters: false)) { error in
            XCTAssertEqual(error as? KeyMappingError, .inputMonitoringRequired)
        }
        XCTAssertEqual(backend.stored[id], [graveMapping])
    }

    func testFileStoreRoundTrip() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileStore = FileKeyMappingSnapshotStore(url: directory.appendingPathComponent("a/snapshot.json"))
        let snapshot = KeyMappingSnapshot(bootSessionID: "boot", records: [
            .init(registryID: .max, original: [foreign], applied: [[capsToF18]])
        ])

        XCTAssertNil(try fileStore.load())
        try fileStore.save(snapshot)
        XCTAssertEqual(try fileStore.load(), snapshot)
        try fileStore.save(nil)
        XCTAssertNil(try fileStore.load())
    }
}
