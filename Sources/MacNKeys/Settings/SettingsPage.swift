import MacNKeysCore
import SwiftUI

struct SettingsPage: View {
    /// Keeps the scroller beside the buttons instead of on them.
    private static let scrollerGutter = Theme.Size.pageMargin - Theme.Space.xs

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
        PageLayout(title: "Settings", subtitle: "Startup, the config file and what macOS allows.", model: model) {
            EmptyView()
        } notices: {
            EmptyView()
        } content: {
            ScrollArea(fade: Theme.background) {
                sections.padding(.horizontal, Self.scrollerGutter)
            }
            .padding(.horizontal, -Self.scrollerGutter)
        }
        .task { await permissions.refresh() }
    }

    private var sections: some View {
        VStack(spacing: Theme.Space.xl) {
            ListSection(title: "General") { EmptyView() } content: {
                startup.settingsRow()
                Hairline().padding(.leading, 14)
                config.settingsRow()
            }
            ListSection(title: "Permissions") { EmptyView() } content: {
                ForEach(PermissionKind.allCases) { kind in
                    if kind != PermissionKind.allCases.first {
                        Hairline().padding(.leading, 14)
                    }
                    PermissionRow(
                        kind: kind,
                        status: permissions.statuses[kind],
                        onRequest: { Task { await permissions.request(kind) } },
                        onOpenSettings: { permissions.openSettings(for: kind) }
                    )
                    .settingsRow()
                }
            }
            about
        }
    }

    private var about: some View {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        return HStack(spacing: Theme.Space.s) {
            BrandMark(foreground: Theme.textDim).frame(width: 26, height: 26)
            Text(["Mac n Keys", version].compactMap { $0 }.joined(separator: " "))
                .font(Typography.label)
                .foregroundColor(Theme.textDim)
        }
        .accessibilityElement(children: .combine)
    }

    private var startup: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            SwitchRow(title: "Open Mac n Keys at login", detail: unavailableReason, isOn: opensAtLogin)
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
    }

    private var config: some View {
        HStack(spacing: Theme.Space.xs) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Config file").font(Typography.body).foregroundColor(Theme.text)
                Text(appState.configPath.map { ($0 as NSString).abbreviatingWithTildeInPath } ?? "Not available")
                    .font(Typography.code)
                    .foregroundColor(Theme.textDim)
                    .textSelection(.enabled)
                HelpText("Edits made to it elsewhere are picked up automatically.")
            }
            Spacer(minLength: Theme.Space.s)
            Button { appState.reloadConfig() } label: { Image(systemName: "arrow.clockwise") }
                .buttonStyle(.theme(.ghost, small: true))
                .help("Reload")
                .accessibilityLabel("Reload config file")
            Button("Show in Finder", action: model.revealConfig)
                .buttonStyle(.theme(.secondary, small: true))
                .disabled(appState.configPath == nil)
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

private extension View {
    func settingsRow() -> some View {
        padding(.horizontal, 14).padding(.vertical, Theme.Space.m)
    }
}

private struct PermissionRow: View {
    let kind: PermissionKind
    let status: PermissionStatus?
    let onRequest: () -> Void
    let onOpenSettings: () -> Void

    var body: some View {
        HStack(spacing: Theme.Space.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(kind.title).font(Typography.body).foregroundColor(Theme.text)
                HelpText(kind.purpose)
                if kind == .inputMonitoring, status == .denied || status == .notRequested {
                    HelpText("macOS may ask you to reopen Mac n Keys after allowing this.")
                }
            }
            Spacer(minLength: Theme.Space.s)
            HStack(spacing: 5) {
                Image(systemName: symbolName).font(.system(size: 11)).foregroundColor(color).accessibilityHidden(true)
                Text(statusText).font(Typography.caption).foregroundColor(Theme.textDim)
            }
            action
        }
        .accessibilityElement(children: .contain)
    }

    /// macOS only shows its prompt once, except for Accessibility. After that, only System Settings can help.
    @ViewBuilder private var action: some View {
        if status == .granted {
            Button(action: onOpenSettings) { Image(systemName: "arrow.up.forward.app") }
                .buttonStyle(.theme(.ghost, small: true))
                .help("Open System Settings")
                .accessibilityLabel("Open Settings for \(kind.title)")
        } else if status == .notRequested || kind == .accessibility {
            Button("Allow…", action: onRequest)
                .buttonStyle(.theme(.secondary, small: true))
                .accessibilityLabel("Allow \(kind.title)")
        } else {
            Button("Open Settings", action: onOpenSettings)
                .buttonStyle(.theme(.secondary, small: true))
                .accessibilityLabel("Open Settings for \(kind.title)")
        }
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
