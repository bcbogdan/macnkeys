import MacNKeysCore

extension AppModel {
    func newRemap(isSwap: Bool = false) {
        openRemapEditor { RemapEditor(original: nil, isSwap: isSwap) }
    }

    func editRemap(id: String) {
        guard let remap = appState.remaps.first(where: { $0.id == id }), remapEditor?.original?.id != id else {
            return
        }

        openRemapEditor { [self] in
            remapSelection.select(id)
            return RemapEditor(original: remap)
        }
    }

    private func openRemapEditor(_ make: @escaping () -> RemapEditor) {
        guard appState.canEditConfig else {
            return
        }

        confirmDiscard(ifNeeded: remapEditor?.isDirty == true) { [self] in
            closeRemapEditor()
            remapEditor = make()
        }
    }

    func cancelRemapEditor() {
        confirmDiscard(ifNeeded: remapEditor?.isDirty == true, then: closeRemapEditor)
    }

    private func closeRemapEditor() {
        remapEditor = nil
        remapImport = nil
        appState.editErrorMessage = nil
    }

    func saveRemapEditor() {
        guard let editor = remapEditor, editor.canSave(in: appState.remaps), appState.canEditConfig else {
            return
        }

        let remaps = editor.draft.remaps(id: editor.original?.id)
        let isSaved = appState.attemptEdit {
            if let original = editor.original, let remap = remaps.first {
                try appState.saveRemap(remap, replacingID: original.id, original: original)
            } else {
                try appState.addRemaps(remaps, undoManager: undoManager)
            }
        }
        if isSaved {
            closeRemapEditor()
        }
    }

    func setRemapsEnabled(_ isEnabled: Bool, ids: Set<String>) {
        let isSaved = appState.attemptEdit { try appState.setRemapsEnabled(ids: ids, isEnabled: isEnabled) }
        if isSaved, let editor = remapEditor, let id = editor.original?.id, ids.contains(id) {
            editor.remapWasSwitched(isEnabled)
        }
    }

    func deleteRemaps(ids: Set<String>) {
        let order = appState.remaps.map(\.id)
        guard !ids.isEmpty, appState.canEditConfig else {
            return
        }

        let isEdited = remapEditor?.original.map { ids.contains($0.id) } == true
        confirmDiscard(ifNeeded: isEdited && remapEditor?.isDirty == true) { [self] in
            guard appState.attemptEdit({ try appState.deleteRemaps(ids: ids, undoManager: undoManager) }) else {
                return
            }

            remapSelection.willDelete(ids, in: order)
            if isEdited {
                closeRemapEditor()
            }
        }
    }

    func beginRemapImport() {
        guard appState.canEditConfig else {
            return
        }

        confirmDiscard(ifNeeded: remapEditor?.isDirty == true) { [self] in
            closeRemapEditor()
            remapImport = makeRemapImport()
        }
    }

    func cancelRemapImport() {
        remapImport = nil
    }

    func confirmRemapImport() {
        // Remaps may have changed since the preview was made. Then show the new one instead of saving something unseen.
        let current = makeRemapImport()
        guard current == remapImport else {
            remapImport = current
            return
        }

        if !current.added.isEmpty,
           appState.attemptEdit({ try appState.addRemaps(current.added, undoManager: undoManager) }) {
            remapImport = nil
        }
    }

    private func makeRemapImport() -> RemapImport {
        do {
            return .plan(RemapImportPlan(
                result: try KarabinerImporter().importRemaps(from: readKarabinerConfig()),
                existing: appState.remaps,
                devices: remapController.deviceStates.map(\.device)
            ))
        } catch let error as KarabinerImportError {
            return .failed(error.localizedDescription)
        } catch {
            return .failed("No readable Karabiner-Elements configuration was found. \(error.localizedDescription)")
        }
    }
}
