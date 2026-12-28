extension WindowAction {
    public static let pickerColumns = 7

    /// Every placement in rows of related ones: whole and halves, quarters and thirds, then the rest.
    public static let pickerOrder: [WindowAction] = [
        .maximize, .almostMaximize, .center, .leftHalf, .rightHalf, .topHalf, .bottomHalf,
        .topLeftQuarter, .topRightQuarter, .bottomLeftQuarter, .bottomRightQuarter, .firstThird, .centerThird, .lastThird,
        .firstTwoThirds, .lastTwoThirds, .toggleFullscreen, .minimize, .restore, .previousDisplay, .nextDisplay
    ]
}
