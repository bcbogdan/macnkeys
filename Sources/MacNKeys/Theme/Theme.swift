import SwiftUI

/// The colors of docs/design-reference.html. Its faint text color is only used for shapes, because it is too dark to read.
enum Theme {
    static let background = Color(hex: 0x0F1115)
    static let panel = Color(hex: 0x171A21)
    static let raised = Color(hex: 0x1C1F28)
    static let raisedHover = Color(hex: 0x21252F)
    static let keycapTop = Color(hex: 0x2B303B)
    static let keycap = Color(hex: 0x20242D)
    static let keycapEdge = Color(hex: 0x101217)
    static let border = Color(hex: 0x2A2E38)
    static let borderSoft = Color(hex: 0x22252E)
    static let text = Color(hex: 0xE9E7DE)
    static let textDim = Color(hex: 0x8B8D97)
    static let faint = Color(hex: 0x5C5F6B)
    static let accent = Color(hex: 0xF2A93B)
    static let accentHover = Color(hex: 0xF5B654)
    static let accentDim = Color(hex: 0x5C4826)
    static let accentTint = Color(hex: 0x221C10)
    static let onAccent = Color(hex: 0x241A05)
    static let danger = Color(hex: 0xE35D52)
    static let dangerDim = Color(hex: 0x4A2320)
    static let ok = Color(hex: 0x5CC98A)

    static let apps = Color(hex: 0x7FA8E0)
    static let window = Color(hex: 0x8FCB9B)
    static let spotify = Color(hex: 0xD591D8)
    static let links = Color(hex: 0x74C7CF)
    static let system = Color(hex: 0xE0A08A)

    static let contentWidth: CGFloat = 760
    static let radius: CGFloat = 10
    static let controlRadius: CGFloat = 8
}

extension Color {
    fileprivate init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

extension View {
    func card(
        _ fill: Color = Theme.panel,
        border: Color = Theme.border,
        radius: CGFloat = Theme.radius
    ) -> some View {
        background(fill, in: RoundedRectangle(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(border))
    }
}
