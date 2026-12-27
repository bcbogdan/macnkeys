import SwiftUI

struct Keycaps: View {
    let parts: [String]
    let spoken: String

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                Text(part)
                    .font(.system(.callout, design: .rounded).weight(.medium))
                    .foregroundColor(.primary)
                    .fixedSize()
                    .padding(.horizontal, 5)
                    .frame(minWidth: 22, minHeight: 20)
                    .background(Color(nsColor: .controlBackgroundColor), in: shape)
                    .overlay(shape.strokeBorder(Color.primary.opacity(0.25)))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 5)
    }
}
