import Foundation

public enum ShortcutAction: Equatable, Sendable {
    /// With `hideIfFrontmost`, pressing the shortcut while the app is in front hides it.
    case openApp(bundleId: String, hideIfFrontmost: Bool = false)
    /// With `activates` false, the app handling the URL stays in the background.
    case openURL(String, activates: Bool = true)
    case window(WindowAction)
    case spotify(SpotifyAction)
    case system(SystemAction)
}

extension ShortcutAction: Codable {
    private enum CodingKeys: String, CodingKey {
        case type
        case bundleId
        case hideIfFrontmost
        case url
        case activates
        case name
    }

    private enum ActionType: String, Codable {
        case openApp
        case openURL
        case window
        case spotify
        case system
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        switch try container.decode(ActionType.self, forKey: .type) {
        case .openApp:
            self = .openApp(
                bundleId: try container.decode(String.self, forKey: .bundleId),
                hideIfFrontmost: try container.decodeIfPresent(Bool.self, forKey: .hideIfFrontmost) ?? false
            )
        case .openURL:
            self = .openURL(
                try container.decode(String.self, forKey: .url),
                activates: try container.decodeIfPresent(Bool.self, forKey: .activates) ?? true
            )
        case .window:
            self = .window(try container.decode(WindowAction.self, forKey: .name))
        case .spotify:
            self = .spotify(try container.decode(SpotifyAction.self, forKey: .name))
        case .system:
            self = .system(try container.decode(SystemAction.self, forKey: .name))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        switch self {
        case .openApp(let bundleId, let hideIfFrontmost):
            try container.encode(ActionType.openApp, forKey: .type)
            try container.encode(bundleId, forKey: .bundleId)
            if hideIfFrontmost {
                try container.encode(true, forKey: .hideIfFrontmost)
            }
        case .openURL(let url, let activates):
            try container.encode(ActionType.openURL, forKey: .type)
            try container.encode(url, forKey: .url)
            if !activates {
                try container.encode(false, forKey: .activates)
            }
        case .window(let action):
            try container.encode(ActionType.window, forKey: .type)
            try container.encode(action, forKey: .name)
        case .spotify(let action):
            try container.encode(ActionType.spotify, forKey: .type)
            try container.encode(action, forKey: .name)
        case .system(let action):
            try container.encode(ActionType.system, forKey: .type)
            try container.encode(action, forKey: .name)
        }
    }
}

public enum WindowAction: String, Codable, Equatable, CaseIterable, Sendable {
    case maximize
    case almostMaximize
    case minimize
    case leftHalf
    case rightHalf
    case topHalf
    case bottomHalf
    case topLeftQuarter
    case topRightQuarter
    case bottomLeftQuarter
    case bottomRightQuarter
    case firstThird
    case centerThird
    case lastThird
    case firstTwoThirds
    case lastTwoThirds
    case center
    case restore
    case nextDisplay
    case previousDisplay
    case toggleFullscreen

    public var displayName: String {
        switch self {
        case .maximize: return "Maximize"
        case .almostMaximize: return "Almost maximize"
        case .minimize: return "Minimize"
        case .leftHalf: return "Left half"
        case .rightHalf: return "Right half"
        case .topHalf: return "Top half"
        case .bottomHalf: return "Bottom half"
        case .topLeftQuarter: return "Top left quarter"
        case .topRightQuarter: return "Top right quarter"
        case .bottomLeftQuarter: return "Bottom left quarter"
        case .bottomRightQuarter: return "Bottom right quarter"
        case .firstThird: return "First third"
        case .centerThird: return "Center third"
        case .lastThird: return "Last third"
        case .firstTwoThirds: return "First two thirds"
        case .lastTwoThirds: return "Last two thirds"
        case .center: return "Center"
        case .restore: return "Restore previous frame"
        case .nextDisplay: return "Next display"
        case .previousDisplay: return "Previous display"
        case .toggleFullscreen: return "Toggle fullscreen"
        }
    }
}

public enum SpotifyAction: String, Codable, Equatable, CaseIterable, Sendable {
    case playPause
    case next
    case previous
    case volumeUp
    case volumeDown
    case toggleMute
    case toggleShuffle
    case toggleRepeat

    public var displayName: String {
        switch self {
        case .playPause: return "Play or pause"
        case .next: return "Next track"
        case .previous: return "Previous track"
        case .volumeUp: return "Volume up"
        case .volumeDown: return "Volume down"
        case .toggleMute: return "Mute or unmute"
        case .toggleShuffle: return "Toggle shuffle"
        case .toggleRepeat: return "Toggle repeat"
        }
    }
}

public enum SystemAction: String, Codable, Equatable, CaseIterable, Sendable {
    /// Keeps the name used before the other screenshot actions existed, so old configs still decode.
    case screenshotTool = "screenshot"
    case screenshotArea
    case screenshotWindow
    case screenshotScreen

    public var displayName: String {
        switch self {
        case .screenshotTool: return "Open screenshot tool"
        case .screenshotArea: return "Screenshot area"
        case .screenshotWindow: return "Screenshot window"
        case .screenshotScreen: return "Screenshot screen"
        }
    }
}
