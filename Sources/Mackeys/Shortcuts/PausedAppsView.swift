import MackeysCore
import SwiftUI

struct PausedAppsView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var appState: MackeysAppState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PaneHeader(
                title: SidebarSection.pausedApps.title,
                subtitle: "All Mackeys shortcuts are off while one of these apps is in front. Key remaps stay on."
            ) {
                Button(action: addApps) {
                    Label("Add App", systemImage: "plus")
                }
                .disabled(!appState.canEditConfig)
            }

            List(appState.pausedApps, id: \.self, selection: $model.selectedPausedApps, rowContent: row)
                .listStyle(.bordered)
                .contextMenu(forSelectionType: String.self) { ids in
                    Button("Remove") { model.removePausedApps(ids) }
                        .disabled(ids.isEmpty || !appState.canEditConfig)
                }
                .onDeleteCommand(perform: model.deleteSelection)
                .overlay {
                    if appState.pausedApps.isEmpty, appState.loadedConfig != nil {
                        EmptyState(
                            symbolName: "pause.circle",
                            title: "No Paused Apps",
                            message: "Add apps that need their own shortcuts, such as games or remote desktops. You can also pause the current app from the menu bar."
                        ) {
                            Button("Add App…", action: addApps)
                                .disabled(!appState.canEditConfig)
                        }
                    }
                }
        }
        .padding(16)
    }

    private func row(_ bundleID: String) -> some View {
        HStack {
            AppLabel(bundleID: bundleID)
            Spacer()
            Button("Resume Shortcuts") { model.removePausedApps([bundleID]) }
                .controlSize(.small)
                .disabled(!appState.canEditConfig)
        }
        .padding(.vertical, 3)
    }

    private func addApps() {
        model.sheet = .addPausedApps
    }
}
