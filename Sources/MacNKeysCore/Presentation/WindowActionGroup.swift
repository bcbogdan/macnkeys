/// The placements the editor offers first, and the ones behind "More placements".
public enum WindowActionGroup {
    public static let common: [WindowAction] = [.maximize, .leftHalf, .rightHalf, .topHalf, .bottomHalf, .center]

    public static let more: [WindowAction] = [
        .topLeftQuarter, .topRightQuarter, .bottomLeftQuarter, .bottomRightQuarter,
        .firstThird, .centerThird, .lastThird, .almostMaximize,
        .firstTwoThirds, .lastTwoThirds, .toggleFullscreen, .restore,
        .minimize, .previousDisplay, .nextDisplay
    ]
}
