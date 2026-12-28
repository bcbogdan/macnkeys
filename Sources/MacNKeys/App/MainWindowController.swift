import AppKit
import SwiftUI

/// Shows MacNKeys as a regular app, with a Dock icon and menu bar, only while its window is open.
@MainActor
final class MainWindowController: NSObject, NSWindowDelegate {
    private let model: AppModel
    /// Keeps typing in a text field apart from undoing changes to the config.
    private let textUndoManager = UndoManager()
    private var window: MainWindow?

    init(model: AppModel) {
        self.model = model
    }

    func show() {
        let window = window ?? makeWindow()
        if self.window == nil {
            window.center()
            window.setFrameAutosaveName("MainWindow")
            window.growToMinimumSize()
        }
        self.window = window
        NSApp.setActivationPolicy(.regular)
        // The Dock icon only exists from here on.
        AppIcon.apply()
        NSApp.activate(ignoringOtherApps: true)
        window.deminiaturize(nil)
        window.makeKeyAndOrderFront(nil)
    }

    func makeWindow() -> MainWindow {
        MainWindow(model: model, delegate: self)
    }

    func windowWillReturnUndoManager(_ window: NSWindow) -> UndoManager? {
        window.firstResponder is NSText ? textUndoManager : model.undoManager
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
        model.shortcutEditor?.recorder.send(.stop)
        model.appState.endRecording()
        NSApp.setActivationPolicy(.accessory)
    }
}
