import Carbon.HIToolbox
import MacNKeysCore
import XCTest
@testable import MacNKeys

@MainActor
final class KeyboardTests: XCTestCase {
    private var harness: WindowHarness!
    private var model: AppModel { harness.model }

    override func setUpWithError() throws {
        harness = try WindowHarness()
    }

    override func tearDown() {
        harness.close()
        harness = nil
    }

    func testTheListHasTheKeyboardWhenTheWindowOpens() {
        XCTAssertFalse(harness.window.firstResponder is NSText)
        XCTAssertIdentical(harness.window.undoManager, model.undoManager)
    }

    func testArrowsSelectAndReturnEdits() {
        harness.press(kVK_DownArrow, [.function, .numericPad])
        harness.press(kVK_DownArrow, [.function, .numericPad])
        XCTAssertEqual(model.shortcutSelection.ids, ["s1"])
        harness.press(kVK_DownArrow, .shift)
        XCTAssertEqual(model.shortcutSelection.ids, ["s1", "s2"])
        harness.press(kVK_Return)
        XCTAssertNil(model.shortcutEditor, "Only one shortcut can be edited at a time")

        harness.press(kVK_UpArrow)
        harness.press(kVK_Return)
        XCTAssertEqual(model.shortcutEditor?.original?.id, "s1")
    }

    func testDeleteRemovesTheSelectionAndUndoBringsItBack() {
        model.shortcutSelection.select("s2")
        harness.press(kVK_Delete)
        XCTAssertFalse(harness.savedShortcutIDs.contains("s2"))
        XCTAssertEqual(model.shortcutSelection.ids, [])

        XCTAssertIdentical(harness.window.undoManager, model.undoManager)
        model.undoManager.undo()
        XCTAssertEqual(harness.savedShortcutIDs[2], "s2")
    }

    func testHiddenRowsAreNeverDeleted() {
        harness.window.selectAll(nil)
        model.searchText = "maximize"
        harness.press(kVK_Delete)
        XCTAssertEqual(harness.savedShortcutIDs, ["s0", "s1", "s2", "s3", "s5", "s6", "s7"])

        model.deleteShortcuts(ids: ["s0"])
        XCTAssertTrue(harness.savedShortcutIDs.contains("s0"))
    }

    func testTheSearchFieldKeepsItsKeys() throws {
        model.shortcutSelection.select("s0")
        let field = try harness.focusSearch()
        XCTAssertTrue(harness.window.firstResponder is NSText)
        XCTAssertNotIdentical(harness.window.undoManager, model.undoManager)

        harness.press(kVK_Delete)
        XCTAssertTrue(harness.savedShortcutIDs.contains("s0"))

        model.searchText = "safari"
        harness.settle()
        let editor = try XCTUnwrap(field.currentEditor() as? NSTextView)
        editor.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
        XCTAssertEqual(model.searchText, "")
        editor.doCommand(by: #selector(NSResponder.moveDown(_:)))
        XCTAssertEqual(model.shortcutSelection.ids, ["s1"])
    }

    func testEscapeClosesACleanEditorAndAsksForADirtyOne() throws {
        model.newShortcut()
        harness.press(kVK_Escape)
        XCTAssertNil(model.shortcutEditor)

        model.newShortcut()
        try XCTUnwrap(model.shortcutEditor).draft.category = .spotify
        XCTAssertFalse(model.handle(.delete, isTyping: false), "List keys are off while an editor is open")
        XCTAssertTrue(model.handle(.cancel, isTyping: false))
        XCTAssertNotNil(model.shortcutEditor)
        try XCTUnwrap(model.discardRequest).perform()
        XCTAssertNil(model.shortcutEditor)
        model.discardRequest = nil
    }

    func testEscapeClearsTheSelection() {
        model.shortcutSelection.select("s0")
        harness.press(kVK_Escape)
        XCTAssertEqual(model.shortcutSelection.ids, [])
    }

    func testReturnSavesTheEditorOnceItIsComplete() throws {
        model.newShortcut()
        let editor = try XCTUnwrap(model.shortcutEditor)
        editor.draft.category = .spotify
        harness.press(kVK_Return)
        XCTAssertNotNil(model.shortcutEditor)

        editor.draft.keys = try KeyChord("ctrl+option+p")
        harness.press(kVK_Return)
        XCTAssertNil(model.shortcutEditor)
        XCTAssertEqual(harness.savedShortcutIDs.count, 9)
        XCTAssertEqual(model.shortcutSelection.ids, [try XCTUnwrap(harness.savedShortcutIDs.last)])
    }

    func testKeysWorkOnTheOtherLists() {
        model.page = .remaps
        harness.press(kVK_UpArrow)
        XCTAssertEqual(model.remapSelection.ids, ["combo"])
        harness.press(kVK_Delete)
        XCTAssertEqual(model.appState.remaps.map(\.id), ["caps"])

        model.page = .pausedApps
        harness.press(kVK_DownArrow)
        harness.press(kVK_ForwardDelete)
        XCTAssertEqual(model.appState.pausedApps, ["com.example.missing"])

        model.page = .settings
        XCTAssertFalse(model.handle(.delete, isTyping: false))
    }

    func testMenuItemsFollowTheSelection() {
        let delete = NSMenuItem(title: "", action: #selector(MainWindow.delete(_:)), keyEquivalent: "")
        XCTAssertFalse(harness.window.validateMenuItem(delete))
        model.shortcutSelection.select("s0")
        XCTAssertTrue(harness.window.validateMenuItem(delete))
    }
}
