import MacNKeysCore
import XCTest
@testable import MacNKeys

@MainActor
final class EditorTests: XCTestCase {
    private var harness: WindowHarness!
    private var model: AppModel { harness.model }

    override func setUpWithError() throws {
        harness = try WindowHarness()
    }

    override func tearDown() {
        harness.close()
        harness = nil
    }

    func testOpeningAnotherShortcutAsksBeforeDroppingADraft() throws {
        model.editShortcut(id: "s0")
        try XCTUnwrap(model.shortcutEditor).draft.hideIfFrontmost = true
        XCTAssertTrue(model.isDraftDirty)

        model.editShortcut(id: "s1")
        XCTAssertEqual(model.shortcutEditor?.original?.id, "s0")
        try XCTUnwrap(model.discardRequest).perform()
        XCTAssertEqual(model.shortcutEditor?.original?.id, "s1")
    }

    func testDeletingTheShortcutBeingEditedClosesItsEditor() {
        model.editShortcut(id: "s0")
        model.deleteShortcuts(ids: ["s0"])

        XCTAssertNil(model.shortcutEditor)
        XCTAssertFalse(harness.savedShortcutIDs.contains("s0"))
    }

    func testSwitchingTheRowBeingEditedDoesNotBlockSaving() throws {
        model.editShortcut(id: "s0")
        model.setShortcutsEnabled(false, ids: ["s0"])
        XCTAssertFalse(model.isDraftDirty)

        try XCTUnwrap(model.shortcutEditor).draft.hideIfFrontmost = true
        model.saveShortcutEditor()
        XCTAssertNil(model.appState.editErrorMessage)
        let saved = try harness.store.load().shortcuts[0]
        XCTAssertFalse(saved.enabled)
        XCTAssertEqual(saved.action, .openApp(bundleId: "com.apple.Safari", hideIfFrontmost: true))

        model.editRemap(id: "caps")
        model.setRemapsEnabled(false, ids: ["caps"])
        try XCTUnwrap(model.remapEditor).draft.to = .leftControl
        model.saveRemapEditor()
        XCTAssertNil(model.remapEditor)
        XCTAssertEqual(try harness.store.load().remaps[0].enabled, false)
    }

    func testRecordedKeysReachTheDraft() throws {
        model.newShortcut()
        let editor = try XCTUnwrap(model.shortcutEditor)
        editor.recorder.send(.start)
        editor.recorder.send(.keyDown(keyCode: 35, modifierFlags: [.control, .option]))

        XCTAssertEqual(editor.draft.keys, try KeyChord("ctrl+option+p"))
        XCTAssertFalse(model.appState.isRecordingShortcut)
    }

    func testClosingAnEditorEndsRecording() throws {
        model.newShortcut()
        try XCTUnwrap(model.shortcutEditor).recorder.send(.start)
        XCTAssertTrue(model.appState.isRecordingShortcut)
        model.cancelShortcutEditor()

        XCTAssertFalse(model.appState.isRecordingShortcut)
    }

    func testANewShortcutHiddenByTheFilterIsShown() throws {
        model.newShortcut()
        let editor = try XCTUnwrap(model.shortcutEditor)
        editor.draft.category = .spotify
        editor.draft.keys = try KeyChord("ctrl+option+p")
        model.category = .apps
        model.saveShortcutEditor()

        XCTAssertNil(model.category)
        XCTAssertEqual(model.shortcutSelection.ids.count, 1)
    }

    func testAnImportIsPreviewedAgainWhenRemapsChanged() throws {
        model.beginRemapImport()
        try model.appState.deleteRemaps(ids: ["caps"])
        try model.appState.saveRemap(KeyRemap(id: "x", from: RemapTrigger(rawValue: "rightCommand"), to: .escape))

        model.confirmRemapImport()
        XCTAssertEqual(model.remapImport?.added.count, 0)
        XCTAssertEqual(model.appState.remaps.map(\.id), ["combo", "x"])

        try model.appState.deleteRemaps(ids: ["x"])
        model.beginRemapImport()
        model.confirmRemapImport()
        XCTAssertNil(model.remapImport)
        XCTAssertEqual(model.appState.remaps.count, 2)
    }
}
