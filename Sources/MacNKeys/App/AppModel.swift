import AppKit
import Combine
import MacNKeysCore

/// State and commands shared by the pages, the main menu and the menu bar item.
///
/// Editors live here rather than in their views, so that a draft survives switching pages or closing the window.
@MainActor
final class AppModel: ObservableObject {
    struct DiscardRequest {
        let perform: () -> Void
    }

    let appState: MacNKeysAppState
    let remapController: RemapController
    let permissions: PermissionsModel
    let loginItem: LoginItemModel
    let apps: AppDirectory
    let readKarabinerConfig: () throws -> Data
    let undoManager = UndoManager()

    @Published var page: AppPage = .shortcuts
    @Published var searchText = "" { didSet { dropHiddenShortcuts() } }
    @Published var category: ShortcutCategory? { didSet { dropHiddenShortcuts() } }
    @Published var shortcutSelection = ListSelection()
    @Published var remapSelection = ListSelection()
    @Published var pausedAppSelection = ListSelection()
    @Published var shortcutEditor: ShortcutEditor?
    @Published var remapEditor: RemapEditor?
    @Published var remapImport: RemapImport?
    @Published var isAddingPausedApps = false
    /// Waits for the user to confirm losing unsaved changes.
    @Published var discardRequest: DiscardRequest?
    @Published private(set) var searchRequests = 0
    var cachedShortcutList: (inputs: ShortcutListInputs, list: ShortcutList)?

    init(
        appState: MacNKeysAppState,
        remapController: RemapController,
        permissions: PermissionsModel,
        loginItem: LoginItemModel,
        apps: AppDirectory,
        readKarabinerConfig: @escaping () throws -> Data
    ) {
        self.appState = appState
        self.remapController = remapController
        self.permissions = permissions
        self.loginItem = loginItem
        self.apps = apps
        self.readKarabinerConfig = readKarabinerConfig
    }

    var isDraftDirty: Bool {
        shortcutEditor?.isDirty == true || remapEditor?.isDirty == true
    }

    func focusSearch() {
        page = .shortcuts
        searchRequests += 1
    }

    func revealConfig() {
        if let path = appState.configPath {
            NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: path)])
        }
    }

    func confirmDiscard(ifNeeded isDirty: Bool, then perform: @escaping () -> Void) {
        if isDirty {
            discardRequest = DiscardRequest(perform: perform)
        } else {
            perform()
        }
    }

    func setPaused(_ isPaused: Bool, inApps bundleIDs: Set<String>) {
        appState.attemptEdit {
            for bundleID in bundleIDs.sorted() {
                try appState.setPaused(isPaused, inApp: bundleID, undoManager: undoManager)
            }
        }
    }

    func removePausedApps(_ bundleIDs: Set<String>) {
        guard appState.canEditConfig else {
            return
        }

        var selection = pausedAppSelection
        selection.willDelete(bundleIDs, in: appState.pausedApps)
        setPaused(false, inApps: bundleIDs)
        if appState.editErrorMessage == nil {
            pausedAppSelection = selection
        }
    }
}

extension ListSelection {
    mutating func click(_ id: String, modifiers: NSEvent.ModifierFlags, in order: [String]) {
        if modifiers.contains(.shift) {
            extend(to: id, in: order)
        } else if modifiers.contains(.command) {
            toggle(id)
        } else {
            select(id)
        }
    }

    /// What a command on `id` applies to: the whole selection if `id` is part of it.
    func targets(of id: String) -> Set<String> {
        ids.contains(id) ? ids : [id]
    }
}
