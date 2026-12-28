import MacNKeysCore
import SwiftUI
import XCTest
@testable import MacNKeys

/// Hosts the real window, because the worst failures here are crashes while SwiftUI rebuilds views.
@MainActor
final class MainWindowRenderingTests: XCTestCase {
    private var harness: WindowHarness!
    private var model: AppModel { harness.model }

    override func setUpWithError() throws {
        harness = try WindowHarness()
    }

    override func tearDown() {
        harness.close()
        harness = nil
    }

    func testEveryPageRendersAtEverySize() {
        for size in [MainWindow.defaultSize, MainWindow.minimumSize, NSSize(width: 1400, height: 900)] {
            harness.window.setContentSize(size)
            for page in AppPage.allCases {
                model.page = page
                harness.settle()
            }
        }
    }

    func testEveryPageRendersInBothAppearances() throws {
        XCTAssertNil(harness.window.appearance, "The window must follow the system")
        let background = try XCTUnwrap(harness.window.backgroundColor)
        var brightness: [CGFloat] = []

        for name in [NSAppearance.Name.aqua, .darkAqua] {
            harness.window.appearance = NSAppearance(named: name)
            for page in AppPage.allCases {
                model.page = page
                harness.settle()
            }
            harness.window.effectiveAppearance.performAsCurrentDrawingAppearance {
                brightness.append(background.usingColorSpace(.sRGB)?.brightnessComponent ?? 0)
            }
        }
        XCTAssertGreaterThan(brightness[0], 0.9)
        XCTAssertLessThan(brightness[1], 0.2)
    }

    func testShortcutRowsSurviveFilteringSelectionAndResizing() {
        model.shortcutSelection.select("s1")
        harness.settle()
        for text in ["maximize", "nothing matches", ""] {
            model.searchText = text
            harness.settle()
        }
        for category in ShortcutCategory.allCases + [nil] {
            model.category = category
            harness.settle()
        }
        harness.window.setContentSize(MainWindow.minimumSize)
        harness.settle()
    }

    func testEditorRendersForEveryActionAndScope() throws {
        model.newShortcut()
        harness.settle()
        let editor = try XCTUnwrap(model.shortcutEditor)

        for category in ShortcutCategory.allCases {
            editor.draft.category = category
            harness.settle()
        }
        editor.draft.category = .windows
        for action in WindowAction.allCases {
            editor.draft.windowAction = action
        }
        editor.draft.scope = .selectedApps
        editor.draft.scopeApps = ["com.apple.mail", "com.example.missing"]
        harness.settle()
    }

    func testEditingEveryShortcutInTurn() {
        for id in model.appState.shortcutRules.map(\.id) {
            model.editShortcut(id: id)
            harness.settle()
            XCTAssertEqual(model.shortcutEditor?.original?.id, id)
        }
    }

    func testRecorderRendersWhileRecordingAndStopsWhenThePageChanges() throws {
        model.newShortcut()
        harness.settle()
        let recorder = try XCTUnwrap(model.shortcutEditor?.recorder)
        XCTAssertFalse(harness.hotkeys.registered.isEmpty)

        recorder.send(.start)
        recorder.send(.modifiersChanged(.option))
        harness.settle()
        XCTAssertTrue(harness.hotkeys.registered.isEmpty)

        model.page = .settings
        harness.settle()
        XCTAssertFalse(recorder.recorder.isRecording)
        XCTAssertFalse(harness.hotkeys.registered.isEmpty)
        XCTAssertNotNil(model.shortcutEditor, "The draft waits for the user to come back")
    }

    func testPickersAndRemapEditors() throws {
        model.page = .pausedApps
        model.isAddingPausedApps = true
        harness.settle()

        model.page = .remaps
        model.newRemap(isSwap: true)
        harness.settle()
        model.editRemap(id: "combo")
        harness.settle()
        let editor = try XCTUnwrap(model.remapEditor)
        editor.draft.modifiers = []
        editor.draft.from = .f7
        harness.settle()

        model.discardRequest = nil
        editor.draft = RemapDraft(remap: Fixtures.remaps[1])
        model.beginRemapImport()
        harness.settle()
        XCTAssertEqual(model.remapImport?.added.count, 1)
    }

