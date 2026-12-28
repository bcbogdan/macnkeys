import SwiftUI

/// A page that fills the window without scrolling: a title, notices, then content that scrolls inside itself where it must.
struct PageLayout<Actions: View, Notices: View, Content: View>: View {
    let title: String
    let subtitle: String
    /// Shows the logo and spells the title like it.
    var isBranded = false
    let model: AppModel
    @ViewBuilder var actions: Actions
    @ViewBuilder var notices: Notices
    @ViewBuilder var content: Content

    @State private var hasNotices = false

    var body: some View {
        VStack(spacing: 0) {
            header.padding(.top, Theme.Space.m).padding(.bottom, 20)
            noticeArea
            VStack(spacing: Theme.Space.m) { content }
        }
        .frame(maxWidth: Theme.Size.content)
        .padding(.horizontal, Theme.Size.pageMargin)
        .padding(.bottom, Theme.Size.pageMargin)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// Several notices at once scroll before they take the space the content needs.
    private var noticeArea: some View {
        ScrollArea(fade: Theme.background, minHeight: Theme.Size.noticeMinimum) {
            VStack(spacing: Theme.Space.s) {
                SharedNotices(model: model)
                notices
            }
        }
        .onPreferenceChange(ScrollMetrics.Key.self) { hasNotices = ($0?.contentHeight ?? 0) > 0 }
        .padding(.bottom, hasNotices ? Theme.Space.m : 0)
        .layoutPriority(1)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: Theme.Space.l) {
            if isBranded {
                AppIconView(size: Theme.Size.appIcon).padding(.trailing, -Theme.Space.xs)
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

private struct AppIconView: View {
    let size: CGFloat

    var body: some View {
        Image(nsImage: AppIcon.image)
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
        ViewThatFits(in: .vertical) {
            VStack(spacing: Theme.Space.l) {
                switch picture {
                case .keys(let keys): PastaKeycaps(keys: keys)
                case .appIcon: AppIconView(size: 104)
                case .mark: BrandMark(foreground: Theme.textDim).frame(width: 56, height: 56)
                }
                explanation
            }
            .padding(.vertical, 40)
            explanation.padding(.vertical, Theme.Space.l)
        }
        .frame(maxWidth: .infinity)
    }

    private var explanation: some View {
        VStack(spacing: Theme.Space.l) {
            VStack(spacing: Theme.Space.xs) {
                Text(title).font(Typography.subtitle).foregroundColor(Theme.text)
                if let message {
                    HelpText(message).multilineTextAlignment(.center).frame(maxWidth: 380)
                }
            }
            HStack(spacing: Theme.Space.s) { actions }
        }
    }
}
