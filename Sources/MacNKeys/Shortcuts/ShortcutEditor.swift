import Combine
import Foundation
import MacNKeysCore

/// A shortcut being created or changed.
@MainActor
final class ShortcutEditor: ObservableObject {
    let id = UUID()
    let recorder: ShortcutRecorderModel
    @Published var draft: ShortcutDraft
    /// The shortcut as it was when editing began. `nil` for a new one.
    private(set) var original: ShortcutRule?
    private var initialDraft: ShortcutDraft
    private var cancellable: AnyCancellable?

    init(original: ShortcutRule?, suspender: HotkeySuspending) {
        let draft = original.map(ShortcutDraft.init(rule:)) ?? ShortcutDraft()
        self.original = original
        self.draft = draft
        initialDraft = draft
        recorder = ShortcutRecorderModel(keys: draft.keys, suspender: suspender)
        cancellable = recorder.$recorder
            .map(\.keys)
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] in self?.draft.keys = $0 }
    }

    var isDirty: Bool {
        draft != initialDraft
    }

    var canSave: Bool {
        isDirty && draft.problem == nil
    }

    /// The row's switch stays usable while its shortcut is edited. That is not a change made behind the editor's back.
    func shortcutWasSwitched(_ isEnabled: Bool) {
        original?.enabled = isEnabled
        initialDraft.enabled = isEnabled
        draft.enabled = isEnabled
    }
}
