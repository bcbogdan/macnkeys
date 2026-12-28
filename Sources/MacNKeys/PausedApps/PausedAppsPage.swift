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
            model: model
        ) {
            Button { model.isAddingPausedApps = true } label: {
                Label("Add app", systemImage: "plus")
            }
            .buttonStyle(.theme(.primary))
            .disabled(!appState.canEditConfig)
        } notices: {
            EmptyView()
        } content: {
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
                .layoutPriority(1)
            }
            list
        }
    }

    @ViewBuilder private var list: some View {
        if !appState.pausedApps.isEmpty {
            ScrollingList(
                rowCount: appState.pausedApps.count,
                minHeight: Theme.Size.row * 2.5,
                cursor: model.pausedAppSelection.cursor
            ) {
                ForEach(appState.pausedApps, id: \.self, content: row)
            }
            .motion(Theme.Motion.standard, value: appState.pausedApps)
        } else if appState.loadedConfig != nil {
            EmptyList(
                title: "No paused apps",
                message: "Add apps that need their own shortcuts, such as games or remote desktops. You can also pause the current app from the menu bar.",
                picture: .appIcon
            ) { EmptyView() }
        }
    }

    private func row(_ bundleID: String) -> some View {
        PausedAppRow(
            name: apps.name(for: bundleID),
            icon: apps.icon(for: bundleID),
            isFirst: bundleID == appState.pausedApps.first,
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
    }
}

private struct PausedAppRow: View {
    let name: String
    let icon: NSImage
    let isFirst: Bool
    let isSelected: Bool
    let canEdit: Bool
    let onClick: (NSEvent.ModifierFlags) -> Void
    let onResume: () -> Void

    var body: some View {
        ListRow(isFirst: isFirst, isSelected: isSelected, onClick: onClick) {
            ShortcutIcon(source: .app(icon))
            RowTitle(title: name)
        } accessory: {
            Button("Resume", action: onResume)
                .buttonStyle(.theme(.ghost, small: true))
                .disabled(!canEdit)
                .help("Turn shortcuts back on in this app")
                .accessibilityLabel("Resume shortcuts in \(name)")
        }
    }
}
