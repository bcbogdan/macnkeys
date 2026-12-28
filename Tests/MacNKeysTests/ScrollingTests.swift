import Carbon.HIToolbox
import MacNKeysCore
import XCTest
@testable import MacNKeys

/// Only lists scroll. Everything around them, and the buttons of an open editor, stays in the window.
@MainActor
final class ScrollingTests: XCTestCase {
    private var harness: WindowHarness!
    private var model: AppModel { harness.model }

    override func setUpWithError() throws {
        harness = try WindowHarness(shortcuts: Self.shortcuts(count: 60))
        harness.window.setContentSize(MainWindow.minimumSize)
        harness.settle()
    }

    override func tearDown() {
        harness.close()
        harness = nil
    }

    func testTheHeaderAndFiltersStayWhileTheListScrolls() throws {
        let fixed = ["Mac n Keys", "New shortcut"]
        let search = try harness.focusSearch()
        XCTAssertNil(search.enclosingScrollView)
        let before = try fixed.map(frame(of:)) + [screenFrame(of: search)]

        let list = try harness.list()
        XCTAssertGreaterThan(try scroll(list, to: 1), 1000)
        XCTAssertEqual(try fixed.map(frame(of:)) + [screenFrame(of: search)], before)
        XCTAssertTrue(harness.window.frame.insetBy(dx: 10, dy: 10).contains(screenFrame(of: list)))
    }

    func testAShortListIsOnlyAsTallAsItsRows() throws {
        model.searchText = "shortcut-7.example"
        harness.settle()
        XCTAssertEqual(try harness.list().frame.height, Theme.Size.row, accuracy: 1)
    }

    func testSaveIsInTheWindowForEveryActionType() throws {
        for id in [nil, "s0", "s30", "s59"] {
            for category in ShortcutCategory.allCases {
                id.map(model.editShortcut(id:)) ?? model.newShortcut()
                harness.settle()
                try XCTUnwrap(model.shortcutEditor).draft.category = category
                harness.settle()
                settleScrolling()
                try assertButtonsAreVisible(id == nil ? "Create shortcut" : "Save changes", "\(id ?? "new") \(category)")
                model.discardRequest = nil
                model.shortcutEditor = nil
                harness.settle()
            }
        }
    }

    func testSaveIsInTheWindowForTheTallestEditorUnderSeveralNotices() throws {
        model.editShortcut(id: "s30")
        harness.settle()
        let editor = try XCTUnwrap(model.shortcutEditor)
        editor.draft.category = .windows
        editor.draft.scope = .selectedApps
        editor.draft.scopeApps = (0..<12).map { "com.example.app\($0)" }
        editor.draft.keys = Self.shortcuts(count: 1)[0].keys
        model.appState.pauseShortcuts(for: 60)
        model.appState.editErrorMessage = "Not saved."
        harness.settle()
        settleScrolling()

        XCTAssertGreaterThanOrEqual(try harness.list().frame.height, Theme.Size.listMinimum - 1)
        try assertButtonsAreVisible("Save changes", "opened")
        let list = try harness.list()
        let document = try XCTUnwrap(list.documentView)
        document.scroll(NSPoint(x: 0, y: list.contentView.bounds.minY + 120))
        harness.settle()
        try assertButtonsAreVisible("Save changes", "scrolled")
    }

    func testRemapEditorAndImportButtonsAreInTheWindow() throws {
        model.page = .remaps
        model.editRemap(id: "combo")
        settleScrolling()
        try assertButtonsAreVisible("Save changes", "edit")
        model.newRemap(isSwap: true)
        settleScrolling()
        try assertButtonsAreVisible("Create swap", "swap")
        model.beginRemapImport()
        settleScrolling()
        try assertButtonsAreVisible("Import 1 remap", "import", isInList: false)
    }

    func testMovingTheCursorScrollsTheList() throws {
        let list = try harness.list()
        for _ in 0..<20 {
            harness.press(kVK_DownArrow)
        }
        XCTAssertEqual(model.shortcutSelection.cursor, "s19")
        XCTAssertGreaterThan(list.contentView.bounds.minY, 100)
        try assertIsInList("Edit Open shortcut-19.example")

        model.shortcutSelection.select("s59")
        settleScrolling()
        try assertIsInList("Edit Open shortcut-59.example")
        model.shortcutSelection.select("s0")
        settleScrolling()
        try assertIsInList("Edit Open shortcut-0.example")
    }

