import SwiftUI

/// The card that editors and settings groups are shown in.
struct Panel<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(Theme.text)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .card()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

struct Field<Content: View>: View {
    let label: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.textDim)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

struct HelpText: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundColor(Theme.textDim)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct PanelSeparator: View {
    var body: some View {
        Theme.borderSoft.frame(height: 1)
    }
}

struct PanelActions: View {
    var hint: String?
    let saveTitle: String
    let canSave: Bool
    let onCancel: () -> Void
    let onSave: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            PanelSeparator()
            HStack(spacing: 8) {
                if let hint {
                    HelpText(hint)
                }
                Spacer(minLength: 0)
                Button("Cancel", action: onCancel).buttonStyle(.theme(.ghost))
                Button(saveTitle, action: onSave).buttonStyle(.theme(.primary)).disabled(!canSave)
            }
        }
        .padding(.top, 2)
    }
}
