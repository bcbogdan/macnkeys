import SwiftUI

/// Neutral on purpose: most switches are on, and a list of accent colors would outshine its names.
struct SwitchStyle: ToggleStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            Capsule()
                .fill(configuration.isOn ? Theme.switchOn : Theme.switchOff)
                .frame(width: 28, height: 17)
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle()
                        .fill(configuration.isOn ? Theme.switchKnob : Theme.faint)
                        .shadow(color: Theme.shadow, radius: 1, y: 0.5)
                        .padding(2.5)
                }
                .padding(.vertical, 5)
                .contentShape(Rectangle())
                .motion(Theme.Motion.quick, value: configuration.isOn)
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.45)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

/// A switch with its label on the left, across the whole width.
struct SwitchRow: View {
    let title: String
    var detail: String?
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: Theme.Space.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Typography.body).foregroundColor(Theme.text)
                if let detail {
                    HelpText(detail)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityHidden(true)
            Spacer(minLength: 0)
            Toggle(title, isOn: $isOn).toggleStyle(SwitchStyle())
        }
    }
}
