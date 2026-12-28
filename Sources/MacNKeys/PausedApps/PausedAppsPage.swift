import MacNKeysCore
import SwiftUI

struct PausedAppsPage: View {
    @ObservedObject var model: AppModel
    @ObservedObject var appState: MacNKeysAppState
    @ObservedObject var apps: AppDirectory

    init(model: AppModel) {
        self.model = model
        appState = model.appState
        apps = model.apps
    }

    var body: some View {
        PageLayout(
            title: "Paused apps",
            subtitle: "All shortcuts are off while one of these apps is in front. Key remaps stay on.",
            cursor: model.pausedAppSelection.cursor
        ) {
            Button { model.isAddingPausedApps = true } label: {
                Label("Add app", systemImage: "plus")
            }
            .buttonStyle(.theme(.primary))
            .disabled(!appState.canEditConfig)
        } content: {
            VStack(spacing: 18) {
                if model.isAddingPausedApps {
                    Panel(title: "Pause shortcuts in") {
                        AppPicker(
                            apps: apps,
                            excluded: Set(appState.pausedApps),
                            focusesOnAppear: true,
                            onChoose: { model.setPaused(true, inApps: [$0]) },
                            onCancel: { model.isAddingPausedApps = false }
                        )
                    }
                }
                list
            }
        }
    }

    @ViewBuilder private var list: some View {
        if !appState.pausedApps.isEmpty {
            VStack(spacing: 8) {
                ForEach(appState.pausedApps, id: \.self, content: row)
            }
        } else if appState.loadedConfig != nil {
            EmptyList(message: "No paused apps. Add apps that need their own shortcuts, such as games or remote desktops. You can also pause the current app from the menu bar.") {
                EmptyView()
            }
        }
    }

    private func row(_ bundleID: String) -> some View {
        PausedAppRow(
            name: apps.name(for: bundleID),
            icon: apps.icon(for: bundleID),
            isSelected: model.pausedAppSelection.ids.contains(bundleID),
            canEdit: appState.canEditConfig,
            onClick: { [model] modifiers in
                model.pausedAppSelection.click(bundleID, modifiers: modifiers, in: model.appState.pausedApps)
            },
            onResume: { [model] in model.removePausedApps([bundleID]) }
        )
        .contextMenu {
            Button("Resume Shortcuts") {
                model.removePausedApps(model.pausedAppSelection.targets(of: bundleID))
            }
            .disabled(!appState.canEditConfig)
        }
        .id(bundleID)
    }
}

private struct PausedAppRow: View {
    let name: String
    let icon: NSImage
    let isSelected: Bool
    let canEdit: Bool
    let onClick: (NSEvent.ModifierFlags) -> Void
    let onResume: () -> Void

    var body: some View {
        ListRow(isSelected: isSelected, onClick: onClick) {
            Image(nsImage: icon).resizable().frame(width: 30, height: 30).accessibilityHidden(true)
            RowText(title: name, detail: "Shortcuts are off in this app") {
                Image(systemName: "pause.circle").font(.system(size: 11)).accessibilityHidden(true)
            }
        } actions: {
            Button("Resume shortcuts", action: onResume)
                .buttonStyle(.theme(.secondary, small: true))
                .disabled(!canEdit)
                .accessibilityLabel("Resume shortcuts in \(name)")
        }
    }
}
