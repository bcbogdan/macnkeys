import SwiftUI

struct Keycaps: View {
    let parts: [String]
    var spacing: CGFloat = 4

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                Keycap(label: part)
            }
        }
    }
}

struct Keycap: View {
    private static let edge: CGFloat = 2.5
    let label: String
    var isOn = false

    var body: some View {
        Text(label)
            .font(.system(size: 12, weight: .medium, design: .monospaced))
            .foregroundColor(isOn ? Theme.accent : Theme.text)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 8)
            .frame(minWidth: 30, minHeight: 28 - Self.edge)
            .background(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom), in: shape)
            .overlay(shape.strokeBorder(isOn ? Theme.accentDim : Theme.border))
            .padding(.bottom, Self.edge)
            .background(Theme.keycapEdge, in: shape)
    }

    private var colors: [Color] {
        isOn ? [Theme.accentDim, Theme.accentTint] : [Theme.keycapTop, Theme.keycap]
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 6)
    }
}
