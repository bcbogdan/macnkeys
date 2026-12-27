import MackeysCore
import SwiftUI

struct Banner<Actions: View>: View {
    enum Kind {
        case info
        case warning
        case error

        var symbolName: String {
            switch self {
            case .info: return "info.circle.fill"
            case .warning: return "exclamationmark.triangle.fill"
            case .error: return "xmark.octagon.fill"
            }
        }

        var color: Color {
            switch self {
            case .info: return .accentColor
            case .warning: return .orange
            case .error: return .red
            }
        }
    }

    let kind: Kind
    let title: String
    var message: String?
    @ViewBuilder var actions: Actions

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: kind.symbolName)
                .foregroundStyle(kind.color)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.semibold)
                if let message {
                    Text(message)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack { actions }.fixedSize()
        }
        .padding(12)
        .background(kind.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .contain)
    }
}

extension Banner where Actions == EmptyView {
    init(kind: Kind, title: String, message: String? = nil) {
        self.init(kind: kind, title: title, message: message) { EmptyView() }
    }
}

struct ConfigErrorBanner: View {
    @EnvironmentObject private var appState: MackeysAppState
    let message: String

    var body: some View {
        Banner(
            kind: .error,
            title: "The config file could not be loaded",
            message: "\(message)\n\(consequence)"
        ) {
            RevealConfigButton()
            Button("Reload") { appState.reloadConfig() }
        }
    }

    private var consequence: String {
        appState.loadedConfig == nil
            ? "No shortcuts or remaps are active, and editing is off until this is fixed."
            : "The last working settings stay active. Editing is off until this is fixed."
    }
}

struct RevealConfigButton: View {
    @EnvironmentObject private var appState: MackeysAppState

    var body: some View {
        Button("Show in Finder") {
            if let path = appState.configPath {
                NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: path)])
            }
        }
        .disabled(appState.configPath == nil)
    }
}
