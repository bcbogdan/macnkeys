import XCTest
@testable import MacNKeysCore

@MainActor
final class RemapControllerTests: XCTestCase {
    private let backend = FakeKeyMappingBackend()
    private let store = InMemorySnapshotStore()
    private let combos = FakeComboBackend()
    private let monitor = FakeKeyboardMonitor()
    private let environment = FakeRemapEnvironment()
    private let preferences = InMemoryRemapPreferenceStore()
    private let caps = RemapFixtures.remap("capsLock", "leftControl")
    private let combo = RemapFixtures.remap("cmd+escape", "leftControl")
    private let capsMapping = RemapFixtures.mapping("capsLock", "leftControl")

    override func setUp() async throws {
        backend.devices = [RemapFixtures.builtIn(), RemapFixtures.logitech]
    }

    private func makeController() -> RemapController {
        RemapController(
            backend: backend, store: store, comboBackend: combos,
            monitor: monitor, environment: environment,
            preferences: preferences, bootSessionID: "boot"
        )
    }

    func testNothingHappensBeforeStart() {
        let controller = makeController()
        controller.update(remaps: [caps, combo])
        XCTAssertTrue(backend.writes.isEmpty)
        XCTAssertFalse(combos.isRunning)
        XCTAssertFalse(monitor.isRunning)
    }

    func testStartAppliesToEveryKeyboard() {
        let controller = makeController()
        controller.start(remaps: [caps, combo])

        XCTAssertEqual(backend.stored, [1: [capsMapping], 2: [capsMapping]])
        XCTAssertEqual(controller.deviceStates.map(\.status), [.applied(count: 1), .applied(count: 1)])
        XCTAssertEqual(controller.comboState, .active)
    }

    func testTapIsOnlyCreatedForComboRules() {
        let controller = makeController()
        controller.start(remaps: [caps])
        XCTAssertTrue(combos.startedRules.isEmpty)
        XCTAssertEqual(controller.comboState, .notNeeded)

        controller.update(remaps: [caps, combo])
        XCTAssertTrue(combos.isRunning)
        controller.update(remaps: [caps])
        XCTAssertFalse(combos.isRunning)
    }

    func testTapIsNotCreatedWithoutAccessibility() {
        environment.isAccessibilityGranted = false
        let controller = makeController()
        controller.start(remaps: [combo])
        XCTAssertTrue(combos.startedRules.isEmpty)
        XCTAssertEqual(controller.comboState, .needsAccessibility)

        environment.isAccessibilityGranted = true
        controller.refresh()
        XCTAssertEqual(controller.comboState, .active)
    }

    func testTapFailureIsReported() {
        combos.startError = ComboRemapError.tapCreationFailed
        let controller = makeController()
        controller.start(remaps: [combo])
        XCTAssertEqual(
            controller.comboState,
            .failed(ComboRemapError.tapCreationFailed.localizedDescription)
        )
    }

    func testUnchangedRemapsAreNotReapplied() {
        let controller = makeController()
        controller.start(remaps: [caps, combo])
        let writes = backend.writes.count
        controller.update(remaps: [caps, combo])
        XCTAssertEqual(backend.writes.count, writes)
        XCTAssertEqual(combos.startedRules.count, 1)
    }

    func testReappliesWhenAKeyboardReconnects() {
        backend.devices = [RemapFixtures.builtIn()]
        let controller = makeController()
        controller.start(remaps: [caps])
        backend.devices.append(RemapFixtures.logitech)
        monitor.onChange?()
        XCTAssertEqual(backend.stored[2], [capsMapping])
        XCTAssertEqual(controller.deviceStates.count, 2)
    }

    func testInterruptionReleasesHeldModifiers() {
        let controller = makeController()
        controller.start(remaps: [combo])
        monitor.onInterruption?()
        XCTAssertEqual(combos.releaseCount, 1)
    }

    func testDisableAllRestoresAndStaysOffUntilEnabled() {
        let foreign = RemapFixtures.mapping("f13", "f14")
        backend.stored[1] = [foreign]
        let controller = makeController()
        controller.start(remaps: [caps, combo])

        controller.disableAll()
        XCTAssertEqual(backend.stored, [1: [foreign], 2: []])
        XCTAssertFalse(combos.isRunning)

        monitor.onChange?()
        controller.update(remaps: [caps])
        XCTAssertEqual(backend.stored, [1: [foreign], 2: []])

        controller.enable()
        XCTAssertEqual(backend.stored[2], [capsMapping])
    }

    func testOffSurvivesARelaunchAndStillListsKeyboards() {
        makeController().disableAll()

        let relaunched = makeController()
        relaunched.start(remaps: [caps, combo])
        XCTAssertFalse(relaunched.isEnabled)
        XCTAssertTrue(backend.writes.isEmpty)
        XCTAssertFalse(combos.isRunning)
        XCTAssertEqual(relaunched.deviceStates.map(\.status), [.unchanged, .unchanged])

        relaunched.enable()
        XCTAssertEqual(backend.stored[1], [capsMapping])
        XCTAssertTrue(makeController().isEnabled)
    }

