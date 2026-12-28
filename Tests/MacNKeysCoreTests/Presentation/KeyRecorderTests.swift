import Carbon.HIToolbox
import Combine
import XCTest
@testable import MacNKeysCore

@MainActor
final class KeyRecorderTests: XCTestCase {
    private func recording(_ keys: String? = nil) -> KeyRecorder {
        var recorder = KeyRecorder(keys: keys.map { try! KeyChord($0) })
        recorder.handle(.start)
        return recorder
    }

    private func press(_ code: Int, _ flags: NSEvent.ModifierFlags = []) -> KeyRecorder.Input {
        .keyDown(keyCode: UInt16(code), modifierFlags: flags)
    }

    func testRecordsAChordAndStops() {
        var recorder = recording()
        recorder.handle(press(kVK_ANSI_W, .command))

        XCTAssertEqual(recorder.keys?.rawValue, "cmd+w")
        XCTAssertFalse(recorder.isRecording)
    }

    func testIgnoresKeysWhenNotRecording() {
        var recorder = KeyRecorder()
        recorder.handle(press(kVK_ANSI_W, .command))
        recorder.handle(.timeout)

        XCTAssertEqual(recorder, KeyRecorder())
    }

    func testEscapeCancelsAndDeleteClears() {
        var cancelled = recording("option+l")
        cancelled.handle(press(kVK_Escape))
        XCTAssertEqual(cancelled.keys?.rawValue, "option+l")
        XCTAssertFalse(cancelled.isRecording)

        var cleared = recording("option+l")
        cleared.handle(press(kVK_Delete))
        XCTAssertNil(cleared.keys)
        XCTAssertFalse(cleared.isRecording)
    }

    func testEscapeAndDeleteCanBeRecordedWithModifiers() {
        var recorder = recording()
        recorder.handle(press(kVK_Escape, .command))
        XCTAssertEqual(recorder.keys?.rawValue, "cmd+escape")

        recorder.handle(.start)
        recorder.handle(press(kVK_Delete, .option))
        XCTAssertEqual(recorder.keys?.rawValue, "option+delete")
    }

    func testRejectedKeysExplainThemselvesAndKeepRecording() {
        var recorder = recording("option+l")

        recorder.handle(press(kVK_ANSI_A, .shift))
        guard case .needsModifier = recorder.notice else { return XCTFail("\(String(describing: recorder.notice))") }
        recorder.handle(press(kVK_VolumeUp, .command))
        XCTAssertEqual(recorder.notice, .unsupportedKey)
        recorder.handle(press(kVK_ANSI_A, [.command, .function]))
        XCTAssertEqual(recorder.notice, .fnNotSupported)

        XCTAssertTrue(recorder.isRecording)
        XCTAssertEqual(recorder.keys?.rawValue, "option+l")
    }

    func testArrowsAndFunctionKeysMayCarryTheFnFlag() {
        var recorder = recording()
        recorder.handle(press(kVK_LeftArrow, [.control, .function, .numericPad]))
        XCTAssertEqual(recorder.keys?.rawValue, "ctrl+left")

        recorder.handle(.start)
        recorder.handle(press(kVK_F5, .function))
        XCTAssertEqual(recorder.keys?.rawValue, "f5")
    }

    func testModifiersReleasedWithoutAKeyHintThatAnotherAppTookIt() {
        var recorder = recording()
        recorder.handle(.modifiersChanged([.option, .command]))
        XCTAssertEqual(recorder.heldModifiers, [.option, .cmd])
        recorder.handle(.modifiersChanged(.option))
        XCTAssertNil(recorder.notice)
        recorder.handle(.modifiersChanged([]))

        XCTAssertEqual(recorder.notice, .nothingReceived)
        XCTAssertTrue(recorder.isRecording)
    }

    func testNoHintAfterAKeyArrivedAndTimeoutKeepsAMoreSpecificNotice() {
        var recorder = recording()
        recorder.handle(.modifiersChanged(.shift))
        recorder.handle(press(kVK_ANSI_A, .shift))
        recorder.handle(.modifiersChanged([]))
        recorder.handle(.timeout)

        guard case .needsModifier = recorder.notice else { return XCTFail("\(String(describing: recorder.notice))") }
    }

    func testHotkeysAreSuspendedExactlyWhileRecording() {
        let suspender = FakeSuspender()
        let model = ShortcutRecorderModel(keys: nil, suspender: suspender)

        model.send(.start)
        XCTAssertTrue(suspender.isSuspended)
        model.send(press(kVK_VolumeUp))
        XCTAssertTrue(suspender.isSuspended)
        model.send(press(kVK_ANSI_K, .command))
        XCTAssertFalse(suspender.isSuspended)
        XCTAssertNil(model.recorder.notice)

        model.send(.start)
        model.send(.stop)
        XCTAssertFalse(suspender.isSuspended)
        model.send(.stop)
        XCTAssertEqual(suspender.endCount, 2)
    }

    func testAnotherAppComingForwardStopsRecording() {
        let registry = HotkeyRegistry(backend: RecordingHotkeyBackend())
        let state = MacNKeysAppState(hotkeyRegistry: registry)
        let model = ShortcutRecorderModel(keys: nil, suspender: state)
        model.send(.start)
        XCTAssertTrue(registry.isRecording)

        state.activeApplicationDidChange(to: "com.raycast.macos")

        XCTAssertFalse(model.recorder.isRecording)
        XCTAssertEqual(model.recorder.notice, .interrupted)
        XCTAssertFalse(registry.isRecording)
        XCTAssertFalse(state.isRecordingShortcut)
    }
}

@MainActor
private final class FakeSuspender: HotkeySuspending {
    private let subject = CurrentValueSubject<Bool, Never>(false)
    private(set) var endCount = 0

    var isSuspended: Bool { subject.value }
    var isRecordingShortcutPublisher: AnyPublisher<Bool, Never> { subject.eraseToAnyPublisher() }

    func beginRecording() { subject.send(true) }

    func endRecording() {
        endCount += 1
        subject.send(false)
    }
}
