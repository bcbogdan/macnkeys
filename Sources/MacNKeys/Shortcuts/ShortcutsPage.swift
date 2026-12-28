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
            title: "Mac n Keys",
            subtitle: "Every shortcut on this Mac, in one place.",
            isBranded: true,
            model: model
        ) {
            Button(action: model.newShortcut) {
                Label("New shortcut", systemImage: "plus")
            }
            .buttonStyle(.theme(.primary))
            .disabled(!appState.canEditConfig)
        } notices: {
            pauseNotice
            actionErrorNotice
            accessibilityNotice(isNeeded: list.rows.contains { $0.category == .windows && $0.rule.enabled })
        } content: {
            if !list.rows.isEmpty {
                ShortcutFilters(model: model, list: list)
            }
            rows(isEmpty: list.rows.isEmpty)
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
    private func accessibilityNotice(isNeeded: Bool) -> some View {
        if isNeeded, !appState.isAccessibilityPermissionGranted {
            Notice(
                kind: .warning,
                title: "Window shortcuts do not work yet",
                message: "Mac n Keys needs the Accessibility permission to move and resize windows."
            ) {
                Button("Allow…") { [model] in Task { await model.permissions.request(.accessibility) } }
            }
        }
    }

    @ViewBuilder
    private func rows(isEmpty: Bool) -> some View {
        let rows = model.visibleShortcuts
        let looseEditor = model.shortcutEditor.flatMap { editor in
            rows.contains { $0.id == editor.original?.id } ? nil : editor
        }

        if !rows.isEmpty || looseEditor != nil {
            ScrollingList(
                rowCount: rows.count,
                cursor: model.shortcutSelection.cursor,
                editor: looseEditor?.id.uuidString ?? model.shortcutEditor?.original?.id,
                filter: [model.searchText, model.category, model.searchRequests]
            ) {
                if let looseEditor {
                    ShortcutEditorView(editor: looseEditor, model: model, isBelowRow: false)
                        .containsEditor()
                        .id(looseEditor.id.uuidString)
                }
                ForEach(rows) { row in
                    VStack(spacing: 0) {
                        self.row(row, isFirst: row.id == rows.first?.id)
                        if let editor = model.shortcutEditor, editor.original?.id == row.id {
                            ShortcutEditorView(editor: editor, model: model, isBelowRow: true).id(editor.id)
                        }
                    }
                    .containsEditor(row.id == model.shortcutEditor?.original?.id)
                }
            }
            .motion(Theme.Motion.standard, value: rows.map(\.id))
            .motion(Theme.Motion.standard, value: model.shortcutEditor?.id)
        }

        if rows.isEmpty, !isEmpty {
            EmptyList(title: "No shortcuts match", picture: .mark) {
                Button("Show all") {
                    model.searchText = ""
                    model.category = nil
                }
                .buttonStyle(.theme(.secondary, small: true))
            }
        } else if isEmpty, looseEditor == nil, appState.loadedConfig != nil {
            EmptyList(
                title: "No shortcuts yet",
                message: "Your keys are ready to serve. Give one an app to open, a window to arrange, a track to skip or a Raycast command to run.",
                picture: .keys(["⌥", "A"])
            ) { EmptyView() }
        }
    }

    private func row(_ row: ShortcutRow, isFirst: Bool) -> some View {
        ShortcutRowView(
            row: row,
            icon: ShortcutIcon.Source(row.rule.action, apps: apps),
            isFirst: isFirst,
            isSelected: model.shortcutSelection.ids.contains(row.id),
            isOnlySelection: model.shortcutSelection.ids == [row.id],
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
    }
}

struct ShortcutRowView: View {
    let row: ShortcutRow
    let icon: ShortcutIcon.Source
    let isFirst: Bool
    let isSelected: Bool
    let isOnlySelection: Bool
    let isEdited: Bool
    let canEdit: Bool
    let onClick: (NSEvent.ModifierFlags) -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onToggle: (Bool) -> Void

    var body: some View {
        let isDimmed = !row.rule.enabled

        ListRow(
            isFirst: isFirst,
            isSelected: isSelected,
            isOnlySelection: isOnlySelection,
            isOpen: isEdited,
            actions: canEdit ? .init(name: row.title, onEdit: onEdit, onDelete: onDelete) : nil,
            problems: row.warnings.map { RowProblem(message: $0) },
            onClick: onClick,
            onDoubleClick: onEdit
        ) {
            ShortcutIcon(source: icon, isDimmed: isDimmed)
            RowTitle(title: row.name, note: row.note, isDimmed: isDimmed)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel([row.title, row.note].compactMap { $0 }.joined(separator: ", "))
        } accessory: {
            if !isEdited {
                Keycaps(parts: row.keyParts, look: isDimmed ? .dimmed : .normal)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(row.spokenKeys)
            }
            RowSwitch(name: row.title, isOn: row.rule.enabled, onToggle: onToggle).disabled(!canEdit)
        }
    }
}
