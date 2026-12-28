import SwiftUI

/// Options in one track, with a pill that slides to the selected one.
struct Segmented<Value: Hashable, Label: View>: View {
    let options: [Value]
    @Binding var selection: Value
    var track = Theme.well
    /// Shares the available width equally, instead of fitting each label.
    var fillsWidth = true
    let accessibilityLabel: (Value) -> String
    @ViewBuilder var label: (Value) -> Label

    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    selection = option
                } label: {
                    label(option)
                        .font(Typography.label)
                        .lineLimit(1)
                        .foregroundColor(isSelected ? Theme.text : Theme.textDim)
                        .padding(.horizontal, fillsWidth ? 2 : 10)
                        .frame(maxWidth: fillsWidth ? .infinity : nil)
                        .frame(height: Theme.Size.control - 4)
                        .background {
                            if isSelected {
                                pill.matchedGeometryEffect(id: "pill", in: namespace)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(accessibilityLabel(option))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .tone(track)
        .motion(Theme.Motion.standard, value: selection)
    }

    private var pill: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous)
        return shape.fill(Theme.segment)
            .overlay(shape.strokeBorder(Theme.highlight).opacity(0.5))
            .shadow(color: Theme.shadow.opacity(0.7), radius: 1.5, y: 1)
    }
}

extension Segmented where Label == Text {
    init(options: [Value], selection: Binding<Value>, title: @escaping (Value) -> String) {
        self.init(options: options, selection: selection, accessibilityLabel: title) { Text(title($0)) }
    }
}
