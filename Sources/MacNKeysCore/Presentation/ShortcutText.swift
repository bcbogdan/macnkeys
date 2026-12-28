import Foundation

/// Names shortcuts and scopes for people. `appName` turns a bundle ID into an app name.
public struct ShortcutText {
    private let appName: (String) -> String

    public init(appName: @escaping (String) -> String) {
        self.appName = appName
    }

    public func title(for action: ShortcutAction) -> String {
        switch action {
        case .openApp(let bundleID, _):
            return "Open \(appName(bundleID))"
        case .openURL(let url, _):
            return Self.title(forURL: url)
        case .window(let action):
            return Self.title(for: action)
        case .spotify(let action):
            return action.displayName
        case .system(let action):
            return action.displayName
        }
    }

    /// What kind of action it is, and where it works unless that is everywhere.
    public func detail(for rule: ShortcutRule) -> String {
        let kind = Self.kind(of: rule.action)
        return rule.scope == .global(exceptApps: []) ? kind : "\(kind) · \(scope(rule.scope))"
    }

    private static func kind(of action: ShortcutAction) -> String {
        switch action {
        case .openApp(_, hideIfFrontmost: true): return "Launch application, hide if in front"
        case .openApp: return "Launch application"
        case .window: return "Window action"
        case .spotify: return "Spotify control"
        case .openURL(let url, _): return isRaycast(URLActionParser.url(from: url)) ? "Raycast command" : "Open link"
        case .system: return "Screenshot"
        }
    }

    private static func title(for action: WindowAction) -> String {
        switch action {
        case .restore: return "Restore previous window size"
        case .nextDisplay: return "Move window to next display"
        case .previousDisplay: return "Move window to previous display"
        case .toggleFullscreen: return "Toggle fullscreen"
        default: return "\(action.displayName) window"
        }
    }

    public func scope(_ scope: ShortcutScope) -> String {
        switch scope {
        case .global(let exceptApps):
            return exceptApps.isEmpty ? "Everywhere" : "Except \(list(exceptApps))"
        case .app(let apps):
            return "Only in \(list(apps))"
        }
    }

    private func list(_ bundleIDs: [String]) -> String {
        let names = bundleIDs.prefix(2).map(appName).joined(separator: ", ")
        return bundleIDs.count > 2 ? "\(names) + \(bundleIDs.count - 2)" : names
    }

    /// raycast://extensions/raycast/clipboard-history/clipboard-history reads as "Raycast: Clipboard History".
    private static func title(forURL string: String) -> String {
        guard let url = URLActionParser.url(from: string) else {
            return "Open \(string)"
        }

        guard isRaycast(url) else {
            let shown = ["http", "https"].contains(url.scheme?.lowercased()) ? (url.host ?? "") + url.path : string
            return "Open \(shown)"
        }

        let command = url.pathComponents.last { $0 != "/" } ?? url.host ?? ""
        return "Raycast: \(command.split(separator: "-").map(\.localizedCapitalized).joined(separator: " "))"
    }

    private static func isRaycast(_ url: URL?) -> Bool {
        url?.scheme?.lowercased().hasPrefix("raycast") == true
    }
}
