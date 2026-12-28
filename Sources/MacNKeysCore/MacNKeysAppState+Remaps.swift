import Foundation

extension MacNKeysAppState {
    /// Replaces the remap with `replacingID` in place, or appends.
    /// - Parameter original: the remap as it was when editing began. Saving fails if it changed since.
    public func saveRemap(_ remap: KeyRemap, replacingID: String? = nil, original: KeyRemap? = nil) throws {
        try updateConfig { config in
            let index = config.remaps.firstIndex { $0.id == replacingID }
            if let original, index.map({ config.remaps[$0] }) != original {
                throw ConfigError.itemChangedOnDisk
            }

            if let index {
                config.remaps[index] = remap
            } else {
                config.remaps.append(remap)
            }
        }
    }

    /// Adds remaps in one save, giving a new ID to any whose ID is taken.
    public func addRemaps(_ remaps: [KeyRemap], undoManager: UndoManager? = nil) throws {
        guard !remaps.isEmpty else {
            return
        }

        let added = Self.withUniqueIDs(remaps, existing: self.remaps)
        try updateConfig { $0.remaps += added }
        registerUndo(in: undoManager, named: added.count == 1 ? "Add Remap" : "Add Remaps") {
            try $0.deleteRemaps(ids: Set(added.map(\.id)), undoManager: undoManager)
        }
    }

    public func deleteRemaps(ids: Set<String>, undoManager: UndoManager? = nil) throws {
        guard remaps.contains(where: { ids.contains($0.id) }) else {
            return
        }

        var removed: [RemovedItem<KeyRemap>] = []
        try updateConfig { removed = $0.remaps.removeItems(ids: ids) }
        registerUndo(in: undoManager, named: removed.count == 1 ? "Delete Remap" : "Delete Remaps") {
            try $0.restoreRemaps(removed, undoManager: undoManager)
        }
    }

    public func setRemapsEnabled(ids: Set<String>, isEnabled: Bool) throws {
        guard remaps.contains(where: { ids.contains($0.id) && $0.enabled != isEnabled }) else {
            return
        }

        try updateConfig { config in
            for index in config.remaps.indices where ids.contains(config.remaps[index].id) {
                config.remaps[index].enabled = isEnabled
            }
        }
    }

    private func restoreRemaps(_ removed: [RemovedItem<KeyRemap>], undoManager: UndoManager?) throws {
        let elements = Self.withUniqueIDs(removed.map(\.element), existing: remaps)
        let restored = zip(elements, removed).map { RemovedItem(element: $0, index: $1.index) }

        try updateConfig { $0.remaps.restore(restored) }
        registerUndo(in: undoManager, named: restored.count == 1 ? "Delete Remap" : "Delete Remaps") {
            try $0.deleteRemaps(ids: Set(elements.map(\.id)), undoManager: undoManager)
        }
    }

    private static func withUniqueIDs(_ remaps: [KeyRemap], existing: [KeyRemap]) -> [KeyRemap] {
        var existingIDs = existing.map(\.id)
        return remaps.map { remap in
            var remap = remap
            if remap.id.isEmpty || existingIDs.contains(remap.id) {
                remap.id = ShortcutIDGenerator.uniqueID(basedOn: remap.id, existingIDs: existingIDs)
            }
            existingIDs.append(remap.id)
            return remap
        }
    }
}
