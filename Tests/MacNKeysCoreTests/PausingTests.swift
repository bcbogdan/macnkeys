import Combine
import XCTest
@testable import MacNKeysCore

@MainActor
final class PausingTests: XCTestCase {
    private var now = Date(timeIntervalSince1970: 1_000)
    private var scheduled: [(date: Date, action: @MainActor () -> Void)] = []

    func testIndefinitePauseSurvivesRelaunch() {
        let store = InMemoryPauseStore()
        controller(store).pauseIndefinitely()

        XCTAssertEqual(controller(store).pause, .indefinite)
    }

    func testTimedPauseResumesWhenItsTimerFires() {
        let store = InMemoryPauseStore()
        let controller = controller(store)
        controller.pause(for: 3600)
        XCTAssertEqual(scheduled.map(\.date), [now.addingTimeInterval(3600)])

        now += 3600
        scheduled[0].action()

        XCTAssertNil(controller.pause)
        XCTAssertNil(store.pause)
    }

    func testTimerFiringEarlyIsRescheduled() {
        let controller = controller(InMemoryPauseStore())
        controller.pause(for: 3600)

        now += 3599
        scheduled[0].action()

        XCTAssertNotNil(controller.pause)
        XCTAssertEqual(scheduled.count, 2)
    }

    func testRelaunchKeepsAnUnfinishedTimedPauseAndDropsAnExpiredOne() {
        let store = InMemoryPauseStore(pause: .until(now + 60))
        XCTAssertEqual(controller(store).pause, .until(now + 60))
        XCTAssertEqual(scheduled.count, 1)

        now += 61
        XCTAssertNil(controller(store).pause)
        XCTAssertNil(store.pause)
    }

    func testWallClockTimerFires() {
        let fired = expectation(description: "timer")
        let timer = WallClockTimer.schedule(at: Date() + 0.05) { fired.fulfill() }

        wait(for: [fired], timeout: 2)
        timer.cancel()
    }

    func testUserDefaultsStoreRoundTrips() throws {
        let suite = "macnkeys-tests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = UserDefaultsPauseStore(defaults: defaults)
        XCTAssertNil(store.pause)

        store.pause = .until(now)
        XCTAssertEqual(UserDefaultsPauseStore(defaults: defaults).pause, .until(now))
        store.pause = nil
        XCTAssertNil(store.pause)
    }

    func testPauseAllWinsOverPausedAppsWhichWinOverScopes() throws {
        let (state, backend, _) = try makeState([
            .fixture(id: "global", keys: "cmd+1"),
            .fixture(id: "app", keys: "cmd+2", scope: .app(apps: ["com.a"]))
        ])
        state.activeApplicationDidChange(to: "com.a")
        XCTAssertEqual(backend.registered.count, 2)

        try state.setPaused(true, inApp: "com.a")
        XCTAssertEqual(backend.registered, [])
        state.activeApplicationDidChange(to: "com.b")
        XCTAssertEqual(backend.registered, [try KeyChord("cmd+1")])

        state.pauseShortcuts()
        XCTAssertEqual(backend.registered, [])
        XCTAssertFalse(state.isShortcutsEnabled)
        state.resumeShortcuts()
        XCTAssertEqual(backend.registered, [try KeyChord("cmd+1")])

        try state.setPaused(false, inApp: "com.a")
        state.activeApplicationDidChange(to: "com.a")
        XCTAssertEqual(backend.registered.count, 2)
    }

    func testPausedAppIsWrittenToConfigButPauseAllIsNot() throws {
        let (state, _, store) = try makeState([])

        state.pauseShortcuts(for: 60)
        XCTAssertEqual(try store.load(), .defaultConfig)
        try state.setPaused(true, inApp: "com.a")
        try state.setPaused(true, inApp: "com.a")

        XCTAssertEqual(try store.load().pausedApps, ["com.a"])
        XCTAssertEqual(state.pausedApps, ["com.a"])
    }

    func testMacNKeysInFrontKeepsGlobalShortcuts() throws {
        let (state, backend, _) = try makeState([
            .fixture(id: "global", keys: "cmd+1"),
            .fixture(id: "app", keys: "cmd+2", scope: .app(apps: ["com.a"]))
        ])
        state.activeApplicationDidChange(to: "com.a")

        state.activeApplicationDidChange(to: ActiveApplicationInfo(name: "MacNKeys", bundleID: nil, icon: nil, isMacNKeys: true))

        XCTAssertEqual(backend.registered, [try KeyChord("cmd+1")])
    }

    func testRecordingReleasesHotkeysUntilItEndsOrTheUserLeaves() throws {
        let (state, backend, _) = try makeState([.fixture(keys: "cmd+1")])

        state.beginRecording()
        XCTAssertEqual(backend.registered, [])
        state.activeApplicationDidChange(to: ActiveApplicationInfo(name: "MacNKeys", bundleID: nil, icon: nil, isMacNKeys: true))
        XCTAssertTrue(state.isRecordingShortcut)
        XCTAssertEqual(backend.registered, [])

        state.activeApplicationDidChange(to: "com.b")
        XCTAssertFalse(state.isRecordingShortcut)
        XCTAssertEqual(backend.registered, [try KeyChord("cmd+1")])
    }

    private func controller(_ store: PauseStoring) -> PauseController {
        PauseController(store: store, now: { self.now }) { date, action in
            self.scheduled.append((date, action))
            return AnyCancellable {}
        }
    }

    private func makeState(_ rules: [ShortcutRule]) throws -> (MacNKeysAppState, RecordingHotkeyBackend, ConfigFileStore) {
        let store = ConfigFileStore(configURL: try makeScratchDirectory().appendingPathComponent("config.json"))
        try store.save(MacNKeysConfig(version: 1, shortcuts: rules))
        let backend = RecordingHotkeyBackend()
        return (MacNKeysAppState(configStore: store, hotkeyRegistry: HotkeyRegistry(backend: backend)), backend, store)
    }
}
