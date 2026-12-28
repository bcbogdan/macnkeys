import SwiftUI

struct Keycaps: View {
    let parts: [String]
    var height = Theme.Size.keycap
    var look = Keycap.Look.normal

    var body: some View {
        HStack(spacing: height / 6) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                Keycap(label: part, height: height, look: look)
                    .transition(.offset(y: -height / 6).combined(with: .opacity))
            }
        }
    }
}

struct Keycap: View {
    enum Look {
        case normal
        /// Held down, or switched on.
        case pressed
        /// Belongs to something that is off.
        case dimmed
        /// Stands for a key that is still missing.
        case empty
    }

    let label: String
    var height = Theme.Size.keycap
    var look = Look.normal
    /// The "n" of the logo.
    var isBrand = false

    var body: some View {
        Text(label)
            .font(isBrand ? Typography.brandKeycap(height: height) : Typography.keycap(label, height: height))
            .foregroundColor(legend)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, label.count > 1 ? height * 0.27 : 0)
            .frame(minWidth: height * 0.98, minHeight: height - rim - front)
            .background { face }
            .padding(.top, rim + travel)
            .padding(.horizontal, rim)
            .padding(.bottom, front - travel)
            .background { sides.padding(.top, travel) }
            .motion(Theme.Motion.press, value: look)
    }

    @ViewBuilder private var face: some View {
        let shape = RoundedRectangle(cornerRadius: height * 0.24, style: .continuous)
        switch look {
        case .normal: shape.fill(vertical(Theme.Key.face)).overlay(shape.strokeBorder(.white.opacity(0.6), lineWidth: rim / 2))
        case .pressed: shape.fill(vertical(Theme.Key.pressedFace))
        case .dimmed, .empty: Color.clear
        }
    }

    @ViewBuilder private var sides: some View {
        let shape = RoundedRectangle(cornerRadius: height * 0.29, style: .continuous)
        switch look {
        case .normal:
            shape.fill(vertical(Theme.Key.side)).shadow(color: Theme.shadow, radius: height / 14, y: height / 20)
        case .pressed: shape.fill(vertical(Theme.Key.pressedSide))
        case .dimmed: shape.fill(Theme.raised)
        case .empty:
            shape.strokeBorder(Theme.textDim.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [height / 10, height / 12]))
        }
    }

    private func vertical(_ colors: [Color]) -> LinearGradient {
        LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
    }

    /// How much of the sides shows around the face.
    private var rim: CGFloat {
        max(1, height / 24)
    }

    /// How much of the side facing the user shows below the face.
    private var front: CGFloat {
        (height / 7).rounded()
    }

    private var travel: CGFloat {
        look == .pressed ? front - rim : 0
    }

    private var legend: Color {
        switch look {
        case .normal: return isBrand || height >= Theme.Size.largeKeycap ? Theme.Key.brandLegend : Theme.Key.legend
        case .pressed: return Theme.Key.legend
        case .dimmed, .empty: return Theme.textDim
        }
    }
}
