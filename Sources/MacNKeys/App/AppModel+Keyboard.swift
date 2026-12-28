import MacNKeysCore

enum ListKey: Equatable {
    case move(Int, extending: Bool)
    case open
    case delete
    case cancel
}

extension AppModel {
    /// - Parameter isTyping: whether a text field has the focus, which then keeps the arrow keys and Delete.
    /// - Returns: false if the key should do what it normally does.
    func handle(_ key: ListKey, isTyping: Bool) -> Bool {
        switch key {
        case .cancel:
            return closeEditor() || (!isTyping && clearSelection())
        case .open where isEditorOpen:
            saveEditor()
            return true
        default:
            break
        }

        guard !isTyping, !isEditorOpen, page != .settings else {
            return false
        }

        switch key {
        case .move(let offset, let extending): updateSelection { $0.move(by: offset, extending: extending, in: $1) }
        case .open: editSelection()
        case .delete: deleteSelection()
        case .cancel: break
        }
        return true
    }

    func selectAll() {
        updateSelection { $0.selectAll(in: $1) }
    }

    func moveFocusToList() {
        updateSelection { $0.move(by: 1, in: $1) }
    }

    func deleteSelection() {
        switch page {
        case .shortcuts: deleteShortcuts(ids: shortcutSelection.ids)
        case .remaps: deleteRemaps(ids: remapSelection.ids)
        case .pausedApps: removePausedApps(pausedAppSelection.ids)
        case .settings: break
        }
    }

    var hasSelection: Bool {
        switch page {
        case .shortcuts: return !shortcutSelection.ids.isEmpty
        case .remaps: return !remapSelection.ids.isEmpty
        case .pausedApps: return !pausedAppSelection.ids.isEmpty
        case .settings: return false
        }
    }

    var isEditorOpen: Bool {
        switch page {
        case .shortcuts: return shortcutEditor != nil
        case .remaps: return remapEditor != nil || remapImport != nil
        case .pausedApps: return isAddingPausedApps
        case .settings: return false
        }
    }

    private func editSelection() {
        switch page {
        case .shortcuts: shortcutSelection.ids.onlyElement.map(editShortcut(id:))
        case .remaps: remapSelection.ids.onlyElement.map(editRemap(id:))
        case .pausedApps, .settings: break
        }
    }

    private func saveEditor() {
        switch page {
        case .shortcuts: saveShortcutEditor()
        case .remaps where remapImport != nil: confirmRemapImport()
        case .remaps: saveRemapEditor()
        case .pausedApps, .settings: break
        }
    }

    private func closeEditor() -> Bool {
        guard isEditorOpen else {
            return false
        }

        switch page {
        case .shortcuts: cancelShortcutEditor()
        case .remaps where remapImport != nil: cancelRemapImport()
        case .remaps: cancelRemapEditor()
        case .pausedApps: isAddingPausedApps = false
        case .settings: break
        }
        return true
    }

    private func clearSelection() -> Bool {
        guard hasSelection else {
            return false
        }

        updateSelection { selection, _ in selection.clear() }
        return true
    }

    private func updateSelection(_ update: (inout ListSelection, _ order: [String]) -> Void) {
        switch page {
        case .shortcuts: update(&shortcutSelection, visibleShortcuts.map(\.id))
        case .remaps: update(&remapSelection, appState.remaps.map(\.id))
        case .pausedApps: update(&pausedAppSelection, appState.pausedApps)
        case .settings: break
        }
    }
}

private extension Set {
    var onlyElement: Element? {
        count == 1 ? first : nil
    }
}
