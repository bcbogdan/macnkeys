import MacNKeysCore
import SwiftUI

/// The keys and where they work on the left, what they do on the right.
struct ShortcutEditorView: View {
    @ObservedObject var editor: ShortcutEditor
    @ObservedObject var model: AppModel
    @ObservedObject var appState: MacNKeysAppState
    @ObservedObject var apps: AppDirectory
    /// False while a filter hides the row the editor belongs to.
    let isBelowRow: Bool

    init(editor: ShortcutEditor, model: AppModel, isBelowRow: Bool) {
        self.editor = editor
        self.model = model
        self.isBelowRow = isBelowRow
        appState = model.appState
        apps = model.apps
    }

    var body: some View {
        EditorDrawer(title: editor.original == nil ? "New shortcut" : "Edit shortcut", showsTitle: !isBelowRow) {
            HStack(alignment: .top, spacing: Theme.Space.l) {
                trigger.frame(width: Theme.Size.editorSidebar)
                action.frame(maxWidth: .infinity)
            }
        } actions: {
            EditorActions(
                hint: editor.isDirty ? editor.draft.problem?.message : nil,
                saveTitle: editor.original == nil ? "Create shortcut" : "Save changes",
                canSave: editor.canSave && appState.canEditConfig,
                onDelete: editor.original.map { original in { model.deleteShortcuts(ids: [original.id]) } },
                canDelete: appState.canEditConfig,
                onCancel: model.cancelShortcutEditor,
                onSave: model.saveShortcutEditor
            )
        }
    }

    private var trigger: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            KeyRecorderField(model: editor.recorder)
            ForEach(conflicts, id: \.message) { conflict in
                if conflict.isWarning {
                    ProblemText(message: conflict.message)
                } else {
                    HelpText(conflict.message)
                }
            }
            ScopeField(draft: $editor.draft, apps: apps)
        }
    }

    private var action: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            Segmented(options: ShortcutCategory.allCases, selection: $editor.draft.category, title: \.singularTitle)
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Action type")
            ActionFields(draft: $editor.draft, apps: apps)
            permissionNote
        }
    }

    @ViewBuilder private var permissionNote: some View {
        if editor.draft.category == .windows, !appState.isAccessibilityPermissionGranted {
            HStack {
                ProblemText(message: "Window shortcuts need the Accessibility permission.")
                Spacer()
                Button("Allow…") { Task { await model.permissions.request(.accessibility) } }
                    .buttonStyle(.theme(.secondary, small: true))
            }
        }
    }

    private var conflicts: [ConflictText] {
        let id = editor.original?.id ?? "\u{0}draft"
        guard let rule = editor.draft.rule(id: id) else {
            return []
        }

        return appState.conflicts(for: rule, replacingID: editor.original?.id).map {
            ConflictText($0, candidateID: id, text: model.shortcutText)
        }
    }
}

private struct ScopeField: View {
    @Binding var draft: ShortcutDraft
    @ObservedObject var apps: AppDirectory

    var body: some View {
        Segmented(options: ShortcutDraft.Scope.allCases, selection: $draft.scope) {
            $0 == .everywhere ? "All apps" : "Only chosen apps"
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Works in")

        if draft.scope == .everywhere, !draft.scopeApps.isEmpty {
            Field(label: "Except in") { chips }
        } else {
            chips
        }
    }

    private var chips: some View {
        AppChips(
            addTitle: draft.scope == .everywhere ? "Add exception" : "Add app", apps: apps, bundleIDs: $draft.scopeApps
        )
        .id(draft.scope)
    }
}

private extension ShortcutCategory {
    var singularTitle: String {
        switch self {
        case .apps: return "App"
        case .links: return "Link"
        case .windows, .spotify, .system: return title
        }
    }
}
