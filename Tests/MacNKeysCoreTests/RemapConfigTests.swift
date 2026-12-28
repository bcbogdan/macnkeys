import XCTest
@testable import MacNKeysCore

@MainActor
final class RemapConfigTests: XCTestCase {
    private let caps = RemapFixtures.remap("capsLock", "escape", id: "caps")
    private let backend = FakeKeyMappingBackend()
    private let environment = FakeRemapEnvironment()
    private let undoManager = UndoManager()

    override func setUp() async throws {
        backend.devices = [RemapFixtures.logitech]
        undoManager.groupsByEvent = false
    }

    func testRemapsRoundTripAndAreOmittedWhenEmpty() throws {
        let config = MacNKeysConfig(version: 1, shortcuts: [], remaps: [caps])
        let decoded = try JSONDecoder().decode(MacNKeysConfig.self, from: JSONEncoder().encode(config))

        XCTAssertEqual(decoded, config)
        XCTAssertFalse(String(decoding: try JSONEncoder().encode(MacNKeysConfig.defaultConfig), as: UTF8.self).contains("remaps"))
    }

    func testBadRemapDoesNotStopTheConfigFromLoading() throws {
        let store = try makeStore(#"{"version":1,"shortcuts":[],"remaps":[{"id":"x","from":"bogus","to":"a"}]}"#)
        let state = MacNKeysAppState(configStore: store)
        let controller = makeController()
        let coordinator = RemapCoordinator(appState: state, controller: controller)
        defer { coordinator.stop() }

        XCTAssertTrue(state.canEditConfig)
        XCTAssertEqual(controller.issues.map(\.kind), [.unknownKey("bogus")])
    }

    func testCoordinatorStartsOnlyAfterAValidLoadAndFollowsReloads() throws {
        let store = try makeStore("broken")
        let state = MacNKeysAppState(configStore: store)
        let coordinator = RemapCoordinator(appState: state, controller: makeController())
        XCTAssertTrue(backend.writes.isEmpty)

        try store.save(MacNKeysConfig(version: 1, shortcuts: [], remaps: [caps]))
        state.reloadConfig()
        XCTAssertEqual(backend.stored[2], [RemapFixtures.mapping("capsLock", "escape")])

        try Data("broken".utf8).write(to: store.configURL)
        state.reloadConfig()
        XCTAssertEqual(backend.stored[2], [RemapFixtures.mapping("capsLock", "escape")])

        coordinator.stop()
        XCTAssertEqual(backend.stored[2], [])
        try store.save(MacNKeysConfig(version: 1, shortcuts: [], remaps: [caps]))
        state.reloadConfig()
        XCTAssertEqual(backend.stored[2], [])
    }

    func testPausingShortcutsOrAnAppKeepsRemapsOn() throws {
        let (state, coordinator) = try makeRunning([caps])
        defer { coordinator.stop() }
        let expected = [RemapFixtures.mapping("capsLock", "escape")]

        state.pauseShortcuts()
        XCTAssertEqual(backend.stored[2], expected)
        state.resumeShortcuts()
        try state.setPaused(true, inApp: "com.a")
        state.activeApplicationDidChange(to: "com.a")
        XCTAssertEqual(backend.stored[2], expected)
    }

    func testAccessibilityChangeRefreshesTheController() throws {
        environment.isAccessibilityGranted = false
        let permission = TogglePermission()
        let store = try makeStore(remaps: [RemapFixtures.remap("cmd+escape", "leftControl")])
        let state = MacNKeysAppState(configStore: store, permissionService: permission)
        let controller = makeController()
        let coordinator = RemapCoordinator(appState: state, controller: controller)
        defer { coordinator.stop() }
        XCTAssertEqual(controller.comboState, .needsAccessibility)

        environment.isAccessibilityGranted = true
        permission.isAccessibilityGranted = true
        state.refreshPermissionState()

        XCTAssertEqual(controller.comboState, .active)
    }

    func testRemapEditsAreRefusedAfterAnExternalChange() throws {
        let store = try makeStore(remaps: [])
        let state = MacNKeysAppState(configStore: store)
        try store.save(MacNKeysConfig(version: 1, shortcuts: [.fixture()], remaps: []))

        XCTAssertFalse(state.attemptEdit { try state.saveRemap(caps) })

        XCTAssertEqual(state.editErrorMessage, ConfigError.changedOnDisk.localizedDescription)
        XCTAssertEqual(state.shortcutRules.count, 1)
        XCTAssertTrue(state.attemptEdit { try state.saveRemap(caps) })
        XCTAssertNil(state.editErrorMessage)
        XCTAssertEqual(try store.load().remaps, [caps])
    }

    func testSaveReplacesInPlaceAndToggles() throws {
        let other = RemapFixtures.remap("f1", "f2", id: "other")
        let state = MacNKeysAppState(configStore: try makeStore(remaps: [caps, other]))
        var edited = caps
        edited.to = .leftControl

        try state.saveRemap(edited, replacingID: "caps")
        try state.setRemapsEnabled(ids: ["other"], isEnabled: false)

        XCTAssertEqual(state.remaps.map(\.id), ["caps", "other"])
        XCTAssertEqual(state.remaps[0].to, .leftControl)
        XCTAssertFalse(state.remaps[1].enabled)
    }

    func testDeletingRemapsUndoesAndRedoesInPlace() throws {
        let ids = ["1", "2", "3"]
        let state = MacNKeysAppState(configStore: try makeStore(remaps: ids.map { RemapFixtures.remap("f\($0)", "f9", id: $0) }))

        try grouped { try state.deleteRemaps(ids: ["1", "3"], undoManager: undoManager) }
        XCTAssertEqual(undoManager.undoActionName, "Delete Remaps")
        undoManager.undo()
        XCTAssertEqual(state.remaps.map(\.id), ids)
        undoManager.redo()
        XCTAssertEqual(state.remaps.map(\.id), ["2"])
        undoManager.undo()
        XCTAssertEqual(state.remaps.map(\.id), ids)
    }

    func testAddedRemapsGetUniqueIDsAndUndoTogether() throws {
        let state = MacNKeysAppState(configStore: try makeStore(remaps: [caps]))

        try grouped { try state.addRemaps([caps, caps], undoManager: undoManager) }
        XCTAssertEqual(state.remaps.map(\.id), ["caps", "caps-2", "caps-3"])
        undoManager.undo()
        XCTAssertEqual(state.remaps.map(\.id), ["caps"])
    }

    func testUndoMergesWithAnExternalChange() throws {
        let store = try makeStore(remaps: [caps])
        let state = MacNKeysAppState(configStore: store)
        try grouped { try state.deleteRemaps(ids: ["caps"], undoManager: undoManager) }
        try store.save(MacNKeysConfig(version: 1, shortcuts: [.fixture(id: "external")]))

        undoManager.undo()

        XCTAssertEqual(state.remaps, [caps])
        XCTAssertEqual(state.shortcutRules.map(\.id), ["external"])
        XCTAssertNil(state.editErrorMessage)
    }

    func testDeletingShortcutsUndoesInPlaceWithANewIDWhenReused() throws {
        let store = try makeStore(remaps: [])
        try store.save(MacNKeysConfig(version: 1, shortcuts: [.fixture(id: "1"), .fixture(id: "2"), .fixture(id: "3")]))
        let state = MacNKeysAppState(configStore: store)

        try grouped { try state.deleteShortcuts(ids: ["2"], undoManager: undoManager) }
        XCTAssertEqual(state.shortcutRules.map(\.id), ["1", "3"])
        try state.saveShortcut(.fixture(id: "2", keys: "cmd+1"))
        undoManager.undo()
        XCTAssertEqual(state.shortcutRules.map(\.id), ["1", "2-2", "3", "2"])
        undoManager.redo()
        XCTAssertEqual(state.shortcutRules.map(\.id), ["1", "3", "2"])
    }

    func testRemovingAPausedAppCanBeUndone() throws {
        let state = MacNKeysAppState(configStore: try makeStore(remaps: []))
        try state.setPaused(true, inApp: "com.a")

        try grouped { try state.setPaused(false, inApp: "com.a", undoManager: undoManager) }
        XCTAssertEqual(state.pausedApps, [])
        undoManager.undo()
        XCTAssertEqual(state.pausedApps, ["com.a"])
    }

    func testPreferenceStoreRoundTrips() throws {
        let suite = "macnkeys-tests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        XCTAssertFalse(UserDefaultsRemapPreferenceStore(defaults: defaults).isRemappingOff)
        UserDefaultsRemapPreferenceStore(defaults: defaults).isRemappingOff = true
        XCTAssertTrue(UserDefaultsRemapPreferenceStore(defaults: defaults).isRemappingOff)
    }

    func testDuplicateRemapIDsAreRefusedAndTheLastRemapsStayActive() throws {
        let store = try makeStore(remaps: [caps])
        let state = MacNKeysAppState(configStore: store)
        let controller = makeController()
        let coordinator = RemapCoordinator(appState: state, controller: controller)
        defer { coordinator.stop() }
        let duplicated = """
        {"version":1,"shortcuts":[],"remaps":[
          {"id":"caps","from":"capsLock","to":"escape"},{"id":"caps","from":"f1","to":"f2"}
        ]}
        """

        try Data(duplicated.utf8).write(to: store.configURL)
        state.reloadConfig()

        XCTAssertEqual(state.configErrorMessage, ConfigError.duplicateRemapID("caps").localizedDescription)
        XCTAssertEqual(state.remaps, [caps])
        XCTAssertEqual(backend.stored[2], [RemapFixtures.mapping("capsLock", "escape")])
        XCTAssertThrowsError(try state.deleteRemaps(ids: ["caps"]))
        XCTAssertEqual(try String(contentsOf: store.configURL, encoding: .utf8), duplicated)
    }

    func testBrokenConfigAtLaunchStillUndoesACrashedRun() throws {
        let snapshots = InMemorySnapshotStore()
        makeController(snapshots: snapshots).start(remaps: [caps])
        let state = MacNKeysAppState(configStore: try makeStore("broken"))

        let coordinator = RemapCoordinator(appState: state, controller: makeController(snapshots: snapshots))
        defer { coordinator.stop() }

        XCTAssertEqual(backend.stored[2], [])
        XCTAssertNil(snapshots.snapshot)
    }

    func testAStaleDraftDoesNotOverwriteAnExternalEditOrBringBackADeletedItem() throws {
        let store = try makeStore(remaps: [caps])
        let shortcut = ShortcutRule.fixture(id: "s")
        try store.save(MacNKeysConfig(version: 1, shortcuts: [shortcut], remaps: [caps]))
        let state = MacNKeysAppState(configStore: store)
        var changed = caps
        changed.to = .leftControl
        try store.save(MacNKeysConfig(version: 1, shortcuts: [], remaps: [changed]))
        state.reloadConfig()

        XCTAssertThrowsError(try state.saveRemap(caps, replacingID: "caps", original: caps)) {
            XCTAssertEqual($0 as? ConfigError, .itemChangedOnDisk)
        }
        XCTAssertThrowsError(try state.saveShortcut(shortcut, replacingID: "s", original: shortcut)) {
            XCTAssertEqual($0 as? ConfigError, .itemChangedOnDisk)
        }
        XCTAssertEqual(try store.load(), MacNKeysConfig(version: 1, shortcuts: [], remaps: [changed]))
        XCTAssertNoThrow(try state.saveRemap(caps, replacingID: "caps", original: changed))
    }

    private func grouped(_ edit: () throws -> Void) rethrows {
        undoManager.beginUndoGrouping()
        defer { undoManager.endUndoGrouping() }
        try edit()
    }

    private func makeRunning(_ remaps: [KeyRemap]) throws -> (MacNKeysAppState, RemapCoordinator) {
        let state = MacNKeysAppState(configStore: try makeStore(remaps: remaps))
        return (state, RemapCoordinator(appState: state, controller: makeController()))
    }

    private func makeController(snapshots: InMemorySnapshotStore = InMemorySnapshotStore()) -> RemapController {
        RemapController(
            backend: backend, store: snapshots, comboBackend: FakeComboBackend(),
            monitor: FakeKeyboardMonitor(), environment: environment,
            preferences: InMemoryRemapPreferenceStore(), bootSessionID: "boot"
        )
    }

    private func makeStore(remaps: [KeyRemap]) throws -> ConfigFileStore {
        let store = try makeStore("")
        try store.save(MacNKeysConfig(version: 1, shortcuts: [], remaps: remaps))
        return store
    }

    private func makeStore(_ contents: String) throws -> ConfigFileStore {
        let url = try makeScratchDirectory().appendingPathComponent("config.json")
        try Data(contents.utf8).write(to: url)
        return ConfigFileStore(configURL: url)
    }
}

@MainActor
private final class TogglePermission: PermissionChecking {
    var isAccessibilityGranted = false
    func requestAccessibilityPermission() {}
}
