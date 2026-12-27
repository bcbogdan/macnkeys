import MackeysCore
import SwiftUI

struct MainView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var appState: MackeysAppState
    @EnvironmentObject private var remapController: RemapController

    var body: some View {
        // NavigationSplitView grows past the window when hosted outside a SwiftUI scene.
        HStack(spacing: 0) {
            List(SidebarSection.allCases, selection: $model.section) { section in
                Label(section.title, systemImage: section.symbolName)
                    .badge(badge(for: section))
            }
            .listStyle(.sidebar)
            .frame(width: 190)
            .accessibilityLabel("Sections")

            Divider()

            VStack(spacing: 0) {
                if let message = appState.configErrorMessage {
                    ConfigErrorBanner(message: message)
                        .padding([.horizontal, .top], 16)
                }

                pane.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .sheet(item: $model.sheet, onDismiss: { model.isDraftDirty = false }) { sheet in
            sheetContent(sheet).modelEnvironment(model)
        }
        .alert("The change was not saved", isPresented: isEditErrorShown) {
            Button("OK") { appState.editErrorMessage = nil }
        } message: {
            Text(appState.editErrorMessage ?? "")
        }
        .task {
            await model.apps.load()
        }
    }

    @ViewBuilder private var pane: some View {
        switch model.section ?? .shortcuts {
        case .shortcuts: ShortcutsView()
        case .remaps: RemapsView()
        case .pausedApps: PausedAppsView()
        case .general: GeneralView()
        case .permissions: PermissionsView()
        }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: AppModel.Sheet) -> some View {
        switch sheet {
        case .shortcut(let request):
            ShortcutEditorView(request: request, appState: appState)
        case .remap(let request):
            RemapEditorView(request: request)
        case .karabinerImport:
            KarabinerImportView()
        case .addPausedApps:
            AppPickerView(
                title: "Pause Shortcuts In",
                excluded: Set(appState.pausedApps),
                onCancel: model.closeSheet
            ) { apps in
                model.setPaused(true, inApps: Set(apps.map(\.bundleID)))
                model.sheet = nil
            }
        }
    }

    /// Sheets show the message themselves.
    private var isEditErrorShown: Binding<Bool> {
        Binding(
            get: { appState.editErrorMessage != nil && model.sheet == nil },
            set: { if !$0 { appState.editErrorMessage = nil } }
        )
    }

    private func badge(for section: SidebarSection) -> Text? {
        let needsAttention = AttentionItem.items(appState: appState, remaps: remapController)
            .contains { $0.section == section }
        if needsAttention {
            return Text("\(Image(systemName: "exclamationmark.triangle.fill"))")
                .foregroundColor(.orange)
                .accessibilityLabel("Needs attention")
        }

        let count: Int
        switch section {
        case .shortcuts: count = appState.shortcutRules.count
        case .remaps: count = appState.remaps.count
        case .pausedApps: count = appState.pausedApps.count
        case .general, .permissions: count = 0
        }
        return count == 0 ? nil : Text("\(count)")
    }
}

extension View {
    /// Sheets do not reliably inherit these from the view that presents them.
    func modelEnvironment(_ model: AppModel) -> some View {
        environmentObject(model)
            .environmentObject(model.appState)
            .environmentObject(model.remapController)
            .environmentObject(model.permissions)
            .environmentObject(model.loginItem)
            .environmentObject(model.apps)
    }
}
