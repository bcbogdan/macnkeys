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
        case .windows: return "Windows"
        case .spotify: return "Spotify"
        case .links: return "Links and Raycast"
        case .system: return "System"
        }
    }

    public var symbolName: String {
        switch self {
        case .apps: return "app.badge"
        case .windows: return "macwindow"
        case .spotify: return "music.note"
        case .links: return "link"
        case .system: return "camera.viewfinder"
        }
    }
}
