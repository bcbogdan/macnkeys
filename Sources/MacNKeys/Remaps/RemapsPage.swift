import MacNKeysCore
import SwiftUI

struct RemapsPage: View {
    @ObservedObject var model: AppModel
    @ObservedObject var appState: MacNKeysAppState
    @ObservedObject var controller: RemapController

    init(model: AppModel) {
        self.model = model
        appState = model.appState
        controller = model.remapController
    }

    var body: some View {
        PageLayout(
            title: "Key remaps",
            subtitle: "Change what a key does, on every keyboard or just one.",
            model: model
        ) {
            Button { model.newRemap() } label: {
                Label("New remap", systemImage: "plus")
            }
            .buttonStyle(.theme(.primary))
            .disabled(!appState.canEditConfig)
        } notices: {
            notices
        } content: {
            if let remapImport = model.remapImport {
                RemapImportView(remapImport: remapImport, model: model)
            } else {
                controls
                list
            }
            KeyboardList(rows: keyboards) { model.page = .settings }.layoutPriority(1)
        }
    }

    private var controls: some View {
        HStack(spacing: Theme.Space.s) {
            Group {
                Button("Swap two keys…") { model.newRemap(isSwap: true) }
                Button("Import from Karabiner…", action: model.beginRemapImport)
            }
            .buttonStyle(.theme(.ghost, small: true))
            .disabled(!appState.canEditConfig)
            Spacer(minLength: 0)
            Text("Remap keys").font(Typography.label).foregroundColor(Theme.text).accessibilityHidden(true)
            Toggle("Remap keys", isOn: isEnabled).toggleStyle(SwitchStyle())
        }
        .padding(.leading, 6)
        .padding(.trailing, 14)
    }

    @ViewBuilder private var notices: some View {
        if !controller.isEnabled {
            Notice(
                kind: .info,
                title: "Key remaps are off",
                message: "All keys do what macOS says. This stays off, also after a restart, until you turn it on."
            ) {
                Button("Turn on") { controller.enable() }
            }
        } else if controller.isKarabinerRunning {
            Notice(
                kind: .warning,
                title: "Karabiner-Elements is running",
                message: "Mac n Keys is not remapping keys, because both together would remap them twice. Quit Karabiner-Elements from its menu bar icon or settings, then try again."
            ) {
                Button("Try again") { controller.refresh() }
            }
        } else if controller.hasBrokenKeyMapping, !appState.remaps.isEmpty {
            Notice(
                kind: .error,
                title: "macOS 14.2 does not apply key remaps",
                message: "Apple fixed this in macOS 14.3. Update macOS to use remaps."
            ) { EmptyView() }
        }

        if let message = controller.errorMessage {
            Notice(kind: .error, title: "Something went wrong", message: message) {
                Button("Try again") { controller.refresh() }
            }
        }
    }

    @ViewBuilder private var list: some View {
        let rows = RemapRow.rows(
            for: appState.remaps,
            issues: controller.issues,
            deviceStates: controller.deviceStates,
            comboState: controller.comboState
        )

        if !rows.isEmpty || model.remapEditor != nil {
            let looseEditor = model.remapEditor.flatMap { editor in
                rows.contains { $0.id == editor.original?.id } ? nil : editor
            }

            ScrollingList(
                rowCount: rows.count,
                cursor: model.remapSelection.cursor,
                editor: looseEditor?.id.uuidString ?? model.remapEditor?.original?.id
            ) {
                if let looseEditor {
                    RemapEditorView(editor: looseEditor, model: model, isBelowRow: false)
                        .containsEditor()
                        .id(looseEditor.id.uuidString)
                }
                ForEach(rows) { row in
                    VStack(spacing: 0) {
                        self.row(row, isFirst: row.id == rows.first?.id)
                        if let editor = model.remapEditor, editor.original?.id == row.id {
                            RemapEditorView(editor: editor, model: model, isBelowRow: true).id(editor.id)
                        }
                    }
                    .containsEditor(row.id == model.remapEditor?.original?.id)
                }
            }
            .motion(Theme.Motion.standard, value: rows.map(\.id))
            .motion(Theme.Motion.standard, value: model.remapEditor?.id)
        } else if appState.loadedConfig != nil {
            EmptyList(
                title: "No key remaps yet",
                message: "For example, turn Caps Lock into Escape, or swap Fn and Control on one keyboard.",
                picture: .keys(["Caps Lock", "Escape"])
            ) { EmptyView() }
        }
    }

    private var isRemapping: Bool {
        controller.isEnabled && !controller.isKarabinerRunning
    }

