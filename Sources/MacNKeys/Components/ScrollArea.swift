import SwiftUI

/// Scrolls its content once that no longer fits, and is only as tall as it until then. Fades where content is cut off.
struct ScrollArea<Content: View>: View {
    /// The color of whatever is behind the content.
    let fade: Color
    /// What to keep of the content when space is short.
    var minHeight: CGFloat = 0
    var maxHeight = CGFloat.infinity
    @ViewBuilder var content: Content

    @State private var contentHeight: CGFloat?
    @State private var cutEdges: VerticalEdge.Set = []

    var body: some View {
        GeometryReader { viewport in
            ScrollView {
                content
                    .frame(maxWidth: .infinity)
                    .background {
                        GeometryReader { content in
                            let frame = content.frame(in: .named(ScrollMetrics.space))
                            Color.clear.preference(key: ScrollMetrics.Key.self, value: ScrollMetrics(
                                contentHeight: frame.height, viewportHeight: viewport.size.height, offset: -frame.minY
                            ))
                        }
                    }
                    .environment(\.scrollViewportHeight, viewport.size.height)
            }
            .coordinateSpace(name: ScrollMetrics.space)
        }
        .frame(minHeight: min(minHeight, contentHeight ?? minHeight), maxHeight: min(maxHeight, contentHeight ?? maxHeight))
        .overlay(alignment: .top) { fade(at: .top) }
        .overlay(alignment: .bottom) { fade(at: .bottom) }
        // Only what changes rarely is stored, so that scrolling does not evaluate the content again.
        .onPreferenceChange(ScrollMetrics.Key.self) { metrics in
            guard let metrics else {
                return
            }

            if contentHeight != metrics.contentHeight {
                contentHeight = metrics.contentHeight
            }
            if cutEdges != metrics.cutEdges {
                cutEdges = metrics.cutEdges
            }
        }
    }

    private func fade(at edge: VerticalEdge) -> some View {
        LinearGradient(
            colors: [fade, fade.opacity(0)],
            startPoint: edge == .top ? .top : .bottom, endPoint: edge == .top ? .bottom : .top
        )
        .frame(height: Theme.Size.scrollFade)
        .opacity(cutEdges.contains(VerticalEdge.Set(edge)) ? 1 : 0)
        .motion(Theme.Motion.quick, value: cutEdges)
        .allowsHitTesting(false)
    }
}

struct ScrollMetrics: Equatable {
    /// The visible part of the nearest scroll area, whose origin is its top left corner.
    static let space = "ScrollArea"

    let contentHeight: CGFloat
    let viewportHeight: CGFloat
    let offset: CGFloat

    var cutEdges: VerticalEdge.Set {
        var edges: VerticalEdge.Set = []
        if offset > 1 {
            edges.insert(.top)
        }
        if contentHeight - offset - viewportHeight > 1 {
            edges.insert(.bottom)
        }
        return edges
    }

    enum Key: PreferenceKey {
        static let defaultValue: ScrollMetrics? = nil

        static func reduce(value: inout ScrollMetrics?, nextValue: () -> ScrollMetrics?) {
            value = value ?? nextValue()
        }
    }
}

private enum ScrollViewportHeightKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

extension EnvironmentValues {
    /// `nil` outside of a scroll area.
    var scrollViewportHeight: CGFloat? {
        get { self[ScrollViewportHeightKey.self] }
        set { self[ScrollViewportHeightKey.self] = newValue }
    }
}
