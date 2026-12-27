import SwiftUI

struct EmptyState<Actions: View>: View {
    let symbolName: String
    let title: String
    let message: String
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbolName)
                .font(.system(size: 34))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(title).font(.headline)
            Text(message)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            HStack { actions }.padding(.top, 4)
        }
        .frame(maxWidth: 360)
        .padding(24)
    }
}
