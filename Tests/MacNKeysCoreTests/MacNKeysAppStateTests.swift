import XCTest
@testable import MacNKeysCore

@MainActor
final class MacNKeysAppStateTests: XCTestCase {
    func testInitialStateHasNoShortcuts() {
        let state = MacNKeysAppState()

        XCTAssertTrue(state.isShortcutsEnabled)
        XCTAssertEqual(state.activeShortcutCount, 0)
        XCTAssertEqual(state.shortcutRules, [])
        XCTAssertNil(state.configErrorMessage)
        XCTAssertNil(state.activeBundleID)
        XCTAssertEqual(state.activeApplicationName, "Unknown App")
        XCTAssertNil(state.actionErrorMessage)
        XCTAssertFalse(state.isAccessibilityPermissionGranted)
    }

    func testReloadValidConfigUpdatesShortcuts() throws {
        let configURL = try makeTemporaryConfigURL()
        let store = ConfigFileStore(configURL: configURL)
        try store.save(.sample)

        let state = MacNKeysAppState(configStore: store)

        XCTAssertEqual(state.shortcutRules.count, 1)
        XCTAssertEqual(state.shortcutRules.first?.id, "open-linear")
        XCTAssertEqual(state.shortcutRules.first?.keys.rawValue, "option+l")
        XCTAssertNil(state.configErrorMessage)
    }

    func testReloadInvalidConfigKeepsLastValidShortcuts() throws {
        let configURL = try makeTemporaryConfigURL()
        let store = ConfigFileStore(configURL: configURL)
        try store.save(.sample)
        let state = MacNKeysAppState(configStore: store)
        try "not json".write(to: configURL, atomically: true, encoding: .utf8)

        state.reloadConfig()

        XCTAssertEqual(state.shortcutRules.count, 1)
        XCTAssertEqual(state.shortcutRules.first?.id, "open-linear")
        XCTAssertNotNil(state.configErrorMessage)
    }

    func testActiveApplicationBundleIDCanBeInjected() {
        let state = MacNKeysAppState()

        state.activeApplicationDidChange(to: "com.apple.finder")

        XCTAssertEqual(state.activeBundleID, "com.apple.finder")
        XCTAssertEqual(state.activeApplicationName, "com.apple.finder")
    }

    func testActiveApplicationInfoCanBeInjected() {
        let state = MacNKeysAppState()

        state.activeApplicationDidChange(to: ActiveApplicationInfo(name: "Finder", bundleID: "com.apple.finder", icon: nil))

        XCTAssertEqual(state.activeBundleID, "com.apple.finder")
        XCTAssertEqual(state.activeApplicationName, "Finder")
    }

    func testActiveApplicationBundleIDCanChangeRapidly() {
        let state = MacNKeysAppState()

        state.activeApplicationDidChange(to: "com.apple.finder")
        state.activeApplicationDidChange(to: "com.apple.Terminal")
        state.activeApplicationDidChange(to: "com.apple.Safari")

        XCTAssertEqual(state.activeBundleID, "com.apple.Safari")
    }

    func testNilActiveApplicationBundleIDDoesNotCrashConsumers() {
        let state = MacNKeysAppState()
        state.activeApplicationDidChange(to: "com.apple.finder")

        state.activeApplicationDidChange(to: nil as String?)

        XCTAssertNil(state.activeBundleID)
    }

    func testActiveAppChangeRefreshesHotkeyRegistrations() throws {
        let configURL = try makeTemporaryConfigURL()
        let store = ConfigFileStore(configURL: configURL)
        try store.save(.terminalSpecific)
        let backend = AppStateFakeHotkeyBackend()
        let registry = HotkeyRegistry(backend: backend)
        let state = MacNKeysAppState(configStore: store, hotkeyRegistry: registry)

        state.activeApplicationDidChange(to: "com.apple.finder")
        XCTAssertEqual(registry.registeredKeyChords, [])

        state.activeApplicationDidChange(to: "com.apple.Terminal")
        XCTAssertEqual(registry.registeredKeyChords, [try KeyChord("option+l")])
        XCTAssertEqual(state.activeShortcutCount, 1)
    }