    func testOffBeforeStartUndoesLeftoversFromACrash() {
        makeController().start(remaps: [caps])

        makeController().disableAll()

        XCTAssertEqual(backend.stored, [1: [], 2: []])
    }

    func testNothingIsAppliedWhileKarabinerRunsUntilARetryFindsItGone() {
        environment.isKarabinerRunning = true
        let controller = makeController()
        controller.start(remaps: [caps, combo])
        XCTAssertTrue(controller.isBlockedByKarabiner)
        XCTAssertTrue(backend.writes.isEmpty)
        XCTAssertFalse(combos.isRunning)
        XCTAssertEqual(controller.deviceStates.count, 2)

        environment.isKarabinerRunning = false
        controller.refresh()
        XCTAssertFalse(controller.isBlockedByKarabiner)
        XCTAssertEqual(backend.stored[2], [capsMapping])
        XCTAssertTrue(combos.isRunning)
    }

    func testRemapsAreTakenBackWhenKarabinerStarts() {
        let controller = makeController()
        controller.start(remaps: [caps, combo])
        environment.isKarabinerRunning = true

        monitor.onChange?()

        XCTAssertEqual(backend.stored, [1: [], 2: []])
        XCTAssertFalse(combos.isRunning)
    }

    func testStopClearsEverything() {
        let controller = makeController()
        controller.start(remaps: [caps, combo])
        controller.stop()
        XCTAssertEqual(backend.stored, [1: [], 2: []])
        XCTAssertFalse(combos.isRunning)
        XCTAssertFalse(monitor.isRunning)
        XCTAssertNil(store.snapshot)
    }

    func testLeftoversFromACrashAreUndoneOnStart() {
        makeController().start(remaps: [caps])
        makeController().start(remaps: [])
        XCTAssertEqual(backend.stored, [1: [], 2: []])
    }

    func testOneFailingKeyboardDoesNotStopTheOthers() {
        backend.rejectedIDs = [1]
        let controller = makeController()
        controller.start(remaps: [caps])
        XCTAssertEqual(controller.deviceStates.map(\.status), [
            .failed(KeyMappingError.rejected.localizedDescription), .applied(count: 1)
        ])
    }

    func testMissingInputMonitoringIsReportedPerKeyboard() {
        environment.canRemapCharacters = false
        let controller = makeController()
        controller.start(remaps: [caps, RemapFixtures.remap("nonUSBackslash", "graveAccent")])

        // The built-in ISO keyboard already types a grave accent there, so only the ANSI one needs permission.
        XCTAssertEqual(controller.deviceStates.map(\.status), [
            .needsInputMonitoring(applied: 1, withheld: 1), .needsInputMonitoring(applied: 1, withheld: 1)
        ])
    }

    func testInvalidRuleIsReportedAndTheRestStillApplies() {
        let controller = makeController()
        controller.start(remaps: [caps, RemapFixtures.remap("bogus", "a")])
        XCTAssertEqual(controller.issues.map(\.kind), [.unknownKey("bogus")])
        XCTAssertEqual(backend.stored[1], [capsMapping])
    }

    func testReportsKarabinerAndListErrors() {
        environment.isKarabinerRunning = true
        backend.listError = KeyMappingError.eventSystemUnavailable
        let controller = makeController()
        controller.start(remaps: [caps])
        XCTAssertTrue(controller.isKarabinerRunning)
        XCTAssertEqual(controller.errorMessage, KeyMappingError.eventSystemUnavailable.localizedDescription)
    }

    func testTapStopsAtOnceWhenAccessibilityChangesAndReturnsIfStillAllowed() {
        let controller = makeController()
        controller.start(remaps: [caps, combo])

        monitor.onAccessibilityChange?()
        XCTAssertFalse(combos.isRunning)
        XCTAssertEqual(backend.stored[1], [capsMapping])

        monitor.onChange?()
        XCTAssertTrue(combos.isRunning)
        XCTAssertEqual(controller.comboState, .active)

        monitor.onAccessibilityChange?()
        environment.isAccessibilityGranted = false
        monitor.onChange?()
        XCTAssertFalse(combos.isRunning)
        XCTAssertEqual(controller.comboState, .needsAccessibility)
    }

    func testRefreshReplacesATapThatMacOSDisabled() {
        let controller = makeController()
        controller.start(remaps: [combo])
        combos.stop()

        controller.refresh()

        XCTAssertEqual(combos.startedRules.count, 2)
        XCTAssertTrue(combos.isRunning)
    }

    func testLeftoversAreUndoneWithoutStartingAndALaterStartStillWorks() {
        makeController().start(remaps: [caps])
        let controller = makeController()

        controller.recoverWithoutStarting()
        XCTAssertEqual(backend.stored, [1: [], 2: []])

        controller.start(remaps: [caps])
        XCTAssertEqual(backend.stored, [1: [capsMapping], 2: [capsMapping]])
    }
}
