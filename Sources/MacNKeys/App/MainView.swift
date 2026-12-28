import MacNKeysCore
import SwiftUI

/// Views get what they need through their initializers. SwiftUI can rebuild rows without environment objects, which is fatal.
struct MainView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var appState: MacNKeysAppState

    init(model: AppModel) {
        self.model = model
        appState = model.appState
    }

    var body: some View {
        VStack(spacing: 0) {
            NavigationBar(model: model, appState: appState, remapController: model.remapController)
            notices
            page.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Theme.background)
        .tint(Theme.accent)
        .preferredColorScheme(.dark)
        .confirmationDialog("Discard your changes?", isPresented: isConfirmingDiscard) {
            Button("Discard Changes", role: .destructive) { model.discardRequest?.perform() }
            Button("Keep Editing", role: .cancel) {}
        } message: {
            Text("What you were editing has not been saved.")
        }
        .onChange(of: appState.editErrorMessage) { message in
            message.map(Announcement.post)
        }
        .task {
            await model.apps.load()
        }
    }

    @ViewBuilder private var page: some View {
        switch model.page {
        case .shortcuts: ShortcutsPage(model: model)
        case .remaps: RemapsPage(model: model)
        case .pausedApps: PausedAppsPage(model: model)
        case .settings: SettingsPage(model: model)
        }
    }

    /// Outside the scrolling page, so that a failed edit is seen wherever it was made.
    private var notices: some View {
        VStack(spacing: 8) {
            if let message = appState.configErrorMessage {
                Notice(
                    kind: .error,
                    title: "The config file could not be loaded",
                    message: "\(message)\n\(configErrorConsequence)"
                ) {
                    Button("Show in Finder", action: model.revealConfig).disabled(appState.configPath == nil)
                    Button("Reload") { appState.reloadConfig() }
                }
            }
            if let message = appState.editErrorMessage {
                Notice(kind: .error, title: "The change was not saved", message: message) {
                    Button("Dismiss") { appState.editErrorMessage = nil }
                }
            }
        }
        .frame(maxWidth: Theme.contentWidth)
        .padding(.horizontal, 20)
        .padding(.top, appState.configErrorMessage == nil && appState.editErrorMessage == nil ? 0 : 12)
    }

    private var configErrorConsequence: String {
        appState.loadedConfig == nil
            ? "No shortcuts or remaps are active, and editing is off until this is fixed."
            : "The last working settings stay active. Editing is off until this is fixed."
    }

    private var isConfirmingDiscard: Binding<Bool> {
        Binding(
            get: { model.discardRequest != nil },
            set: { if !$0 { model.discardRequest = nil } }
        )
    }
}
