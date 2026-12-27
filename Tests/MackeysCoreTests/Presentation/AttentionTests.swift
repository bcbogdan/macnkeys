import XCTest
@testable import MackeysCore

@MainActor
final class AttentionTests: XCTestCase {
    private let environment = FakeRemapEnvironment()
    private let backend = FakeKeyMappingBackend()

    func testNothingToReportForAHealthySetup() throws {
        let (state, controller) = try make(remaps: [])
        environment.isKarabinerRunning = true
        controller.refresh()

        XCTAssertEqual(AttentionItem.items(appState: state, remaps: controller), [])
    }

    func testKarabinerMattersOnlyWhileRemapsAreWanted() throws {
        environment.isKarabinerRunning = true
        let (state, controller) = try make(remaps: [RemapFixtures.remap("capsLock", "escape")])
        XCTAssertEqual(AttentionItem.items(appState: state, remaps: controller).map(\.section), [.remaps])

        controller.disableAll()
        XCTAssertEqual(AttentionItem.items(appState: state, remaps: controller), [])
    }

    func testMissingPermissionsAreReportedWhenSomethingNeedsThem() throws {
        backend.devices = [RemapFixtures.logitech]
        environment.canRemapCharacters = false
        let (state, controller) = try make(
            remaps: [RemapFixtures.remap("nonUSBackslash", "graveAccent")],
            shortcuts: [.fixture(action: .window(.maximize))]
        )

        XCTAssertEqual(
            AttentionItem.items(appState: state, remaps: controller).map(\.section),
            [.permissions, .permissions]
        )
    }

    func testUnavailableShortcutIsReported() throws {
        let hotkeys = RecordingHotkeyBackend()
        hotkeys.rejected = [try KeyChord("option+l")]
        let (state, controller) = try make(remaps: [], shortcuts: [.fixture()], hotkeys: hotkeys)

        XCTAssertEqual(AttentionItem.items(appState: state, remaps: controller).map(\.section), [.shortcuts])
    }

    private func make(
        remaps: [KeyRemap],
        shortcuts: [ShortcutRule] = [],
        hotkeys: RecordingHotkeyBackend? = nil
    ) throws -> (MackeysAppState, RemapController) {
        let store = ConfigFileStore(configURL: try makeScratchDirectory().appendingPathComponent("config.json"))
        try store.save(MackeysConfig(version: 1, shortcuts: shortcuts, remaps: remaps))
        let state = MackeysAppState(configStore: store, hotkeyRegistry: HotkeyRegistry(backend: hotkeys ?? RecordingHotkeyBackend()))
        let controller = RemapController(
            backend: backend, store: InMemorySnapshotStore(), comboBackend: FakeComboBackend(),
            monitor: FakeKeyboardMonitor(), environment: environment,
            preferences: InMemoryRemapPreferenceStore(), bootSessionID: "boot"
        )
        controller.start(remaps: remaps)
        return (state, controller)
    }
}
