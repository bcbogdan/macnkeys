import Foundation

/// Names shortcuts and scopes for people. `appName` turns a bundle ID into an app name.
public struct ShortcutText {
    private let appName: (String) -> String

    public init(appName: @escaping (String) -> String) {
        self.appName = appName
    }

    public func title(for action: ShortcutAction) -> String {
        switch action {
        case .openApp(let bundleID, let hideIfFrontmost):
            return "\(hideIfFrontmost ? "Open or hide" : "Open") \(appName(bundleID))"
        case .openURL(let url, _):
            return Self.title(forURL: url)
        case .window(let action):
            return action.displayName
        case .spotify(let action):
            return action.displayName
        case .system(let action):
            return action.displayName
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

        guard url.scheme?.lowercased().hasPrefix("raycast") == true else {
            let shown = ["http", "https"].contains(url.scheme?.lowercased()) ? (url.host ?? "") + url.path : string
            return "Open \(shown)"
        }

        let command = url.pathComponents.last { $0 != "/" } ?? url.host ?? ""
        return "Raycast: \(command.split(separator: "-").map(\.localizedCapitalized).joined(separator: " "))"
    }
}
