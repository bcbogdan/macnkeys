import SwiftUI

/// The list of a page: the only part of it that scrolls, inside its own surface. Rows are created as they come into view.
struct ScrollingList<Content: View>: View {
    private enum Anchor {
        case top
    }

    private struct Position: Equatable {
        let cursor: String?
        let filter: [AnyHashable]
        let rowCount: Int
    }

    let rowCount: Int
    var minHeight = Theme.Size.listMinimum
    /// The row the arrow keys are on.
    var cursor: String?
    /// The id of the row or view that contains the open editor, which must report its height with `containsEditor`.
    var editor: String?
    /// Starts over at the top whenever this changes.
    var filter: [AnyHashable] = []
    @ViewBuilder var content: Content

    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var editorHeight: CGFloat = 0
    @State private var viewportHeight: CGFloat = 0

    var body: some View {
        ScrollViewReader { proxy in
            ScrollArea(fade: Theme.surface, minHeight: minHeight) {
                LazyVStack(spacing: 0) {
                    Color.clear.frame(height: 0).id(Anchor.top)
                    content
                }
            }
            .background(Theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.surface, style: .continuous))
            .onPreferenceChange(ScrollMetrics.Key.self) { metrics in
                if let metrics, metrics.viewportHeight != viewportHeight {
                    viewportHeight = metrics.viewportHeight
                }
            }
            .onPreferenceChange(EditorHeightKey.self) { height in
                // Zero while the editor is scrolled out of view. Its return must not scroll the list.
                if height > 0, height != editorHeight {
                    editorHeight = height
                }
            }
            .task(id: editor) {
                guard let editor else {
                    return
                }

                // Its row may not exist yet, and only once it is fully open is its height known.
                proxy.scrollTo(editor)
                await rowsToSettle()
                if !Task.isCancelled {
                    withAnimation(reducesMotion ? nil : Theme.Motion.standard) { reveal(editor, proxy) }
                }
            }
            .onChange(of: editorHeight) { height in
                if let editor, height <= viewportHeight {
                    withAnimation(reducesMotion ? nil : Theme.Motion.standard) { reveal(editor, proxy) }
                }
            }
            .onChange(of: viewportHeight) { _ in
                if let editor {
                    reveal(editor, proxy)
                }
            }
            .onChange(of: position) { [old = position] new in
                if let cursor = new.cursor, cursor != old.cursor {
                    proxy.scrollTo(cursor)
                    if new.rowCount != old.rowCount {
                        // A row that was just added or unhidden cannot be scrolled to yet.
                        Task {
                            await rowsToSettle()
                            proxy.scrollTo(cursor)
                        }
                    }
                } else if new.filter != old.filter {
                    if let editor {
                        reveal(editor, proxy)
                    } else {
                        proxy.scrollTo(Anchor.top, anchor: .top)
                    }
                }
            }
        }
    }

    private var position: Position {
        Position(cursor: cursor, filter: filter, rowCount: rowCount)
    }

    private func rowsToSettle() async {
        try? await Task.sleep(nanoseconds: UInt64(Theme.Motion.standardDuration * 1_000_000_000))
    }

    /// Shows all of the editor, or its start if it is too tall. Its buttons stay in view either way.
    private func reveal(_ editor: String, _ proxy: ScrollViewProxy) {
        proxy.scrollTo(editor, anchor: editorHeight <= viewportHeight ? nil : .top)
    }
}

private enum EditorHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

extension View {
    /// Tells the list around it how much there is to scroll into view.
    func containsEditor(_ isContained: Bool = true) -> some View {
        background {
            GeometryReader { Color.clear.preference(key: EditorHeightKey.self, value: isContained ? $0.size.height : 0) }
        }
    }
}
