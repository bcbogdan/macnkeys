import MackeysCore
import SwiftUI

struct RemapsView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var appState: MackeysAppState
    @EnvironmentObject private var controller: RemapController

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PaneHeader(
                title: SidebarSection.remaps.title,
                subtitle: "Change what a key does, on every keyboard or just one. Works in all apps."
            ) {
                Toggle("Remap keys", isOn: isEnabled)
                    .toggleStyle(.switch)
                addMenu
            }

            banners

            RemapTable(rows: rows)
                .overlay {
                    if rows.isEmpty, appState.loadedConfig != nil { emptyState }
                }

            selectedProblems
            KeyboardList(rows: keyboards)
        }
        .padding(16)
    }

    private var addMenu: some View {
        Menu {
            Button("New Remap…") { model.newRemap() }
            Button("Swap Two Keys…") { model.newRemap(isSwap: true) }
            Divider()
            Button("Import from Karabiner-Elements…") { model.sheet = .karabinerImport }
        } label: {
            Label("Add", systemImage: "plus")
        }
        .fixedSize()
        .disabled(!appState.canEditConfig)
    }

    @ViewBuilder private var banners: some View {
        if !controller.isEnabled {
            Banner(
                kind: .info,
                title: "Key remaps are off",
                message: "All keys do what macOS says. This stays off, also after a restart, until you turn it on."
            ) {
                Button("Turn On") { controller.enable() }
            }
        } else if controller.isKarabinerRunning {
            Banner(
                kind: .warning,
                title: "Karabiner-Elements is running",
                message: "Mackeys is not remapping keys, because both together would remap them twice. Quit Karabiner-Elements from its menu bar icon or settings, then try again."
            ) {
                Button("Try Again") { controller.refresh() }
            }
        } else if controller.hasBrokenKeyMapping, !appState.remaps.isEmpty {
            Banner(
                kind: .error,
                title: "macOS 14.2 does not apply key remaps",
                message: "Apple fixed this in macOS 14.3. Update macOS to use remaps."
            )
        }

        if let message = controller.errorMessage {
            Banner(kind: .error, title: "Something went wrong", message: message) {
                Button("Try Again") { controller.refresh() }
            }
        }
    }

    private var emptyState: some View {
        EmptyState(
            symbolName: "keyboard",
            title: "No Key Remaps",
            message: "For example, turn Caps Lock into Escape, or swap Fn and Control on one keyboard."
        ) {
            Button("New Remap…") { model.newRemap() }
            Button("Import from Karabiner-Elements…") { model.sheet = .karabinerImport }
        }
        .disabled(!appState.canEditConfig)
    }

    @ViewBuilder private var selectedProblems: some View {
        let selected = rows.filter { model.selectedRemaps.contains($0.id) && !$0.problems.isEmpty }
        ForEach(selected) { row in
            Banner(
                kind: row.problems.contains(where: \.isError) ? .error : .warning,
                title: "\(row.from) → \(row.to)",
                message: row.problems.map(\.message).joined(separator: "\n")
            )
        }
    }

    private var rows: [RemapRow] {
        RemapRow.rows(
            for: appState.remaps,
            issues: controller.issues,
            deviceStates: controller.deviceStates,
            comboState: controller.comboState
        )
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

private struct KeyboardList: View {
    @EnvironmentObject private var model: AppModel
    let rows: [KeyboardStatusRow]

    var body: some View {
        if !rows.isEmpty {
            GroupBox("Keyboards") {
                VStack(spacing: 6) {
                    ForEach(rows) { row in
                        HStack {
                            Label(row.name, systemImage: "keyboard").lineLimit(1)
                            Spacer()
                            if case .needsInputMonitoring = row.status {
                                Button("Permissions…") { model.section = .permissions }
                                    .controlSize(.small)
                            }
                            Text(row.status.label)
                                .foregroundStyle(row.status.isProblem ? .primary : .secondary)
                            if row.status.isProblem {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.orange)
                                    .accessibilityHidden(true)
                            }
                        }
                        .accessibilityElement(children: .contain)
                    }
                }
                .padding(6)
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