    private func row(_ row: RemapRow, isFirst: Bool) -> some View {
        RemapRowView(
            row: row,
            isFirst: isFirst,
            isSelected: model.remapSelection.ids.contains(row.id),
            isOnlySelection: model.remapSelection.ids == [row.id],
            isEdited: model.remapEditor?.original?.id == row.id,
            isActive: row.remap.enabled && isRemapping,
            canEdit: appState.canEditConfig,
            onClick: { [model] modifiers in
                model.remapSelection.click(row.id, modifiers: modifiers, in: model.appState.remaps.map(\.id))
            },
            onEdit: { [model] in model.editRemap(id: row.id) },
            onDelete: { [model] in model.deleteRemaps(ids: [row.id]) },
            onToggle: { [model] in model.setRemapsEnabled($0, ids: [row.id]) }
        )
        .contextMenu {
            Group {
                Button("Edit…") { model.editRemap(id: row.id) }
                Button("Turn On") { model.setRemapsEnabled(true, ids: model.remapSelection.targets(of: row.id)) }
                Button("Turn Off") { model.setRemapsEnabled(false, ids: model.remapSelection.targets(of: row.id)) }
                Divider()
                Button("Delete", role: .destructive) {
                    model.deleteRemaps(ids: model.remapSelection.targets(of: row.id))
                }
            }
            .disabled(!appState.canEditConfig)
        }
    }

    private var keyboards: [KeyboardStatusRow] {
        KeyboardStatusRow.rows(
            deviceStates: controller.deviceStates,
            remaps: appState.remaps,
            isRemapping: isRemapping
        )
    }

    private var isEnabled: Binding<Bool> {
        Binding(
            get: { controller.isEnabled },
            set: { $0 ? controller.enable() : controller.disableAll() }
        )
    }
}

struct RemapRowView: View {
    let row: RemapRow
    let isFirst: Bool
    let isSelected: Bool
    let isOnlySelection: Bool
    let isEdited: Bool
    /// False also while nothing is being remapped.
    let isActive: Bool
    let canEdit: Bool
    let onClick: (NSEvent.ModifierFlags) -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onToggle: (Bool) -> Void

    var body: some View {
        ListRow(
            isFirst: isFirst,
            isSelected: isSelected,
            isOnlySelection: isOnlySelection,
            isOpen: isEdited,
            actions: canEdit ? .init(name: row.spoken, onEdit: onEdit, onDelete: onDelete) : nil,
            problems: row.problems.map { RowProblem(message: $0.message, isError: $0.isError) },
            textInset: 0,
            onClick: onClick,
            onDoubleClick: onEdit
        ) {
            HStack(spacing: Theme.Space.m) {
                Keycaps(parts: row.fromParts, look: look).frame(minWidth: 124, alignment: .leading)
                Image(systemName: "arrow.right").font(.system(size: 10, weight: .semibold)).foregroundColor(Theme.textDim)
                Keycap(label: row.to, look: look)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(row.spoken)
        } accessory: {
            if let detail = row.detail {
                Text(detail).font(Typography.caption).foregroundColor(Theme.textDim).lineLimit(1).help(detail)
            }
            RowSwitch(name: row.spoken, isOn: row.remap.enabled, onToggle: onToggle).disabled(!canEdit)
        }
    }

    private var look: Keycap.Look {
        isActive ? .normal : .dimmed
    }
}

private struct KeyboardList: View {
    private static let rowHeight: CGFloat = 34
    /// The half row shows that there are more.
    private static let visibleRows: CGFloat = 3.5

    let rows: [KeyboardStatusRow]
    let showPermissions: () -> Void

    var body: some View {
        if !rows.isEmpty {
            ListSection(title: "Keyboards") {
                if rows.contains(where: \.status.needsPermission) {
                    Button("Allow Input Monitoring…", action: showPermissions)
                        .buttonStyle(.theme(.secondary, small: true))
                }
            } content: {
                if CGFloat(rows.count) > Self.visibleRows {
                    ScrollArea(fade: Theme.surface, maxHeight: Self.rowHeight * Self.visibleRows) {
                        VStack(spacing: 0) { keyboards }
                    }
                } else {
                    keyboards
                }
            }
        }
    }

    private var keyboards: some View {
        ForEach(rows) { row in
            if row.id != rows.first?.id {
                Hairline().padding(.leading, 14)
            }
            HStack(spacing: Theme.Space.s) {
                Text(row.name).font(Typography.body).foregroundColor(Theme.text).lineLimit(1)
                Spacer(minLength: 0)
                if row.status.isProblem {
                    ProblemText(message: row.status.label)
                } else {
                    HelpText(row.status.label)
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: Self.rowHeight)
            .accessibilityElement(children: .contain)
        }
    }
}

private extension KeyboardStatusRow.Status {
    var needsPermission: Bool {
        if case .needsInputMonitoring = self {
            return true
        }

        return false
    }

    var isProblem: Bool {
        if case .failed = self {
            return true
        }

        return needsPermission
    }
}
