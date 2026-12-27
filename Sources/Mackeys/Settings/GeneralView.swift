import MackeysCore
import SwiftUI

struct GeneralView: View {
    @EnvironmentObject private var appState: MackeysAppState
    @EnvironmentObject private var loginItem: LoginItemModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PaneHeader(title: SidebarSection.general.title) { EmptyView() }
                .padding([.horizontal, .top], 16)

            Form {
                Section("Startup") { startup }
                Section("Config File") { config }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
        }
    }

    @ViewBuilder private var startup: some View {
        Toggle("Open Mackeys at login", isOn: opensAtLogin)
            .disabled(isUnavailable)

        switch loginItem.status {
        case .requiresApproval:
            HStack {
                Text("macOS is waiting for you to allow this in Login Items.")
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Open Login Items…") { loginItem.openSettings() }
            }
        case .unavailable(let reason):
            Text(reason).foregroundStyle(.secondary)
        case .enabled, .disabled:
            EmptyView()
        }

        if let message = loginItem.errorMessage {
            Label(message, systemImage: "xmark.octagon.fill").foregroundStyle(.red)
        }
    }

    @ViewBuilder private var config: some View {
        LabeledContent("Location") {
            Text(appState.configPath.map { ($0 as NSString).abbreviatingWithTildeInPath } ?? "Not available")
                .textSelection(.enabled)
        }

        HStack {
            Text("Changes made outside Mackeys are picked up by themselves.")
                .foregroundStyle(.secondary)
            Spacer()
            RevealConfigButton()
            Button("Reload") { appState.reloadConfig() }
        }
    }

    private var isUnavailable: Bool {
        if case .unavailable = loginItem.status { return true }
        return false
    }

    private var opensAtLogin: Binding<Bool> {
        Binding(
            get: { [.enabled, .requiresApproval].contains(loginItem.status) },
            set: loginItem.setEnabled
        )
    }
}
