import CoreGraphics

/// Frame math in Cocoa coordinates.
public enum WindowFrameCalculator {
    /// `nil` for actions that are not a fixed placement on the current display.
    public static func frame(for action: WindowAction, visibleFrame: CGRect) -> CGRect? {
        unitFrame(for: action).map { unit in
            let left = (visibleFrame.minX + unit.minX * visibleFrame.width).rounded()
            let right = (visibleFrame.minX + unit.maxX * visibleFrame.width).rounded()
            let bottom = (visibleFrame.minY + unit.minY * visibleFrame.height).rounded()
            let top = (visibleFrame.minY + unit.maxY * visibleFrame.height).rounded()
            return CGRect(x: left, y: bottom, width: right - left, height: top - bottom)
        }
    }

    /// Keeps the relative position and size of `frame` when moving it to another visible frame.
    public static func relocated(_ frame: CGRect, from source: CGRect, to destination: CGRect) -> CGRect {
        let scaleX = destination.width / source.width
        let scaleY = destination.height / source.height
        return CGRect(
            x: (destination.minX + (frame.minX - source.minX) * scaleX).rounded(),
            y: (destination.minY + (frame.minY - source.minY) * scaleY).rounded(),
            width: (frame.width * scaleX).rounded(),
            height: (frame.height * scaleY).rounded()
        )
    }

    public static func centered(_ size: CGSize, in frame: CGRect) -> CGRect {
        CGRect(
            x: (frame.midX - size.width / 2).rounded(),
            y: (frame.midY - size.height / 2).rounded(),
            width: size.width,
            height: size.height
        )
    }

    /// Moves `frame` inside `bounds`. If it is too large, the top left corner stays visible.
    public static func shifted(_ frame: CGRect, into bounds: CGRect) -> CGRect {
        CGRect(
            x: max(min(frame.minX, bounds.maxX - frame.width), bounds.minX),
            y: min(max(frame.minY, bounds.minY), bounds.maxY - frame.height),
            width: frame.width,
            height: frame.height
        )
    }

    private static func unitFrame(for action: WindowAction) -> CGRect? {
        let third = 1.0 / 3

        switch action {
        case .maximize: return CGRect(x: 0, y: 0, width: 1, height: 1)
        case .almostMaximize: return CGRect(x: 0.05, y: 0.05, width: 0.9, height: 0.9)
        case .leftHalf: return CGRect(x: 0, y: 0, width: 0.5, height: 1)
        case .rightHalf: return CGRect(x: 0.5, y: 0, width: 0.5, height: 1)
        case .topHalf: return CGRect(x: 0, y: 0.5, width: 1, height: 0.5)
        case .bottomHalf: return CGRect(x: 0, y: 0, width: 1, height: 0.5)
        case .topLeftQuarter: return CGRect(x: 0, y: 0.5, width: 0.5, height: 0.5)
        case .topRightQuarter: return CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)
        case .bottomLeftQuarter: return CGRect(x: 0, y: 0, width: 0.5, height: 0.5)
        case .bottomRightQuarter: return CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5)
        case .firstThird: return CGRect(x: 0, y: 0, width: third, height: 1)
        case .centerThird: return CGRect(x: third, y: 0, width: third, height: 1)
        case .lastThird: return CGRect(x: 2 * third, y: 0, width: third, height: 1)
        case .firstTwoThirds: return CGRect(x: 0, y: 0, width: 2 * third, height: 1)
        case .lastTwoThirds: return CGRect(x: third, y: 0, width: 2 * third, height: 1)
        case .center: return CGRect(x: 0.15, y: 0.15, width: 0.7, height: 0.7)
        case .minimize, .restore, .nextDisplay, .previousDisplay, .toggleFullscreen: return nil
        }
    }
}
