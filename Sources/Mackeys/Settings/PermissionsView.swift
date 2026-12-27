import MackeysCore
import SwiftUI

struct PermissionsView: View {
    @EnvironmentObject private var permissions: PermissionsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PaneHeader(
                title: SidebarSection.permissions.title,
                subtitle: "Mackeys only needs these for the features listed. Opening apps and links needs none."
            ) { EmptyView() }
                .padding([.horizontal, .top], 16)

            Form {
                ForEach(PermissionKind.allCases) { kind in
                    Section { PermissionRow(kind: kind, status: permissions.statuses[kind]) }
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
        }
        .task { await permissions.refresh() }
    }
}

private struct PermissionRow: View {
    @EnvironmentObject private var permissions: PermissionsModel
    let kind: PermissionKind
    let status: PermissionStatus?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(kind.title).fontWeight(.semibold)
                Text(kind.purpose).foregroundStyle(.secondary)
                Label(statusText, systemImage: statusSymbol)
                    .foregroundStyle(.primary, statusColor)
                if kind == .inputMonitoring, status != .granted {
                    Text("macOS may ask you to reopen Mackeys after allowing this.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)

            if status != .granted {
                Button("Allow…") { Task { await permissions.request(kind) } }
                    .accessibilityLabel("Allow \(kind.title)")
            }
            Button("Open Settings") { permissions.openSettings(for: kind) }
                .accessibilityLabel("Open Settings for \(kind.title)")
        }
        .padding(.vertical, 4)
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

    private var statusSymbol: String {
        switch status {
        case .granted: return "checkmark.circle.fill"
        case .denied: return "xmark.circle.fill"
        case .notRequested: return "circle.dashed"
        case .unknown, nil: return "questionmark.circle"
        }
    }

    private var statusColor: Color {
        switch status {
        case .granted: return .green
        case .denied: return .orange
        case .notRequested, .unknown, nil: return .secondary
        }
    }
}
