import SwiftUI

struct ThemeButtonStyle: ButtonStyle {
    enum Kind {
        case primary
        case secondary
        case ghost
        case danger
    }

    let kind: Kind
    var isSmall = false

    func makeBody(configuration: Configuration) -> some View {
        ThemeButtonBody(configuration: configuration, kind: kind, isSmall: isSmall)
    }
}

extension ButtonStyle where Self == ThemeButtonStyle {
    static func theme(_ kind: ThemeButtonStyle.Kind, small: Bool = false) -> ThemeButtonStyle {
        ThemeButtonStyle(kind: kind, isSmall: small)
    }
}

private struct ThemeButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let kind: ThemeButtonStyle.Kind
    let isSmall: Bool

    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    var body: some View {
        configuration.label
            .font(.system(size: isSmall ? 12 : 13.5, weight: .semibold))
            .lineLimit(1)
            .fixedSize()
            .foregroundColor(foreground)
            .padding(.horizontal, horizontalPadding)
            .frame(minHeight: isSmall ? 26 : kind == .ghost || kind == .danger ? 32 : 38)
            .card(background, border: border, radius: Theme.controlRadius)
            .contentShape(RoundedRectangle(cornerRadius: Theme.controlRadius))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.45)
            .onHover { isHovered = $0 && isEnabled }
    }

    private var horizontalPadding: CGFloat {
        if isSmall {
            return 10
        }

        return kind == .ghost || kind == .danger ? 10 : 16
    }

    private var foreground: Color {
        switch kind {
        case .primary: return Theme.onAccent
        case .secondary: return Theme.text
        case .ghost: return isHovered ? Theme.text : Theme.textDim
        case .danger: return Theme.danger
        }
    }

    private var background: Color {
        switch kind {
        case .primary: return isHovered ? Theme.accentHover : Theme.accent
        case .secondary: return isHovered ? Theme.raisedHover : Theme.raised
        case .ghost: return isHovered ? Theme.raised : .clear
        case .danger: return isHovered ? Theme.dangerDim : .clear
        }
    }

    private var border: Color {
        kind == .secondary ? Theme.border : .clear
    }
}