    func testListsOfThePickersRender() {
        let apps = AppDirectory(loadInstalled: { Fixtures.installedApps })
        let views = VStack {
            AppPicker(apps: apps, onChoose: { _ in })
            SearchableList(
                prompt: "Search", sections: [.init(title: "Keys", items: [.init(id: "a", title: "A")])],
                query: .constant("a"), current: "a", onChoose: { _ in }, onCancel: {}
            )
        }
        harness.window.contentView = NSHostingView(rootView: views)
        harness.settle()
    }

    func testTheEditorStaysOpenWhenAFilterHidesItsRow() throws {
        model.editShortcut(id: "s4")
        harness.settle()
        let editor = try XCTUnwrap(model.shortcutEditor)
        editor.recorder.send(.start)

        for text in ["safari", "nothing matches", ""] {
            model.searchText = text
            harness.settle()
            XCTAssertIdentical(model.shortcutEditor, editor)
            XCTAssertFalse(editor.recorder.recorder.isRecording, "Moving the editor must not leave hotkeys suspended")
        }
        XCTAssertFalse(harness.hotkeys.registered.isEmpty)
    }

    func testListsRenderWithoutRows() throws {
        model.deleteShortcuts(ids: Set(model.appState.shortcutRules.map(\.id)))
        harness.settle()
        model.newShortcut()
        harness.settle()

        model.page = .remaps
        model.deleteRemaps(ids: ["caps", "combo"])
        harness.settle()
        model.newRemap()
        harness.settle()

        model.page = .pausedApps
        model.removePausedApps(Set(model.appState.pausedApps))
        harness.settle()
        XCTAssertEqual(model.appState.pausedApps, [])
    }

    /// The buttons are invisible until the pointer is on the row, which VoiceOver never is.
    func testRowButtonsAreAlwaysAccessible() {
        let labels = harness.accessibilityLabels()
        XCTAssertTrue(labels.contains("Edit Open Safari"), "\(labels)")
        XCTAssertTrue(labels.contains("Delete Open Safari"), "\(labels)")
    }

    func testReloadingTheConfigWhileEditing() throws {
        model.editShortcut(id: "s0")
        harness.settle()
        try XCTUnwrap(model.shortcutEditor).draft.hideIfFrontmost = true

        try harness.store.save(MacNKeysConfig(version: 1, shortcuts: Array(Fixtures.shortcuts.dropFirst())))
        model.appState.reloadConfig()
        harness.settle()
        model.saveShortcutEditor()
        harness.settle()

        XCTAssertNotNil(model.appState.editErrorMessage, "The shortcut being edited is gone")
        XCTAssertNotNil(model.shortcutEditor)

        try Data("{ broken".utf8).write(to: harness.store.configURL)
        model.appState.reloadConfig()
        harness.settle()
        XCTAssertFalse(model.appState.canEditConfig)
    }

    func testSwitchingRowsAndPausing() throws {
        model.setShortcutsEnabled(false, ids: ["s0", "s4"])
        model.appState.pauseShortcuts(for: 60)
        harness.settle()
        XCTAssertEqual(try harness.store.load().shortcuts.filter { !$0.enabled }.map(\.id), ["s0", "s4"])

        model.page = .remaps
        model.setRemapsEnabled(false, ids: ["caps"])
        model.remapController.disableAll()
        harness.settle()
        XCTAssertEqual(try harness.store.load().remaps.map(\.enabled), [false, true])
    }

    func testABrokenConfigRendersOnEveryPage() throws {
        let broken = try WindowHarness(isConfigValid: false)
        defer { broken.close() }

        for page in AppPage.allCases {
            broken.model.page = page
            broken.settle()
        }
        broken.model.newShortcut()
        XCTAssertNil(broken.model.shortcutEditor)
    }

    func testPagesCanBeClickedInTheToolbar() {
        let middle = harness.window.frame.width / 2
        let toolbarHeight = harness.window.frame.height - harness.window.contentLayoutRect.height
        for x in stride(from: middle - 220, through: middle + 220, by: 20) {
            harness.click(CGPoint(x: x, y: toolbarHeight / 2))
            if model.page == .remaps {
                return
            }
        }
        XCTFail("No click reached the Key remaps item")
    }
}
