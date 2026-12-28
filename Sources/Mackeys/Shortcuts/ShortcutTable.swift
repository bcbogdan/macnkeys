import MackeysCore
import SwiftUI

struct ShortcutTable: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var appState: MackeysAppState
    @EnvironmentObject private var apps: AppDirectory
    let sections: [ShortcutSection]

    var body: some View {
        Table(of: ShortcutRow.self, selection: $model.selectedShortcuts) {
            TableColumn("On") { row in
                Toggle("\(row.title) enabled", isOn: isEnabled(row))
                    .labelsHidden()
                    .toggleStyle(.checkbox)
                    .disabled(!appState.canEditConfig)
            }
            .width(28)

            TableColumn("Shortcut") { row in
                Keycaps(parts: row.keyParts, spoken: row.spokenKeys)
                    .opacity(row.rule.enabled ? 1 : 0.6)
            }
            .width(min: 110, ideal: 135, max: 220)

            TableColumn("Action") { row in
                HStack(spacing: 6) {
                    ShortcutIcon(action: row.rule.action, apps: apps)
                    Text(row.title)
                        .lineLimit(1)
                        .foregroundStyle(row.rule.enabled ? .primary : .secondary)
                    if !row.warnings.isEmpty {
                        WarningBadge(messages: row.warnings)
                    }
                }
            }
            .width(min: 180, ideal: 230)

            TableColumn("Where") { row in
                Text(row.scope)
                    .lineLimit(1)
                    .foregroundStyle(.secondary)
                    .help(row.scope)
            }
            .width(min: 110, ideal: 145)
        } rows: {
            ForEach(sections) { section in
                Section(section.category.title) {
                    ForEach(section.rows) { row in
                        TableRow(row)
                    }
                }
            }
        }
        .tableStyle(.inset(alternatesRowBackgrounds: !sections.isEmpty))
        .contextMenu(forSelectionType: String.self, menu: contextMenu) { ids in
            ids.first.map(model.editShortcut(id:))
        }
        .onDeleteCommand(perform: model.deleteSelection)
    }

    private func isEnabled(_ row: ShortcutRow) -> Binding<Bool> {
        Binding(
            get: { row.rule.enabled },
            set: { isEnabled in setEnabled(isEnabled, ids: [row.id]) }
        )
    }

    private func setEnabled(_ isEnabled: Bool, ids: Set<String>) {
        appState.attemptEdit { try appState.setShortcutsEnabled(ids: ids, isEnabled: isEnabled) }
    }

    @ViewBuilder
    private func contextMenu(_ ids: Set<String>) -> some View {
        if ids.isEmpty {
            Button("New Shortcut…", action: model.newShortcut)
                .disabled(!appState.canEditConfig)
        } else {
            Group {
                if let id = ids.first, ids.count == 1 {
                    Button("Edit…") { model.editShortcut(id: id) }
                }
                Button("Turn On") { setEnabled(true, ids: ids) }
                Button("Turn Off") { setEnabled(false, ids: ids) }
                Divider()
                Button("Delete", role: .destructive) { model.deleteShortcuts(ids: ids) }
            }
            .disabled(!appState.canEditConfig)
        }
    }
}

struct WarningBadge: View {
    let messages: [String]
    var isError = false

    var body: some View {
        Image(systemName: isError ? "xmark.octagon.fill" : "exclamationmark.triangle.fill")
            .foregroundStyle(isError ? .red : .orange)
            .help(messages.joined(separator: "\n"))
            .accessibilityLabel("Warning: \(messages.joined(separator: " "))")
    }
}

/// Takes `apps` directly because SwiftUI can rebuild table cells without their environment objects, which is fatal.
struct ShortcutIcon: View {
    let action: ShortcutAction
    let apps: AppDirectory

    var body: some View {
        icon
            .frame(width: 20, height: 18)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var icon: some View {
        switch action {
        case .openApp(let bundleID, _):
            Image(nsImage: apps.icon(for: bundleID)).resizable().scaledToFit()
        case .window(let action):
            WindowActionGlyph(action: action)
        case .spotify, .openURL, .system:
            Image(systemName: ShortcutCategory(action).symbolName).foregroundStyle(.secondary)
        }
    }
}
