import MackeysCore
import SwiftUI

struct WindowActionPicker: View {
    @Binding var selection: WindowAction

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            LabeledContent("Placement") {
                Text(selection.displayName)
            }

            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                ForEach(WindowActionGroup.allCases) { group in
                    GridRow {
                        Text(group.rawValue)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        HStack(spacing: 6) {
                            ForEach(group.actions, id: \.self, content: button)
                        }
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(group.rawValue)
                }
            }
        }
    }

    private func button(for action: WindowAction) -> some View {
        let isSelected = action == selection
        return Button {
            selection = action
        } label: {
            WindowActionGlyph(action: action)
                .frame(width: 30, height: 21)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(
                    isSelected ? Color.accentColor.opacity(0.2) : Color.primary.opacity(0.05),
                    in: RoundedRectangle(cornerRadius: 6)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 1.5)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(action.displayName)
        .accessibilityLabel(action.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
