import MackeysCore
import SwiftUI

struct RemapTable: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var appState: MackeysAppState
    let rows: [RemapRow]

    var body: some View {
        Table(rows, selection: $model.selectedRemaps) {
            TableColumn("On") { row in
                Toggle("\(row.spokenFrom) to \(row.to) enabled", isOn: isEnabled(row))
                    .labelsHidden()
                    .toggleStyle(.checkbox)
                    .disabled(!appState.canEditConfig)
            }
            .width(28)

            TableColumn("Key") { row in
                Text(row.from)
                    .foregroundStyle(row.remap.enabled ? .primary : .secondary)
                    .accessibilityLabel(row.spokenFrom)
            }
            .width(min: 120, ideal: 165)

            TableColumn("Becomes") { row in
                HStack(spacing: 6) {
                    Text(row.to).foregroundStyle(row.remap.enabled ? .primary : .secondary)
                    if !row.problems.isEmpty {
                        WarningBadge(
                            messages: row.problems.map(\.message),
                            isError: row.problems.contains(where: \.isError)
                        )
                    }
                }
            }
            .width(min: 140, ideal: 190)

            TableColumn("Keyboard") { row in
                Text(row.keyboard).lineLimit(1).foregroundStyle(.secondary)
            }
            .width(min: 110, ideal: 145)
        }
        .tableStyle(.inset(alternatesRowBackgrounds: !rows.isEmpty))
        .contextMenu(forSelectionType: String.self, menu: contextMenu) { ids in
            ids.first.map(model.editRemap(id:))
        }
        .onDeleteCommand(perform: model.deleteSelection)
    }

    private func isEnabled(_ row: RemapRow) -> Binding<Bool> {
        Binding(
            get: { row.remap.enabled },
            set: { isEnabled in setEnabled(isEnabled, ids: [row.id]) }
        )
    }

    private func setEnabled(_ isEnabled: Bool, ids: Set<String>) {
        appState.attemptEdit { try appState.setRemapsEnabled(ids: ids, isEnabled: isEnabled) }
    }

    @ViewBuilder
    private func contextMenu(_ ids: Set<String>) -> some View {
        Group {
            if ids.isEmpty {
                Button("New Remap…") { model.newRemap() }
            } else {
                if let id = ids.first, ids.count == 1 {
                    Button("Edit…") { model.editRemap(id: id) }
                }
                Button("Turn On") { setEnabled(true, ids: ids) }
                Button("Turn Off") { setEnabled(false, ids: ids) }
                Divider()
                Button("Delete", role: .destructive) { model.deleteRemaps(ids: ids) }
            }
        }
        .disabled(!appState.canEditConfig)
    }
}
