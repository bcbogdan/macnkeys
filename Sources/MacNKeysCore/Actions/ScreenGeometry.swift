import CoreGraphics

/// A display in Cocoa global coordinates: origin at the bottom left of the primary display, y pointing up.
public struct DisplayGeometry: Equatable, Sendable {
    public var frame: CGRect
    public var visibleFrame: CGRect

    public init(frame: CGRect, visibleFrame: CGRect) {
        self.frame = frame
        self.visibleFrame = visibleFrame
    }
}

public enum ScreenGeometry {
    /// Accessibility coordinates start at the top left of the primary display with y pointing down.
    /// Only the primary display's height matters, whichever display the rectangle is on.
    public static func cocoaRect(fromAccessibility rect: CGRect, primaryDisplayHeight: CGFloat) -> CGRect {
        flipped(rect, primaryDisplayHeight: primaryDisplayHeight)
    }

    public static func accessibilityRect(fromCocoa rect: CGRect, primaryDisplayHeight: CGFloat) -> CGRect {
        flipped(rect, primaryDisplayHeight: primaryDisplayHeight)
    }

    /// The display showing most of `rect`, or the closest one if it is entirely off screen.
    public static func display(for rect: CGRect, in displays: [DisplayGeometry]) -> DisplayGeometry? {
        let mostCovered = displays.max { visibleArea(of: rect, on: $0) < visibleArea(of: rect, on: $1) }
        if let mostCovered, visibleArea(of: rect, on: mostCovered) > 0 {
            return mostCovered
        }

        return displays.min { squaredDistance(from: rect, to: $0) < squaredDistance(from: rect, to: $1) }
    }

    /// The display `offset` steps away, going left to right and wrapping around.
    public static func display(
        _ offset: Int,
        from display: DisplayGeometry,
        in displays: [DisplayGeometry]
    ) -> DisplayGeometry? {
        let ordered = displays.sorted { ($0.frame.minX, $0.frame.minY) < ($1.frame.minX, $1.frame.minY) }
        guard ordered.count > 1, let index = ordered.firstIndex(of: display) else {
            return nil
        }

        return ordered[(index + offset % ordered.count + ordered.count) % ordered.count]
    }

    private static func flipped(_ rect: CGRect, primaryDisplayHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryDisplayHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    private static func visibleArea(of rect: CGRect, on display: DisplayGeometry) -> CGFloat {
        let intersection = rect.intersection(display.frame)
        return intersection.isNull ? 0 : intersection.width * intersection.height
    }

    private static func squaredDistance(from rect: CGRect, to display: DisplayGeometry) -> CGFloat {
        let dx = max(display.frame.minX - rect.midX, 0, rect.midX - display.frame.maxX)
        let dy = max(display.frame.minY - rect.midY, 0, rect.midY - display.frame.maxY)
        return dx * dx + dy * dy
    }
}
