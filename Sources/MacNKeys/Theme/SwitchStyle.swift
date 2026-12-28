import SwiftUI

struct SwitchStyle: ToggleStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            Capsule()
                .fill(configuration.isOn ? Theme.accentDim : Theme.keycap)
                .overlay(Capsule().inset(by: 0.5).stroke(configuration.isOn ? .clear : Theme.border))
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle()
                        .fill(configuration.isOn ? Theme.accent : Theme.faint)
                        .frame(width: 14, height: 14)
                        .shadow(color: configuration.isOn ? Theme.accent.opacity(0.22) : .clear, radius: 3)
                        .padding(.horizontal, 3)
                }
                .frame(width: 36, height: 20)
                .contentShape(Capsule())
                .animation(reducesMotion ? nil : .easeOut(duration: 0.15), value: configuration.isOn)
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
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13.5, weight: .medium)).foregroundColor(Theme.text)
                if let detail {
                    Text(detail).font(.system(size: 12)).foregroundColor(Theme.textDim)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityHidden(true)
            Spacer(minLength: 0)
            Toggle(title, isOn: $isOn).toggleStyle(SwitchStyle())
        }
    }
}
