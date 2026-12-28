import MacNKeysCore
import SwiftUI

struct ShortcutEditorView: View {
    @ObservedObject var editor: ShortcutEditor
    @ObservedObject var model: AppModel
    @ObservedObject var appState: MacNKeysAppState
    @ObservedObject var apps: AppDirectory

    init(editor: ShortcutEditor, model: AppModel) {
        self.editor = editor
        self.model = model
        appState = model.appState
        apps = model.apps
    }

    var body: some View {
        Panel(title: editor.original == nil ? "New shortcut" : "Edit shortcut") {
            Field(label: "Key combo") {
                KeyRecorderField(model: editor.recorder)
                ForEach(conflicts, id: \.message) { conflict in
                    if conflict.isWarning {
                        ProblemText(message: conflict.message)
                    } else {
                        HelpText(conflict.message)
                    }
                }
            }

            Field(label: "Action type") {
                Segmented(
                    options: [(.apps, "App"), (.windows, "Window"), (.spotify, "Spotify"), (.links, "Link"), (.system, "System")],
                    selection: $editor.draft.category
                ) { CategoryIcon(category: $0, size: 14) }
            }

            ActionFields(draft: $editor.draft, apps: apps)
            permissionNote
            ScopeField(draft: $editor.draft, apps: apps)

            PanelActions(
                hint: editor.isDirty ? editor.draft.problem?.message : nil,
                saveTitle: editor.original == nil ? "Create shortcut" : "Save changes",
                canSave: editor.canSave && appState.canEditConfig,
                onCancel: model.cancelShortcutEditor,
                onSave: model.saveShortcutEditor
            )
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
        Field(label: "Works in") {
            Segmented(
                options: [(ShortcutDraft.Scope.everywhere, "All apps"), (.selectedApps, "Only chosen apps")],
                selection: $draft.scope
            )
        }
        Field(label: draft.scope == .everywhere ? "Except in" : "Chosen apps") {
            AppChips(apps: apps, bundleIDs: $draft.scopeApps).id(draft.scope)
        }
    }
}
