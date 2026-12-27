public enum WindowActionGroup: String, CaseIterable, Identifiable, Sendable {
    case size = "Size"
    case halves = "Halves"
    case quarters = "Quarters"
    case thirds = "Thirds"
    case other = "Other"

    public var id: Self { self }

    public var actions: [WindowAction] {
        switch self {
        case .size: return [.maximize, .almostMaximize, .center]
        case .halves: return [.leftHalf, .rightHalf, .topHalf, .bottomHalf]
        case .quarters: return [.topLeftQuarter, .topRightQuarter, .bottomLeftQuarter, .bottomRightQuarter]
        case .thirds: return [.firstThird, .centerThird, .lastThird, .firstTwoThirds, .lastTwoThirds]
        case .other: return [.restore, .minimize, .toggleFullscreen, .previousDisplay, .nextDisplay]
        }
    }
}
