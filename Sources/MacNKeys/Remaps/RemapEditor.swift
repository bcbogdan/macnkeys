import Combine
import Foundation
import MacNKeysCore

/// A remap being created or changed.
@MainActor
final class RemapEditor: ObservableObject {
    let id = UUID()
    @Published var draft: RemapDraft
    /// The remap as it was when editing began. `nil` for a new one.
    private(set) var original: KeyRemap?
    private var initialDraft: RemapDraft

    init(original: KeyRemap?, isSwap: Bool = false) {
        let draft = original.map(RemapDraft.init(remap:)) ?? RemapDraft(isSwap: isSwap)
        self.original = original
        self.draft = draft
        initialDraft = draft
    }

    var isDirty: Bool {
        draft != initialDraft
    }

    var isNewSwap: Bool {
        original == nil && initialDraft.isSwap
    }

    func canSave(in remaps: [KeyRemap]) -> Bool {
        isDirty && !draft.remaps().isEmpty && !issues(in: remaps).contains(where: \.blocksSaving)
    }

    func issues(in remaps: [KeyRemap]) -> [RemapDraftIssue] {
        draft.newIssues(in: remaps, replacingID: original?.id)
    }

    /// The row's switch stays usable while its remap is edited. That is not a change made behind the editor's back.
    func remapWasSwitched(_ isEnabled: Bool) {
        original?.enabled = isEnabled
        initialDraft.enabled = isEnabled
        draft.enabled = isEnabled
    }
}

/// What an import from Karabiner-Elements would do, shown before anything is saved.
enum RemapImport: Equatable {
    case plan(RemapImportPlan)
    case failed(String)

    var added: [KeyRemap] {
        guard case .plan(let plan) = self else {
            return []
        }

        return plan.added
    }
}
