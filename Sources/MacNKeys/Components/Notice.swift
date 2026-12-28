import SwiftUI

/// A message with the buttons to deal with it.
struct Notice<Actions: View>: View {
    enum Kind {
        case info
        case warning
        case error
    }

    let kind: Kind
    let title: String
    var message: String?
    @ViewBuilder var actions: Actions

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: symbolName)
                .foregroundColor(color)
                .accessibilityLabel(kind == .info ? "Note" : "Warning")

            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 13.5, weight: .semibold)).foregroundColor(Theme.text)
                if let message {
                    Text(message).font(.system(size: 12)).foregroundColor(Theme.text.opacity(0.8)).textSelection(.enabled)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) { actions }.buttonStyle(.theme(.secondary, small: true))
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .card(fill, border: border)
        .accessibilityElement(children: .contain)
    }

    private var symbolName: String {
        switch kind {
        case .info: return "pause.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .error: return "xmark.octagon.fill"
        }
    }

    private var color: Color {
        kind == .error ? Theme.danger : Theme.accent
    }

    private var fill: Color {
        switch kind {
        case .info: return Theme.panel
        case .warning: return Theme.accentTint
        case .error: return Theme.dangerDim.opacity(0.5)
        }
    }

    private var border: Color {
        switch kind {
        case .info: return Theme.border
        case .warning: return Theme.accentDim
        case .error: return Theme.dangerDim
        }
    }
}

/// One line explaining a problem, next to what causes it.
struct ProblemText: View {
    let message: String
    var isError = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Image(systemName: isError ? "xmark.octagon.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 10.5))
                .accessibilityLabel(isError ? "Error" : "Warning")
            Text(message).fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 12))
        .foregroundColor(isError ? Theme.danger : Theme.accent)
    }
}
