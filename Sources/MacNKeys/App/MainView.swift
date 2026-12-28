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
        page
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
            .tint(Theme.accent)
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

    private var isConfirmingDiscard: Binding<Bool> {
        Binding(
            get: { model.discardRequest != nil },
            set: { if !$0 { model.discardRequest = nil } }
        )
    }
}
