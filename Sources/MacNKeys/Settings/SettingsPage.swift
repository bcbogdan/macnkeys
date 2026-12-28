import MacNKeysCore
import SwiftUI

struct SettingsPage: View {
    @ObservedObject var model: AppModel
    @ObservedObject var appState: MacNKeysAppState
    @ObservedObject var loginItem: LoginItemModel
    @ObservedObject var permissions: PermissionsModel

    init(model: AppModel) {
        self.model = model
        appState = model.appState
        loginItem = model.loginItem
        permissions = model.permissions
    }

    var body: some View {
        PageLayout(title: "Settings", subtitle: "Startup, the config file and what macOS allows.") {
            EmptyView()
        } content: {
            VStack(spacing: 18) {
                Panel(title: "General") {
                    startup
                    PanelSeparator()
                    config
                }
                Panel(title: "Permissions") {
                    HelpText("Only needed for the features listed. Opening apps and links needs none.")
                    ForEach(PermissionKind.allCases) { kind in
                        PanelSeparator()
                        PermissionRow(
                            kind: kind,
                            status: permissions.statuses[kind],
                            onRequest: { Task { await permissions.request(kind) } },
                            onOpenSettings: { permissions.openSettings(for: kind) }
                        )
                    }
                }
            }
        }
        .task { await permissions.refresh() }
    }

    @ViewBuilder private var startup: some View {
        SwitchRow(title: "Open MacNKeys at login", detail: unavailableReason, isOn: opensAtLogin)
            .disabled(unavailableReason != nil)

        if loginItem.status == .requiresApproval {
            HStack {
                ProblemText(message: "macOS is waiting for you to allow this in Login Items.")
                Spacer()
                Button("Open Login Items…", action: loginItem.openSettings).buttonStyle(.theme(.secondary, small: true))
            }
        }
        if let message = loginItem.errorMessage {
            ProblemText(message: message, isError: true)
        }
    }

    private var config: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Config file").font(.system(size: 13.5, weight: .medium)).foregroundColor(Theme.text)
                Text(appState.configPath.map { ($0 as NSString).abbreviatingWithTildeInPath } ?? "Not available")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(Theme.textDim)
                    .textSelection(.enabled)
                HelpText("Edits made to it elsewhere are picked up automatically.")
            }
            Spacer(minLength: 8)
            Group {
                Button("Show in Finder", action: model.revealConfig).disabled(appState.configPath == nil)
                Button("Reload") { appState.reloadConfig() }
            }
            .buttonStyle(.theme(.secondary, small: true))
        }
    }

    private var unavailableReason: String? {
        if case .unavailable(let reason) = loginItem.status {
            return reason
        }

        return nil
    }

    private var opensAtLogin: Binding<Bool> {
        Binding(
            get: { [.enabled, .requiresApproval].contains(loginItem.status) },
            set: loginItem.setEnabled
        )
    }
}

private struct PermissionRow: View {
    let kind: PermissionKind
    let status: PermissionStatus?
    let onRequest: () -> Void
    let onOpenSettings: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(kind.title).font(.system(size: 13.5, weight: .medium)).foregroundColor(Theme.text)
                HelpText(kind.purpose)
                HStack(spacing: 5) {
                    Image(systemName: symbolName).foregroundColor(color).accessibilityHidden(true)
                    Text(statusText).foregroundColor(Theme.text)
                }
                .font(.system(size: 12, weight: .medium))
                if kind == .inputMonitoring, status != .granted {
                    HelpText("macOS may ask you to reopen MacNKeys after allowing this.")
                }
            }
            Spacer(minLength: 8)
            Group {
                if status != .granted {
                    Button("Allow…", action: onRequest).accessibilityLabel("Allow \(kind.title)")
                }
                Button("Open Settings", action: onOpenSettings).accessibilityLabel("Open Settings for \(kind.title)")
            }
            .buttonStyle(.theme(.secondary, small: true))
        }
        .accessibilityElement(children: .contain)
    }

    private var statusText: String {
        switch status {
        case .granted: return "Allowed"
        case .denied: return "Not allowed"
        case .notRequested: return "Not requested yet"
        case .unknown(let reason): return reason
        case nil: return "Checking…"
        }
    }

    private var symbolName: String {
        switch status {
        case .granted: return "checkmark.circle.fill"
        case .denied: return "xmark.circle.fill"
        case .notRequested: return "circle.dashed"
        case .unknown, nil: return "questionmark.circle"
        }
    }

    private var color: Color {
        switch status {
        case .granted: return Theme.ok
        case .denied: return Theme.danger
        case .notRequested, .unknown, nil: return Theme.textDim
        }
    }
}
