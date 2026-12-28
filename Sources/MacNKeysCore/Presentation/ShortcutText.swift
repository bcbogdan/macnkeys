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

    /// Leaves out what an icon next to it already says.
    public func name(for action: ShortcutAction) -> String {
        switch action {
        case .openApp(let bundleID, _):
            return appName(bundleID)
        case .window(let action):
            return action.displayName
        case .openURL(let url, _):
            return Self.raycastCommand(in: url) ?? title(for: action)
        case .spotify, .system:
            return title(for: action)
        }
    }

    /// `nil` for a shortcut that works everywhere and has no options set.
    public func note(for rule: ShortcutRule) -> String? {
        var notes = rule.scope == .global(exceptApps: []) ? [] : [scope(rule.scope)]
        switch rule.action {
        case .openApp(_, hideIfFrontmost: true): notes.append("Hides if in front")
        case .openURL(_, activates: false): notes.append("In background")
        default: break
        }
        return notes.isEmpty ? nil : notes.joined(separator: " · ")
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
        if let command = raycastCommand(in: string) {
            return "Raycast: \(command)"
        }

        guard let url = URLActionParser.url(from: string), ["http", "https"].contains(url.scheme?.lowercased()) else {
            return "Open \(string)"
        }

        return "Open \((url.host ?? "") + url.path)"
    }

    private static func raycastCommand(in string: String) -> String? {
        guard let url = URLActionParser.url(from: string), url.scheme?.lowercased().hasPrefix("raycast") == true else {
            return nil
        }

        let command = url.pathComponents.last { $0 != "/" } ?? url.host ?? ""
        return command.split(separator: "-").map(\.localizedCapitalized).joined(separator: " ")
    }
}