    func testGlobalDisableUnregistersHotkeysWithoutMutatingConfig() throws {
        let configURL = try makeTemporaryConfigURL()
        let store = ConfigFileStore(configURL: configURL)
        try store.save(.sample)
        let registry = HotkeyRegistry(backend: AppStateFakeHotkeyBackend())
        let state = MacNKeysAppState(configStore: store, hotkeyRegistry: registry)
        state.activeApplicationDidChange(to: "com.apple.finder")
        XCTAssertEqual(registry.registeredKeyChords, [try KeyChord("option+l")])

        state.pauseShortcuts()

        XCTAssertFalse(state.isShortcutsEnabled)
        XCTAssertEqual(state.activeShortcutCount, 0)
        XCTAssertEqual(registry.registeredKeyChords, [])
        XCTAssertEqual(try store.load(), .sample)
    }

    func testGlobalEnableReregistersActiveHotkeys() throws {
        let configURL = try makeTemporaryConfigURL()
        let store = ConfigFileStore(configURL: configURL)
        try store.save(.sample)
        let registry = HotkeyRegistry(backend: AppStateFakeHotkeyBackend())
        let state = MacNKeysAppState(configStore: store, hotkeyRegistry: registry)
        state.activeApplicationDidChange(to: "com.apple.finder")
        state.pauseShortcuts()

        state.resumeShortcuts()

        XCTAssertTrue(state.isShortcutsEnabled)
        XCTAssertEqual(state.activeShortcutCount, 1)
        XCTAssertEqual(registry.registeredKeyChords, [try KeyChord("option+l")])
    }

    func testInvalidReloadKeepsExistingHotkeyRegistrations() throws {
        let configURL = try makeTemporaryConfigURL()
        let store = ConfigFileStore(configURL: configURL)
        try store.save(.sample)
        let backend = AppStateFakeHotkeyBackend()
        let registry = HotkeyRegistry(backend: backend)
        let state = MacNKeysAppState(configStore: store, hotkeyRegistry: registry)
        state.activeApplicationDidChange(to: "com.apple.finder")
        try "not json".write(to: configURL, atomically: true, encoding: .utf8)

        state.reloadConfig()

        XCTAssertEqual(registry.registeredKeyChords, [try KeyChord("option+l")])
    }

    func testHotkeyPressRunsOpenAppAction() async throws {
        let configURL = try makeTemporaryConfigURL()
        let store = ConfigFileStore(configURL: configURL)
        try store.save(.sample)
        let backend = AppStateFakeHotkeyBackend()
        let registry = HotkeyRegistry(backend: backend)
        let appOpener = FakeAppOpener()
        let state = MacNKeysAppState(
            configStore: store,
            hotkeyRegistry: registry,
            actionRunner: ActionRunner(appOpener: appOpener)
        )
        state.activeApplicationDidChange(to: "com.apple.finder")

        backend.press(try KeyChord("option+l"))
        await state.lastActionTask?.value

        XCTAssertEqual(appOpener.openedBundleIDs, ["com.linear"])
        XCTAssertNil(state.actionErrorMessage)
    }

    func testHotkeyPressSurfacesOpenAppFailure() async throws {
        let configURL = try makeTemporaryConfigURL()
        let store = ConfigFileStore(configURL: configURL)
        try store.save(.sample)
        let backend = AppStateFakeHotkeyBackend()
        let registry = HotkeyRegistry(backend: backend)
        let appOpener = FakeAppOpener()
        appOpener.failure = ActionRunnerError.appNotFound("com.linear")
        let state = MacNKeysAppState(
            configStore: store,
            hotkeyRegistry: registry,
            actionRunner: ActionRunner(appOpener: appOpener)
        )
        state.activeApplicationDidChange(to: "com.apple.finder")

        backend.press(try KeyChord("option+l"))
        await state.lastActionTask?.value

        XCTAssertEqual(state.actionErrorMessage, "App with bundle ID \"com.linear\" was not found.")
    }

