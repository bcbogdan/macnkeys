import SwiftUI

/// Equally wide options in one box.
struct Segmented<Value: Hashable, Icon: View>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value
    @ViewBuilder var icon: (Value) -> Icon

    var body: some View {
        HStack(spacing: 6) {
            ForEach(options, id: \.value) { option in
                let isSelected = option.value == selection
                Button {
                    selection = option.value
                } label: {
                    HStack(spacing: 6) {
                        icon(option.value)
                        Text(option.title).lineLimit(1)
                    }
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(isSelected ? Theme.text : Theme.textDim)
                    .frame(maxWidth: .infinity, minHeight: 32)
                    .background(isSelected ? Theme.keycapTop : .clear, in: RoundedRectangle(cornerRadius: 6))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .card(Theme.raised, radius: Theme.controlRadius)
    }
}

extension Segmented where Icon == EmptyView {
    init(options: [(value: Value, title: String)], selection: Binding<Value>) {
        self.init(options: options, selection: selection) { _ in EmptyView() }
    }
}
