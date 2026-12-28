import SwiftUI

/// Tiles of equal size to pick one of several actions.
struct OptionGrid<Value: Hashable, Glyph: View>: View {
    let options: [Value]
    let columns: Int
    @Binding var selection: Value
    let title: (Value) -> String
    @ViewBuilder var glyph: (Value, Bool) -> Glyph

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
            ForEach(options, id: \.self) { option in
                tile(option, isSelected: option == selection)
            }
        }
    }

    private func tile(_ option: Value, isSelected: Bool) -> some View {
        Button {
            selection = option
        } label: {
            VStack(spacing: 6) {
                glyph(option, isSelected)
                    .foregroundColor(isSelected ? Theme.accent : Theme.textDim)
                    .frame(height: 26)
                Text(title(option))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(isSelected ? Theme.accent : Theme.textDim)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .padding(.top, 10)
            .padding(.bottom, 8)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .card(
                isSelected ? Theme.accentTint : Theme.raised,
                border: isSelected ? Theme.accentDim : Theme.border,
                radius: Theme.controlRadius
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title(option))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
