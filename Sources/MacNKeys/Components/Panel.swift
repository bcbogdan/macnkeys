import SwiftUI

/// A surface of its own for something that is not part of a list.
struct Panel<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            Text(title)
                .font(Typography.heading)
                .foregroundColor(Theme.text)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Space.l)
        .tone(Theme.surface, radius: Theme.Radius.surface)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// An editor inside a list, below the row it belongs to or first if it is for something new. While its end is out of view,
/// its buttons float at the bottom of the list.
struct EditorDrawer<Content: View, Actions: View>: View {
    let title: String
    /// Not needed below a row, which already says what is being edited.
    let showsTitle: Bool
    @ViewBuilder var content: Content
    @ViewBuilder var actions: Actions

    @Environment(\.scrollViewportHeight) private var viewportHeight

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            if showsTitle {
                Text(title).font(Typography.heading).foregroundColor(Theme.text).accessibilityAddTraits(.isHeader)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Theme.Space.l)
        .padding(.top, showsTitle ? Theme.Space.l : Theme.Space.xs)
        .padding(.bottom, Theme.Size.editorBar + Theme.Space.xs)
        .background(Theme.surfaceOpen)
        .overlay {
            GeometryReader { drawer in
                let end = drawer.size.height - Theme.Size.editorBar
                let top = barTop(drawerTop: drawer.frame(in: .named(ScrollMetrics.space)).minY, end: end)
                actions
                    .padding(.horizontal, Theme.Space.l)
                    .frame(height: Theme.Size.editorBar)
                    .background(Theme.surfaceOpen)
                    .overlay(alignment: .top) {
                        Hairline().opacity(top < end - 1 ? 1 : 0)
                    }
                    .offset(y: top)
            }
        }
        .transition(.opacity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private func barTop(drawerTop: CGFloat, end: CGFloat) -> CGFloat {
        guard let viewportHeight else {
            return end
        }

        return min(max(viewportHeight - drawerTop - Theme.Size.editorBar, 0), end)
    }
}

/// Rows of settings or states under a small title.
struct ListSection<Accessory: View, Content: View>: View {
    let title: String
    @ViewBuilder var accessory: Accessory
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            HStack {
                Text(title).font(Typography.label).foregroundColor(Theme.textDim).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                accessory
            }
            .padding(.leading, 14)
            ListSurface { content }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

struct Field<Content: View>: View {
    let label: String
    /// The current choice, for options that only show a picture.
    var value: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            HStack(spacing: Theme.Space.s) {
                Text(label).foregroundColor(Theme.textDim)
                if let value {
                    Text(value).foregroundColor(Theme.text).accessibilityHidden(true)
                }
            }
            .font(Typography.label)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

struct HelpText: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(Typography.caption)
            .foregroundColor(Theme.textDim)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct EditorActions: View {
    var hint: String?
    let saveTitle: String
    let canSave: Bool
    var onDelete: (() -> Void)?
    var canDelete = true
    let onCancel: () -> Void
    let onSave: () -> Void

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            if let onDelete {
                Button("Delete", action: onDelete)
                    .buttonStyle(.theme(.destructive))
                    .disabled(!canDelete)
                    .padding(.leading, -Theme.Space.m)
            }
            Spacer(minLength: 0)
            if let hint {
                HelpText(hint).multilineTextAlignment(.trailing)
            }
            Button("Cancel", action: onCancel).buttonStyle(.theme(.ghost))
            Button(saveTitle, action: onSave).buttonStyle(.theme(.primary)).disabled(!canSave)
        }
    }
}
