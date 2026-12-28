import SwiftUI

struct ThemeButtonStyle: ButtonStyle {
    enum Kind {
        case primary
        case secondary
        case ghost
        /// Quiet until the pointer is on it.
        case destructive
    }

    let kind: Kind
    var isSmall = false
    /// An invisible button still takes the keyboard focus and is still read by VoiceOver.
    var isVisible = true

    func makeBody(configuration: Configuration) -> some View {
        ThemeButtonBody(configuration: configuration, style: self)
    }
}

extension ButtonStyle where Self == ThemeButtonStyle {
    static func theme(_ kind: ThemeButtonStyle.Kind, small: Bool = false, isVisible: Bool = true) -> ThemeButtonStyle {
        ThemeButtonStyle(kind: kind, isSmall: small, isVisible: isVisible)
    }
}

private struct ThemeButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let style: ThemeButtonStyle

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var isHovered = false

    var body: some View {
        configuration.label
            .font(style.isSmall ? Typography.label : Typography.heading)
            .lineLimit(1)
            .fixedSize()
            .foregroundColor(foreground)
            .padding(.horizontal, style.isSmall ? Theme.Space.s : Theme.Space.m)
            .frame(minHeight: style.isSmall ? Theme.Size.smallControl : Theme.Size.control)
            .background { background }
            .contentShape(shape)
            .scaleEffect(configuration.isPressed && !reducesMotion ? 0.97 : 1)
            .opacity(style.isVisible ? 1 : 0)
            .onHover { isHovered = $0 }
            .motion(Theme.Motion.quick, value: configuration.isPressed)
            .motion(Theme.Motion.quick, value: isHovered)
            .motion(Theme.Motion.quick, value: style.isVisible)
    }

    private var isActive: Bool {
        isHovered && isEnabled
    }

    private var foreground: Color {
        guard isEnabled else {
            return Theme.textDim.opacity(style.kind == .primary ? 1 : 0.5)
        }

        switch style.kind {
        case .primary: return Theme.onAccent
        case .secondary: return Theme.text
        case .ghost: return isActive ? Theme.text : Theme.textDim
        case .destructive: return isActive ? Theme.danger : Theme.textDim
        }
    }

    @ViewBuilder private var background: some View {
        switch style.kind {
        case .primary where isEnabled:
            shape
                .fill(LinearGradient(
                    colors: [Theme.accentLight, isActive ? Theme.accentLight : Theme.accent], startPoint: .top, endPoint: .bottom
                ))
                .overlay(shape.strokeBorder(Theme.highlight))
                .shadow(color: Theme.shadow, radius: 2, y: 1)
        case .primary: shape.fill(Theme.button)
        case .secondary: shape.fill(isActive ? Theme.buttonHover : Theme.button).opacity(isEnabled ? 1 : 0.5)
        case .ghost: shape.fill(isActive ? Theme.button : .clear)
        case .destructive: shape.fill(isActive ? Theme.dangerTint : .clear)
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: style.isSmall ? Theme.Radius.small : Theme.Radius.control, style: .continuous)
    }
}
