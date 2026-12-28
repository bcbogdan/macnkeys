import SwiftUI

/// A scrolling page that starts with its title and brings a newly opened editor into view.
struct PageLayout<Actions: View, Content: View>: View {
    private enum Anchor {
        case top
    }

    let title: String
    let subtitle: String
    /// Shows the logo and spells the title like it.
    var isBranded = false
    var editorID: UUID?
    /// The row the editor is below. `nil` for one at the top.
    var editedRow: String?
    var searchRequests = 0
    var cursor: String?
    @ViewBuilder var actions: Actions
    @ViewBuilder var content: Content

    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header.padding(.top, Theme.Space.m).padding(.bottom, 20).id(Anchor.top)
                    content
                }
                .frame(maxWidth: Theme.Size.content)
                .padding(.horizontal, 20)
                .padding(.bottom, Theme.Space.xl)
                .frame(maxWidth: .infinity)
            }
            .overlay(alignment: .top) {
                LinearGradient(colors: [Theme.background, .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: Theme.Space.m)
                    .allowsHitTesting(false)
            }
            .task(id: editorID) {
                guard editorID != nil else {
                    return
                }

                // Only once it is fully open does the editor have the height to scroll to.
                try? await Task.sleep(nanoseconds: UInt64(Theme.Motion.standardDuration * 1_000_000_000))
                guard !Task.isCancelled else {
                    return
                }

                withAnimation(reducesMotion ? nil : Theme.Motion.standard) {
                    if let editedRow {
                        proxy.scrollTo(editedRow)
                    } else {
                        proxy.scrollTo(Anchor.top, anchor: .top)
                    }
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
        HStack(alignment: .center, spacing: Theme.Space.l) {
            if isBranded {
                AppIcon(size: Theme.Size.appIcon).padding(.trailing, -Theme.Space.xs)
            }
            VStack(alignment: .leading, spacing: 2) {
                Group {
                    if isBranded {
                        BrandTitle()
                    } else {
                        Text(title)
                    }
                }
                .font(Typography.title)
                .foregroundColor(Theme.text)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(title)
                .accessibilityAddTraits(.isHeader)
                Text(subtitle)
                    .font(Typography.caption)
                    .foregroundColor(Theme.textDim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            HStack(spacing: Theme.Space.s) { actions }
        }
    }
}

/// The name with its "n" on a key, as in the logo.
private struct BrandTitle: View {
    var body: some View {
        HStack(spacing: 6) {
            Text("Mac")
            Keycap(label: "n", height: Theme.Size.keycap, isBrand: true)
            Text("Keys")
        }
    }
}

enum EmptyListPicture {
    /// An example of what the list could hold.
    case keys([String])
    case appIcon
    case mark
}

private struct AppIcon: View {
    let size: CGFloat

    var body: some View {
        Image(nsImage: NSApp.applicationIconImage)
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

struct EmptyList<Actions: View>: View {
    let title: String
    var message: String?
    let picture: EmptyListPicture
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: Theme.Space.l) {
            switch picture {
            case .keys(let keys): PastaKeycaps(keys: keys)
            case .appIcon: AppIcon(size: 104)
            case .mark: BrandMark(foreground: Theme.textDim).frame(width: 56, height: 56)
            }
            VStack(spacing: Theme.Space.xs) {
                Text(title).font(Typography.subtitle).foregroundColor(Theme.text)
                if let message {
                    HelpText(message).multilineTextAlignment(.center).frame(maxWidth: 380)
                }
            }
            HStack(spacing: Theme.Space.s) { actions }
        }
        .padding(.vertical, 40)
        .frame(maxWidth: .infinity)
    }
}
