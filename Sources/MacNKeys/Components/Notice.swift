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
        HStack(alignment: .center, spacing: Theme.Space.m) {
            Image(systemName: symbolName)
                .font(.system(size: 14))
                .foregroundColor(color)
                .frame(width: Theme.Size.rowIcon)
                .accessibilityLabel(kind == .info ? "Note" : "Warning")

            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Typography.body).foregroundColor(Theme.text)
                if let message {
                    Text(message).font(Typography.caption).foregroundColor(Theme.textDim).textSelection(.enabled)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: Theme.Space.s) { actions }.buttonStyle(.theme(.secondary, small: true))
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 14)
        .tone(fill, radius: Theme.Radius.surface)
        .transition(.opacity)
        .accessibilityElement(children: .contain)
    }

    private var symbolName: String {
        switch kind {
        case .info: return "pause.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .error: return "exclamationmark.octagon.fill"
        }
    }

    private var color: Color {
        switch kind {
        case .info: return Theme.textDim
        case .warning: return Theme.warning
        case .error: return Theme.danger
        }
    }

    private var fill: Color {
        switch kind {
        case .info: return Theme.surface
        case .warning: return Theme.warningTint
        case .error: return Theme.dangerTint
        }
    }
}

/// One line explaining a problem, next to what causes it.
struct ProblemText: View {
    let message: String
    var isError = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Image(systemName: isError ? "exclamationmark.octagon.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 10))
                .accessibilityLabel(isError ? "Error" : "Warning")
            Text(message).fixedSize(horizontal: false, vertical: true)
        }
        .font(Typography.caption)
        .foregroundColor(isError ? Theme.danger : Theme.warning)
    }
}
