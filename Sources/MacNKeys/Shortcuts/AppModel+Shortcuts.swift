import MacNKeysCore

/// Everything the shortcut list is made from.
struct ShortcutListInputs: Equatable {
    let rules: [ShortcutRule]
    let registrationFailures: [HotkeyRegistrationFailure]
    let configWarnings: [ConfigWarning]
    let appsRevision: Int
    let keyboardLayoutID: String?
}

extension AppModel {
    var shortcutText: ShortcutText {
        ShortcutText(appName: apps.name(for:))
    }

    /// Kept until its inputs change: every arrow key and every row on screen depends on it.
    var shortcutList: ShortcutList {
        let inputs = ShortcutListInputs(
            rules: appState.shortcutRules,
            registrationFailures: appState.hotkeyRegistrationFailures,
            configWarnings: appState.configWarnings,
            appsRevision: apps.revision,
            keyboardLayoutID: KeyboardLayoutLabels.layoutID
        )
        if let cachedShortcutList, cachedShortcutList.inputs == inputs {
            return cachedShortcutList.list
        }

        let list = ShortcutList(
            rules: inputs.rules,
            text: shortcutText,
            registrationFailures: inputs.registrationFailures,
            configWarnings: inputs.configWarnings,
            isAppMissing: apps.isMissing
        )
        cachedShortcutList = (inputs, list)
        return list
    }

    var visibleShortcuts: [ShortcutRow] {
        shortcutList.rows(matching: searchText, category: category, appName: apps.name(for:))
    }

    func dropHiddenShortcuts() {
        // The editor may move to or from its row, and its old view only disappears once it has faded out.
        shortcutEditor?.recorder.send(.stop)
        shortcutSelection.keep(only: visibleShortcuts.map(\.id))
    }

    func newShortcut() {
        guard appState.canEditConfig else {
            return
        }

        page = .shortcuts
        if shortcutEditor == nil || shortcutEditor?.original != nil {
            openShortcutEditor(for: nil)
        }
    }

    func editShortcut(id: String) {
        guard appState.canEditConfig, let rule = appState.shortcutRules.first(where: { $0.id == id }),
              shortcutEditor?.original?.id != id else {
            return
        }

        shortcutSelection.select(id)
        openShortcutEditor(for: rule)
    }

    private func openShortcutEditor(for rule: ShortcutRule?) {
        confirmDiscard(ifNeeded: shortcutEditor?.isDirty == true) { [self] in
            closeShortcutEditor()
            shortcutEditor = ShortcutEditor(original: rule, suspender: appState)
        }
    }

    func cancelShortcutEditor() {
        confirmDiscard(ifNeeded: shortcutEditor?.isDirty == true, then: closeShortcutEditor)
    }

    private func closeShortcutEditor() {
        shortcutEditor?.recorder.send(.stop)
        shortcutEditor = nil
        appState.editErrorMessage = nil
    }

    func saveShortcutEditor() {
        guard let editor = shortcutEditor, editor.canSave, appState.canEditConfig, let action = editor.draft.action else {
            return
        }

        let id = editor.original?.id ?? appState.uniqueShortcutID(basedOn: shortcutText.title(for: action))
        guard let rule = editor.draft.rule(id: id) else {
            return
        }

        let isSaved = appState.attemptEdit {
            try appState.saveShortcut(rule, replacingID: editor.original?.id, original: editor.original)
        }
        guard isSaved else {
            return
        }

        closeShortcutEditor()
        if !visibleShortcuts.contains(where: { $0.id == id }) {
            searchText = ""
            category = nil
        }
        shortcutSelection.select(id)
    }

    func setShortcutsEnabled(_ isEnabled: Bool, ids: Set<String>) {
        let isSaved = appState.attemptEdit { try appState.setShortcutsEnabled(ids: ids, isEnabled: isEnabled) }
        if isSaved, let editor = shortcutEditor, let id = editor.original?.id, ids.contains(id) {
            editor.shortcutWasSwitched(isEnabled)
        }
    }

    /// Never deletes a shortcut that the current filter hides.
    func deleteShortcuts(ids: Set<String>) {
        let order = visibleShortcuts.map(\.id)
        let ids = ids.intersection(order)
        guard !ids.isEmpty, appState.canEditConfig else {
            return
        }

        let isEdited = shortcutEditor?.original.map { ids.contains($0.id) } == true
        confirmDiscard(ifNeeded: isEdited && shortcutEditor?.isDirty == true) { [self] in
            guard appState.attemptEdit({ try appState.deleteShortcuts(ids: ids, undoManager: undoManager) }) else {
                return
            }

            shortcutSelection.willDelete(ids, in: order)
            if isEdited {
                closeShortcutEditor()
            }
        }
    }
}
