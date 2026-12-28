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
            editorID: model.remapEditor?.id,
            cursor: model.remapSelection.cursor
        ) {
            Button { model.newRemap() } label: {
                Label("New remap", systemImage: "plus")
            }
            .buttonStyle(.theme(.primary))
            .disabled(!appState.canEditConfig)
        } content: {
            VStack(spacing: 18) {
                if let editor = model.remapEditor {
                    RemapEditorView(editor: editor, model: model).id(editor.id)
                } else if let remapImport = model.remapImport {
                    RemapImportView(remapImport: remapImport, model: model)
                }
                notices
                controls
                list
                KeyboardList(rows: keyboards) { model.page = .settings }
            }
        }
    }

    private var controls: some View {
        HStack(spacing: 8) {
            Toggle("Remap keys", isOn: isEnabled).toggleStyle(SwitchStyle())
            Text("Remap keys")
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundColor(Theme.text)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            Group {
                Button("Swap two keys…") { model.newRemap(isSwap: true) }
                Button("Import from Karabiner…", action: model.beginRemapImport)
            }
            .buttonStyle(.theme(.ghost, small: true))
            .disabled(!appState.canEditConfig)
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .frame(height: 44)
        .card(radius: Theme.controlRadius)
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
                message: "MacNKeys is not remapping keys, because both together would remap them twice. Quit Karabiner-Elements from its menu bar icon or settings, then try again."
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

        if !rows.isEmpty {
            VStack(spacing: 8) {
                ForEach(rows) { row in
                    self.row(row)
                }
            }
        } else if appState.loadedConfig != nil {
            EmptyList(message: "No key remaps yet. For example, turn Caps Lock into Escape, or swap Fn and Control on one keyboard.") {
                EmptyView()
            }
        }
    }

    private func row(_ row: RemapRow) -> some View {
        RemapRowView(
            row: row,
            isSelected: model.remapSelection.ids.contains(row.id) || model.remapEditor?.original?.id == row.id,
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
        .id(row.id)
    }

    private var keyboards: [KeyboardStatusRow] {
        KeyboardStatusRow.rows(
            deviceStates: controller.deviceStates,
            remaps: appState.remaps,
            isRemapping: controller.isEnabled && !controller.isKarabinerRunning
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
    let isSelected: Bool
    let canEdit: Bool
    let onClick: (NSEvent.ModifierFlags) -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onToggle: (Bool) -> Void

    var body: some View {
        ListRow(isSelected: isSelected, isDimmed: !row.remap.enabled, onClick: onClick, onDoubleClick: onEdit) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 8) {
                    Keycaps(parts: row.fromParts)
                    Image(systemName: "arrow.right").font(.system(size: 11, weight: .bold)).foregroundColor(Theme.textDim)
                    Keycap(label: row.to)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(row.spoken)
                RowDetail(detail: row.detail, isDimmed: !row.remap.enabled) {
                    Image(systemName: "keyboard").font(.system(size: 11)).accessibilityHidden(true)
                }
                ForEach(row.problems, id: \.message) { problem in
                    ProblemText(message: problem.message, isError: problem.isError)
                }
            }
        } actions: {
            Group {
                RowActions(
                    name: row.spoken, isOn: row.remap.enabled, onEdit: onEdit, onDelete: onDelete, onToggle: onToggle
                )
            }
            .disabled(!canEdit)
        }
    }
}

private struct KeyboardList: View {
    let rows: [KeyboardStatusRow]
    let showPermissions: () -> Void

    var body: some View {
        if !rows.isEmpty {
            Panel(title: "Keyboards") {
                ForEach(rows) { row in
                    HStack(spacing: 8) {
                        Text(row.name).foregroundColor(Theme.text).lineLimit(1)
                        Spacer(minLength: 0)
                        if case .needsInputMonitoring = row.status {
                            Button("Permissions…", action: showPermissions).buttonStyle(.theme(.secondary, small: true))
                        }
                        if row.status.isProblem {
                            ProblemText(message: row.status.label)
                        } else {
                            Text(row.status.label).foregroundColor(Theme.textDim)
                        }
                    }
                    .font(.system(size: 13))
                    .accessibilityElement(children: .contain)
                }
            }
        }
    }
}

private extension KeyboardStatusRow.Status {
    var isProblem: Bool {
        switch self {
        case .needsInputMonitoring, .failed: return true
        case .off, .noRemaps, .active, .notConnected: return false
        }
    }
}
