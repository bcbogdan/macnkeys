import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Shows Mackeys as a regular app, with a Dock icon and menu bar, only while its window is open.
@MainActor
final class MainWindowController: NSObject, NSWindowDelegate {
    private static let contentSize = NSSize(width: 920, height: 620)
    private let model: AppModel
    private var window: NSWindow?

    init(model: AppModel) {
        self.model = model
        super.init()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(willBeginSheet(_:)),
            name: NSWindow.willBeginSheetNotification,
            object: nil
        )
    }

    func show() {
        let window = window ?? makeWindow()
        self.window = window
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window.deminiaturize(nil)
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillReturnUndoManager(_ window: NSWindow) -> UndoManager? {
        model.undoManager
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
        model.appState.endRecording()
        NSApp.setActivationPolicy(.accessory)
    }

    /// Sheets block quitting by default. `applicationShouldTerminate` asks about unsaved changes instead.
    @objc private func willBeginSheet(_ notification: Notification) {
        guard let parent = notification.object as? NSWindow else {
            return
        }

        DispatchQueue.main.async {
            parent.attachedSheet?.preventsApplicationTerminationWhenModal = false
        }
    }

    private func makeWindow() -> NSWindow {
        let window = MainWindow(
            contentRect: NSRect(origin: .zero, size: Self.contentSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        let contentView = NSHostingView(rootView: MainView().modelEnvironment(model))
        contentView.sizingOptions = []

        window.title = "Mackeys"
        window.contentView = contentView
        window.contentMinSize = NSSize(width: 840, height: 480)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.onTableKey = { [model] key in
            switch key {
            case .return: model.editSelection()
            case .delete: model.deleteSelection()
            }
        }
        window.center()
        window.setFrameAutosaveName("MainWindow")
        return window
    }
}

/// SwiftUI tables on macOS 13 offer no hook for Return, and `onKeyPress` needs macOS 14.
private final class MainWindow: NSWindow {
    enum TableKey {
        case `return`
        case delete
    }

    var onTableKey: ((TableKey) -> Void)?

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, isContentTableFocused, let key = Self.tableKey(for: event) {
            onTableKey?(key)
        } else {
            super.sendEvent(event)
        }
    }

    private var isContentTableFocused: Bool {
        (firstResponder as? NSTableView).map { $0.effectiveStyle != .sourceList } ?? false
    }

    private static func tableKey(for event: NSEvent) -> TableKey? {
        guard event.modifierFlags.isDisjoint(with: [.command, .option, .control, .shift]), !event.isARepeat else {
            return nil
        }

        switch Int(event.keyCode) {
        case kVK_Return, kVK_ANSI_KeypadEnter: return .return
        case kVK_Delete, kVK_ForwardDelete: return .delete
        default: return nil
        }
    }
}
