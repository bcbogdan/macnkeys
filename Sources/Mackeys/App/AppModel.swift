import Combine
import Foundation
import MackeysCore

/// State and commands shared by the window, its sheets, the main menu and the menu bar item.
@MainActor
final class AppModel: ObservableObject {
    enum Sheet: Identifiable {
        case shortcut(ShortcutEditorRequest)
        case remap(RemapEditorRequest)
        case karabinerImport
        case addPausedApps

        var id: String {
            switch self {
            case .shortcut(let request): return request.id.uuidString
            case .remap(let request): return request.id.uuidString
            case .karabinerImport: return "karabinerImport"
            case .addPausedApps: return "addPausedApps"
            }
        }
    }

    let appState: MackeysAppState
    let remapController: RemapController
    let permissions: PermissionsModel
    let loginItem: LoginItemModel
    let apps: AppDirectory
    let readKarabinerConfig: () throws -> Data
    let undoManager = UndoManager()

    @Published var section: SidebarSection? = .shortcuts
    @Published var searchText = ""
    @Published var category: ShortcutCategory?
    @Published var selectedShortcuts: Set<String> = []
    @Published var selectedRemaps: Set<String> = []
    @Published var selectedPausedApps: Set<String> = []
    @Published var sheet: Sheet?
    @Published private(set) var searchFocusRequests = 0
    var isDraftDirty = false

    init(
        appState: MackeysAppState,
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

    func newShortcut() {
        guard sheet == nil, appState.canEditConfig else {
            return
        }

        section = .shortcuts
        sheet = .shortcut(ShortcutEditorRequest(draft: ShortcutDraft(), original: nil))
    }

    func newRemap(isSwap: Bool = false) {
        guard sheet == nil, appState.canEditConfig else {
            return
        }

        sheet = .remap(RemapEditorRequest(draft: RemapDraft(isSwap: isSwap), original: nil))
    }

    func editShortcut(id: String) {
        guard sheet == nil, appState.canEditConfig, let rule = appState.shortcutRules.first(where: { $0.id == id }) else {
            return
        }

        sheet = .shortcut(ShortcutEditorRequest(draft: ShortcutDraft(rule: rule), original: rule))
    }

    func editRemap(id: String) {
        guard sheet == nil, appState.canEditConfig, let remap = appState.remaps.first(where: { $0.id == id }) else {
            return
        }

        sheet = .remap(RemapEditorRequest(draft: RemapDraft(remap: remap), original: remap))
    }

    func editSelection() {
        switch section {
        case .shortcuts: selectedShortcuts.onlyElement.map(editShortcut(id:))
        case .remaps: selectedRemaps.onlyElement.map(editRemap(id:))
        case .pausedApps, .general, .permissions, nil: break
        }
    }

    func deleteSelection() {
        switch section {
        case .shortcuts: deleteShortcuts(ids: selectedShortcuts)
        case .remaps: deleteRemaps(ids: selectedRemaps)
        case .pausedApps: removePausedApps(selectedPausedApps)
        case .general, .permissions, nil: break
        }
    }

    func deleteShortcuts(ids: Set<String>) {
        if appState.attemptEdit({ try appState.deleteShortcuts(ids: ids, undoManager: undoManager) }) {
            selectedShortcuts.subtract(ids)
        }
    }

    func deleteRemaps(ids: Set<String>) {
        if appState.attemptEdit({ try appState.deleteRemaps(ids: ids, undoManager: undoManager) }) {
            selectedRemaps.subtract(ids)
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
        setPaused(false, inApps: bundleIDs)
        selectedPausedApps.subtract(bundleIDs)
    }

    func focusSearch() {
        section = .shortcuts
        searchFocusRequests += 1
    }

    func closeSheet() {
        sheet = nil
        isDraftDirty = false
        appState.editErrorMessage = nil
    }
}

struct ShortcutEditorRequest {
    let id = UUID()
    let draft: ShortcutDraft
    /// `nil` for a new shortcut.
    let original: ShortcutRule?

    var replacingID: String? { original?.id }
}

struct RemapEditorRequest {
    let id = UUID()
    let draft: RemapDraft
    /// `nil` for a new remap.
    let original: KeyRemap?

    var replacingID: String? { original?.id }
}

private extension Set {
    var onlyElement: Element? {
        count == 1 ? first : nil
    }
}
