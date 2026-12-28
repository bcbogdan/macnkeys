import SwiftUI

/// A scrolling page that starts with its title and scrolls back up when `editorID` changes to a new editor.
struct PageLayout<Actions: View, Content: View>: View {
    private enum Anchor {
        case top
    }

    let title: String
    let subtitle: String
    var editorID: UUID?
    var searchRequests = 0
    var cursor: String?
    @ViewBuilder var actions: Actions
    @ViewBuilder var content: Content

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header.padding(.bottom, 28).id(Anchor.top)
                    content
                }
                .frame(maxWidth: Theme.contentWidth)
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 40)
                .frame(maxWidth: .infinity)
            }
            .onChange(of: editorID) { id in
                if id != nil {
                    proxy.scrollTo(Anchor.top, anchor: .top)
                }
            }
            .onChange(of: searchRequests) { _ in proxy.scrollTo(Anchor.top, anchor: .top) }
            .onChange(of: cursor) { cursor in
                if let cursor {
                    proxy.scrollTo(cursor)
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 22, weight: .bold))
                    .tracking(-0.2)
                    .foregroundColor(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                Text(subtitle)
                    .font(.system(size: 13.5))
                    .foregroundColor(Theme.textDim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            HStack(spacing: 8) { actions }
        }
    }
}

struct EmptyList<Actions: View>: View {
    let message: String
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: 14) {
            Text(message)
                .font(.system(size: 13.5))
                .foregroundColor(Theme.textDim)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) { actions }
        }
        .padding(.vertical, 50)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius)
                .strokeBorder(Theme.border, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        )
    }
}
