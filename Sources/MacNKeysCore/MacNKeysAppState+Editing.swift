import Foundation

extension MacNKeysAppState {
    /// Replaces the shortcut with `replacingID` in place, or appends. A new or changed chord must
    /// satisfy `KeyChordPolicy`.
    /// - Parameter original: the shortcut as it was when editing began. Saving fails if it changed since.
    public func saveShortcut(
        _ shortcut: ShortcutRule,
        replacingID: String? = nil,
        original: ShortcutRule? = nil
    ) throws {
        try updateConfig { config in
            let index = config.shortcuts.firstIndex { $0.id == replacingID }
            if let original, index.map({ config.shortcuts[$0] }) != original {
                throw ConfigError.itemChangedOnDisk
            }

            if index.map({ config.shortcuts[$0].keys }) != shortcut.keys {
                try KeyChordPolicy.validateForEditing(shortcut.keys)
            }

            if let index {
                config.shortcuts[index] = shortcut
            } else {
                config.shortcuts.append(shortcut)
            }
        }
    }

    public func deleteShortcuts(ids: Set<String>, undoManager: UndoManager? = nil) throws {
        guard shortcutRules.contains(where: { ids.contains($0.id) }) else {
            return
        }

        var removed: [RemovedItem<ShortcutRule>] = []
        try updateConfig { removed = $0.shortcuts.removeItems(ids: ids) }

        registerUndo(in: undoManager, named: removed.count == 1 ? "Delete Shortcut" : "Delete Shortcuts") {
            try $0.restoreShortcuts(removed, undoManager: undoManager)
        }
    }

    public func setShortcutsEnabled(ids: Set<String>, isEnabled: Bool) throws {
        guard shortcutRules.contains(where: { ids.contains($0.id) && $0.enabled != isEnabled }) else {
            return
        }

        try updateConfig { config in
            for index in config.shortcuts.indices where ids.contains(config.shortcuts[index].id) {
                config.shortcuts[index].enabled = isEnabled
            }
        }
    }

    public func uniqueShortcutID(basedOn name: String) -> String {
        ShortcutIDGenerator.uniqueID(basedOn: name, existingIDs: shortcutRules.map(\.id))
    }

    /// Conflicts `shortcut` would have if saved with the same `replacingID`.
    public func conflicts(for shortcut: ShortcutRule, replacingID: String? = nil) -> [ShortcutConflict] {
        ShortcutConflictDetector.conflicts(for: shortcut, in: shortcutRules, replacingID: replacingID)
    }

    public func isPaused(inApp bundleID: String) -> Bool {
        pausedApps.contains(bundleID)
    }

    public func setPaused(_ isPaused: Bool, inApp bundleID: String, undoManager: UndoManager? = nil) throws {
        guard isPaused != self.isPaused(inApp: bundleID) else {
            return
        }

        try updateConfig { config in
            if isPaused {
                config.pausedApps.append(bundleID)
            } else {
                config.pausedApps.removeAll { $0 == bundleID }
            }
        }

        registerUndo(in: undoManager, named: isPaused ? "Pause in App" : "Remove Paused App") {
            try $0.setPaused(!isPaused, inApp: bundleID, undoManager: undoManager)
        }
    }

    /// Runs an edit started in the UI. A failure ends up in `editErrorMessage`.
    /// - Returns: whether the edit was saved.
    @discardableResult
    public func attemptEdit(_ edit: () throws -> Void) -> Bool {
        do {
            try edit()
            editErrorMessage = nil
            return true
        } catch {
            editErrorMessage = error.localizedDescription
            return false
        }
    }

    /// `undo` must only add to or remove from the current config, never replace it, because it is
    /// repeated once on the reloaded config if the file was changed outside MacNKeys.
    func registerUndo(
        in undoManager: UndoManager?,
        named name: String,
        undo: @escaping @MainActor (MacNKeysAppState) throws -> Void
    ) {
        undoManager?.registerUndo(withTarget: self) { state in
            MainActor.assumeIsolated {
                _ = state.attemptEdit {
                    do {
                        try undo(state)
                    } catch ConfigError.changedOnDisk {
                        try undo(state)
                    }
                }
            }
        }
        undoManager?.setActionName(name)
    }

    /// Puts deleted shortcuts back where they were, with a new ID for any whose old one was reused.
    private func restoreShortcuts(_ removed: [RemovedItem<ShortcutRule>], undoManager: UndoManager?) throws {
        var existingIDs = shortcutRules.map(\.id)
        let restored = removed.map { item in
            var rule = item.element
            if existingIDs.contains(rule.id) {
                rule.id = ShortcutIDGenerator.uniqueID(basedOn: rule.id, existingIDs: existingIDs)
            }
            existingIDs.append(rule.id)
            return RemovedItem(element: rule, index: item.index)
        }

        try updateConfig { $0.shortcuts.restore(restored) }
        registerUndo(in: undoManager, named: restored.count == 1 ? "Delete Shortcut" : "Delete Shortcuts") {
            try $0.deleteShortcuts(ids: Set(restored.map(\.element.id)), undoManager: undoManager)
        }
    }
}
