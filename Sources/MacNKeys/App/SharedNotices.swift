import MacNKeysCore
import SwiftUI

/// Problems that every page shows, so that a failed edit is seen wherever it was made.
struct SharedNotices: View {
    @ObservedObject var model: AppModel
    @ObservedObject var appState: MacNKeysAppState

    init(model: AppModel) {
        self.model = model
        appState = model.appState
    }

    var body: some View {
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

    private var configErrorConsequence: String {
        appState.loadedConfig == nil
            ? "No shortcuts or remaps are active, and editing is off until this is fixed."
            : "The last working settings stay active. Editing is off until this is fixed."
    }
}
