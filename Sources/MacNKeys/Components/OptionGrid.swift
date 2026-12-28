import SwiftUI

/// Tiles of equal size to pick one of several actions.
struct OptionGrid<Value: Hashable, Glyph: View>: View {
    let options: [Value]
    let columns: Int
    var showsTitles = true
    @Binding var selection: Value
    /// The option under the pointer.
    var hovered: Binding<Value?> = .constant(nil)
    let title: (Value) -> String
    @ViewBuilder var glyph: (Value) -> Glyph

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columns), spacing: 6) {
            ForEach(options, id: \.self) { option in
                OptionTile(
                    title: title(option), showsTitle: showsTitles, isSelected: option == selection,
                    onSelect: { selection = option },
                    onHover: { isInside in
                        if isInside {
                            hovered.wrappedValue = option
                        } else if hovered.wrappedValue == option {
                            hovered.wrappedValue = nil
                        }
                    }
                ) { glyph(option) }
            }
        }
    }
}

private struct OptionTile<Glyph: View>: View {
    let title: String
    let showsTitle: Bool
    let isSelected: Bool
    let onSelect: () -> Void
    let onHover: (Bool) -> Void
    @ViewBuilder var glyph: Glyph

    @State private var isHovered = false

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: Theme.Space.s) {
                glyph.foregroundColor(isSelected ? Theme.accentText : Theme.textDim).frame(minWidth: 18)
                if showsTitle {
                    Text(title)
                        .font(Typography.label)
                        .foregroundColor(isSelected ? Theme.accentText : Theme.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, showsTitle ? 10 : 0)
            .frame(maxWidth: .infinity)
            .frame(height: 38)
            .tone(background)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover {
            isHovered = $0
            onHover($0)
        }
        .motion(Theme.Motion.quick, value: isHovered)
        .motion(Theme.Motion.quick, value: isSelected)
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var background: Color {
        if isSelected {
            return Theme.accentTint
        }
        return isHovered ? Theme.raisedHover : Theme.raised
    }
}