    func testFilteringStartsAtTheTop() throws {
        try scroll(try harness.list(), to: 1)
        model.searchText = "example"
        settleScrolling()
        XCTAssertEqual(try harness.list().contentView.bounds.minY, 0, accuracy: 1)
    }

    func testANewShortcutIsScrolledToEvenIfTheFilterHidIt() throws {
        for (name, filter) in [("plain", ""), ("hidden", "shortcut-1.example")] {
            model.searchText = filter
            model.newShortcut()
            harness.settle()
            let editor = try XCTUnwrap(model.shortcutEditor)
            editor.draft.category = .links
            editor.draft.url = "https://\(name).example"
            editor.draft.keys = try KeyChord(name == "plain" ? "ctrl+cmd+f11" : "ctrl+cmd+f12")
            model.saveShortcutEditor()
            settleScrolling()
            XCTAssertEqual(model.searchText, "")
            try assertIsInList("Edit Open \(name).example")
        }
    }

    func testRowsOutOfViewAreNotCreated() throws {
        let edits = harness.accessibilityLabels().filter { $0.hasPrefix("Edit Open") }
        XCTAssertTrue((8...30).contains(edits.count), "\(edits.count)")
    }

    func testAWindowSavedByAnOlderVersionGrows() {
        harness.window.contentMinSize = .zero
        harness.window.setContentSize(NSSize(width: 600, height: 420))
        harness.window.growToMinimumSize()
        XCTAssertGreaterThanOrEqual(harness.window.contentLayoutRect.height, MainWindow.minimumSize.height)
        XCTAssertGreaterThanOrEqual(harness.window.contentLayoutRect.width, MainWindow.minimumSize.width)
    }

    private static func shortcuts(count: Int) -> [ShortcutRule] {
        let modifiers = ["option", "ctrl+option", "ctrl+shift"]
        return (0..<count).map { index in
            let letter = Array("abcdefghijklmnopqrstuvwxyz")[index % 26]
            return ShortcutRule(
                id: "s\(index)", enabled: true, keys: try! KeyChord("\(modifiers[index / 26])+\(letter)"),
                scope: .global(exceptApps: []), action: .openURL("https://shortcut-\(index).example")
            )
        }
    }

    /// Scrolling to an editor waits for it to open.
    private func settleScrolling() {
        for _ in 0..<4 {
            harness.settle()
        }
    }

    @discardableResult
    private func scroll(_ list: NSScrollView, to fraction: CGFloat) throws -> CGFloat {
        let document = try XCTUnwrap(list.documentView)
        let offset = (document.frame.height - list.contentSize.height) * fraction
        document.scroll(NSPoint(x: 0, y: offset))
        harness.settle()
        return offset
    }

    private func frame(of label: String) throws -> NSRect {
        let elements = harness.accessibilityElements()
        return try XCTUnwrap(elements.first { $0.label == label }, "\(label) in \(elements.map(\.label))").frame
    }

    private func screenFrame(of view: NSView) -> NSRect {
        harness.window.convertToScreen(view.convert(view.bounds, to: nil))
    }

    private func assertIsInList(_ label: String, line: UInt = #line) throws {
        let list = screenFrame(of: try harness.list()).insetBy(dx: -1, dy: -1)
        XCTAssertTrue(list.contains(try frame(of: label)), label, line: line)
    }

    private func assertButtonsAreVisible(
        _ save: String, _ context: String, isInList: Bool = true, line: UInt = #line
    ) throws {
        let page = harness.window.convertToScreen(harness.window.contentLayoutRect)
        let container = isInList ? screenFrame(of: try harness.list()) : page
        for label in [save, "Cancel"] {
            let frame = try frame(of: label)
            XCTAssertFalse(frame.isEmpty, "\(label): \(context)", line: line)
            XCTAssertTrue(page.contains(frame) && container.contains(frame), "\(label): \(context), \(frame) in \(container)", line: line)
        }
    }
}