    func testRefreshPermissionStateReadsPermissionService() {
        let permissionService = AppStateFakePermissionService(isAccessibilityGranted: false)
        let state = MacNKeysAppState(configStore: nil, permissionService: permissionService)
        XCTAssertFalse(state.isAccessibilityPermissionGranted)

        permissionService.isAccessibilityGranted = true
        state.refreshPermissionState()

        XCTAssertTrue(state.isAccessibilityPermissionGranted)
    }

    func testRequestAccessibilityPermissionDelegatesToService() {
        let permissionService = AppStateFakePermissionService(isAccessibilityGranted: false)
        let state = MacNKeysAppState(configStore: nil, permissionService: permissionService)

        state.requestAccessibilityPermission()

        XCTAssertTrue(permissionService.didRequestPermission)
    }

    func testWatcherReloadsValidExternalConfigChange() throws {
        let configURL = try makeTemporaryConfigURL()
        let store = ConfigFileStore(configURL: configURL)
        try store.save(.defaultConfig)
        let watcher = ConfigFileWatcher(configURL: configURL, debounceInterval: 0.01)
        let state = MacNKeysAppState(configStore: store, configFileWatcher: watcher)

        try store.save(.sample)
        let expectation = expectation(description: "config reload")
        watcher.notifyChangedForTesting()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)

        XCTAssertEqual(state.shortcutRules.map(\.id), ["open-linear"])
        XCTAssertNil(state.configErrorMessage)
    }

    func testWatcherInvalidReloadKeepsLastValidConfig() throws {
        let configURL = try makeTemporaryConfigURL()
        let store = ConfigFileStore(configURL: configURL)
        try store.save(.sample)
        let watcher = ConfigFileWatcher(configURL: configURL, debounceInterval: 0.01)
        let state = MacNKeysAppState(configStore: store, configFileWatcher: watcher)
        try "not json".write(to: configURL, atomically: true, encoding: .utf8)

        let expectation = expectation(description: "invalid config reload")
        watcher.notifyChangedForTesting()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)

        XCTAssertEqual(state.shortcutRules.map(\.id), ["open-linear"])
        XCTAssertNotNil(state.configErrorMessage)
    }

    func testAppGeneratedSaveDoesNotCreateReloadSaveLoop() throws {
        let configURL = try makeTemporaryConfigURL()
        let store = ConfigFileStore(configURL: configURL)
        let watcher = ConfigFileWatcher(configURL: configURL, debounceInterval: 0.01)
        let state = MacNKeysAppState(configStore: store, configFileWatcher: watcher)

        try state.saveConfig(.sample)
        let expectation = expectation(description: "save settles")
        watcher.notifyChangedForTesting()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)

        XCTAssertEqual(state.shortcutRules.map(\.id), ["open-linear"])
    }

    func testSaveShortcutAppendsNewShortcut() throws {
        let configURL = try makeTemporaryConfigURL()
        let store = ConfigFileStore(configURL: configURL)
        let state = MacNKeysAppState(configStore: store)

        try state.saveShortcut(MacNKeysConfig.sample.shortcuts[0])

        XCTAssertEqual(state.shortcutRules.map(\.id), ["open-linear"])
        XCTAssertEqual(try store.load().shortcuts.map(\.id), ["open-linear"])
    }

    func testSaveShortcutReplacesInPlaceAndPreservesOrder() throws {
        let configURL = try makeTemporaryConfigURL()
        let store = ConfigFileStore(configURL: configURL)
        try store.save(.twoShortcuts)
        let state = MacNKeysAppState(configStore: store)
        let replacement = ShortcutRule(
            id: "renamed-first",
            enabled: false,
            keys: try KeyChord("cmd+r"),
            scope: .global(exceptApps: []),
            action: .openApp(bundleId: "com.apple.Safari")
        )

        try state.saveShortcut(replacement, replacingID: "open-linear")

        XCTAssertEqual(state.shortcutRules.map(\.id), ["renamed-first", "second"])
        XCTAssertEqual(try store.load().shortcuts.map(\.id), ["renamed-first", "second"])
    }

    func testDeleteShortcutPersists() throws {
        let configURL = try makeTemporaryConfigURL()
        let store = ConfigFileStore(configURL: configURL)
        try store.save(.twoShortcuts)
        let state = MacNKeysAppState(configStore: store)

        try state.deleteShortcuts(ids: ["open-linear"])

        XCTAssertEqual(state.shortcutRules.map(\.id), ["second"])
        XCTAssertEqual(try store.load().shortcuts.map(\.id), ["second"])
    }

    func testSetShortcutEnabledPersists() throws {
        let configURL = try makeTemporaryConfigURL()
        let store = ConfigFileStore(configURL: configURL)
        try store.save(.sample)
        let state = MacNKeysAppState(configStore: store)

        try state.setShortcutsEnabled(ids: ["open-linear"], isEnabled: false)

        XCTAssertFalse(state.shortcutRules[0].enabled)
        XCTAssertFalse(try store.load().shortcuts[0].enabled)
    }

    func testSaveShortcutValidationPreventsDuplicateIDs() throws {
        let configURL = try makeTemporaryConfigURL()
        let store = ConfigFileStore(configURL: configURL)
        try store.save(.twoShortcuts)
        let state = MacNKeysAppState(configStore: store)
        let duplicate = ShortcutRule(
            id: "second",
            enabled: true,
            keys: try KeyChord("cmd+r"),
            scope: .global(exceptApps: []),
            action: .openApp(bundleId: "com.apple.Safari")
        )

        XCTAssertThrowsError(try state.saveShortcut(duplicate, replacingID: "open-linear"))
        XCTAssertEqual(state.shortcutRules.map(\.id), ["open-linear", "second"])
    }
}

