import MacNKeysCore
import SwiftUI

struct ShortcutsPage: View {
    @ObservedObject var model: AppModel
    @ObservedObject var appState: MacNKeysAppState
    @ObservedObject var apps: AppDirectory

    init(model: AppModel) {
        self.model = model
        appState = model.appState
        apps = model.apps
    }

    var body: some View {
        let list = model.shortcutList

        PageLayout(
            title: "MacNKeys",
            subtitle: "Every shortcut on this machine, in one place.",
            editorID: model.shortcutEditor?.id,
            searchRequests: model.searchRequests,
            cursor: model.shortcutSelection.cursor
        ) {
            Button(action: model.newShortcut) {
                Label("New shortcut", systemImage: "plus")
            }
            .buttonStyle(.theme(.primary))
            .disabled(!appState.canEditConfig)
        } content: {
            VStack(spacing: 18) {
                if let editor = model.shortcutEditor {
                    ShortcutEditorView(editor: editor, model: model).id(editor.id)
                }
                pauseNotice
                actionErrorNotice
                ShortcutFilters(model: model, list: list)
                rows(isEmpty: list.rows.isEmpty)
            }
        }
    }

    @ViewBuilder private var pauseNotice: some View {
        if let pause = appState.pause {
            Notice(kind: .info, title: title(for: pause)) {
                Button("Resume") { appState.resumeShortcuts() }
            }
        }
    }

    private func title(for pause: ShortcutPause) -> String {
        switch pause {
        case .indefinite: return "Shortcuts are paused"
        case .until(let end): return "Shortcuts are paused until \(end.formatted(date: .omitted, time: .shortened))"
        }
    }

    @ViewBuilder private var actionErrorNotice: some View {
        if let message = appState.actionErrorMessage {
            Notice(kind: .error, title: "The last shortcut failed", message: message) {
                Button("Dismiss") { appState.clearActionError() }
            }
        }
    }

    @ViewBuilder
    private func rows(isEmpty: Bool) -> some View {
        let rows = model.visibleShortcuts

        if !rows.isEmpty {
            VStack(spacing: 8) {
                ForEach(rows) { row in
                    self.row(row)
                }
            }
        } else if !isEmpty {
            EmptyList(message: "No shortcuts match. Try a different search, or create one.") {
                Button("Show all") {
                    model.searchText = ""
                    model.category = nil
                }
                .buttonStyle(.theme(.secondary, small: true))
            }
        } else if appState.loadedConfig != nil {
            EmptyList(message: "No shortcuts yet. Open apps, arrange windows, control Spotify or run Raycast commands with a key combo.") {
                EmptyView()
            }
        }
    }

    private func row(_ row: ShortcutRow) -> some View {
        ShortcutRowView(
            row: row,
            isSelected: model.shortcutSelection.ids.contains(row.id),
            isEdited: model.shortcutEditor?.original?.id == row.id,
            canEdit: appState.canEditConfig,
            onClick: { [model] modifiers in
                model.shortcutSelection.click(row.id, modifiers: modifiers, in: model.visibleShortcuts.map(\.id))
            },
            onEdit: { [model] in model.editShortcut(id: row.id) },
            onDelete: { [model] in model.deleteShortcuts(ids: [row.id]) },
            onToggle: { [model] in model.setShortcutsEnabled($0, ids: [row.id]) }
        )
        .contextMenu {
            Group {
                Button("Edit…") { model.editShortcut(id: row.id) }
                Button("Turn On") { model.setShortcutsEnabled(true, ids: model.shortcutSelection.targets(of: row.id)) }
                Button("Turn Off") { model.setShortcutsEnabled(false, ids: model.shortcutSelection.targets(of: row.id)) }
                Divider()
                Button("Delete", role: .destructive) {
                    model.deleteShortcuts(ids: model.shortcutSelection.targets(of: row.id))
                }
            }
            .disabled(!appState.canEditConfig)
        }
        .id(row.id)
    }
}

struct ShortcutRowView: View {
    let row: ShortcutRow
    let isSelected: Bool
    let isEdited: Bool
    let canEdit: Bool
    let onClick: (NSEvent.ModifierFlags) -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onToggle: (Bool) -> Void

    var body: some View {
        ListRow(
            isSelected: isSelected || isEdited,
            isDimmed: !row.rule.enabled,
            onClick: onClick,
            onDoubleClick: onEdit
        ) {
            Keycaps(parts: row.keyParts)
                .frame(minWidth: 124, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(row.spokenKeys)
            RowText(
                title: row.title,
                detail: row.detail,
                isDimmed: !row.rule.enabled,
                problems: row.warnings.map { RowProblem(message: $0) }
            ) {
                CategoryIcon(category: row.category)
            }
        } actions: {
            Group {
                RowActions(
                    name: row.title, isOn: row.rule.enabled, onEdit: onEdit, onDelete: onDelete, onToggle: onToggle
                )
            }
            .disabled(!canEdit)
        }
    }
}
