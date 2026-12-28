public enum ShortcutCategory: String, CaseIterable, Identifiable, Sendable {
    case apps
    case windows
    case spotify
    case links
    case system

    public var id: Self { self }

    public init(_ action: ShortcutAction) {
        switch action {
        case .openApp: self = .apps
        case .window: self = .windows
        case .spotify: self = .spotify
        case .openURL: self = .links
        case .system: self = .system
        }
    }

    public var title: String {
        switch self {
        case .apps: return "Apps"
        case .windows: return "Window"
        case .spotify: return "Spotify"
        case .links: return "Links"
        case .system: return "System"
        }
    }
}