@MainActor
private final class AppStateFakeHotkeyBackend: HotkeyBackend {
    var onHotkeyPressed: ((KeyChord) -> Void)?

    func register(_ keyChord: KeyChord, id: UInt32) throws {}

    func unregister(_ keyChord: KeyChord) throws {}

    func press(_ keyChord: KeyChord) {
        onHotkeyPressed?(keyChord)
    }
}

@MainActor
private final class FakeAppOpener: AppOpening {
    var openedBundleIDs: [String] = []
    var failure: Error?

    func openApplication(bundleID: String, hideIfFrontmost: Bool) async throws {
        if let failure {
            throw failure
        }

        openedBundleIDs.append(bundleID)
    }
}

@MainActor
private final class AppStateFakePermissionService: PermissionChecking {
    var isAccessibilityGranted: Bool
    var didRequestPermission = false

    init(isAccessibilityGranted: Bool) {
        self.isAccessibilityGranted = isAccessibilityGranted
    }

    func requestAccessibilityPermission() {
        didRequestPermission = true
    }
}

private func makeTemporaryConfigURL() throws -> URL {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return directory.appendingPathComponent("config.json")
}

private extension MacNKeysConfig {
    static let sample = MacNKeysConfig(
        version: 1,
        shortcuts: [
            ShortcutRule(
                id: "open-linear",
                enabled: true,
                keys: KeyChord(key: .character("l"), modifiers: [.option]),
                scope: .global(exceptApps: ["com.apple.Terminal"]),
                action: .openApp(bundleId: "com.linear")
            )
        ]
    )

    static let terminalSpecific = MacNKeysConfig(
        version: 1,
        shortcuts: [
            ShortcutRule(
                id: "terminal-only",
                enabled: true,
                keys: KeyChord(key: .character("l"), modifiers: [.option]),
                scope: .app(apps: ["com.apple.Terminal"]),
                action: .openApp(bundleId: "com.linear")
            )
        ]
    )

    static let twoShortcuts = MacNKeysConfig(
        version: 1,
        shortcuts: [
            sample.shortcuts[0],
            ShortcutRule(
                id: "second",
                enabled: true,
                keys: KeyChord(key: .character("r"), modifiers: [.cmd]),
                scope: .global(exceptApps: []),
                action: .openApp(bundleId: "com.apple.Safari")
            )
        ]
    )
}
