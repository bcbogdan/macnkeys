import Foundation

public struct ShortcutRow: Identifiable, Equatable {
    public var id: String { rule.id }
    public var rule: ShortcutRule
    /// Says what happens, on its own: "Open Slack".
    public var title: String
    /// Enough next to the icon: "Slack".
    public var name: String
    /// Whatever makes it different from a plain shortcut.
    public var note: String?
    public var keyParts: [String]
    public var spokenKeys: String
    public var warnings: [String]

    public var category: ShortcutCategory {
        ShortcutCategory(rule.action)
    }
}

/// Builds the shortcut list from the config and everything known to be wrong with it.
@MainActor
public struct ShortcutList {
    public let rows: [ShortcutRow]

    public init(
        rules: [ShortcutRule],
        text: ShortcutText,
        registrationFailures: [HotkeyRegistrationFailure] = [],
        configWarnings: [ConfigWarning] = [],
        isAppMissing: (String) -> Bool = { _ in false }
    ) {
        let conflicts = ShortcutConflictDetector.conflicts(in: rules)
        let refusedChords = Set(registrationFailures.map(\.keyChord))

        rows = rules.map { rule in
            var warnings = configWarnings.filter { $0.shortcutID == rule.id }.map(\.message)
            warnings += conflicts
                .filter { $0.kind == .duplicate && $0.shadowed.id == rule.id }
                .map { conflict in
                    let winner = text.title(for: conflict.winner.action)
                    return conflict.isFullyShadowed
                        ? "Never runs, because “\(winner)” uses the same keys."
                        : "“\(winner)” uses the same keys and runs instead in some apps."
                }
            if rule.enabled, refusedChords.contains(rule.keys) {
                warnings.append("macOS did not accept \(KeyChordText.compact(rule.keys)). Another app may be using it.")
            }
            if case .openApp(let bundleID, _) = rule.action, isAppMissing(bundleID) {
                warnings.append("The app is not installed (\(bundleID)).")
            }

            return ShortcutRow(
                rule: rule,
                title: text.title(for: rule.action),
                name: text.name(for: rule.action),
                note: text.note(for: rule),
                keyParts: KeyboardLayoutLabels.parts(for: rule.keys),
                spokenKeys: KeyChordText.spoken(rule.keys),
                warnings: warnings
            )
        }
    }

    /// Rows keep their config order.
    public func rows(
        matching query: String,
        category: ShortcutCategory?,
        appName: (String) -> String
    ) -> [ShortcutRow] {
        if category == nil, query.isEmpty {
            return rows
        }

        let search = ShortcutSearch(query)
        return rows.filter { row in
            (category == nil || row.category == category)
                && search.matches(text: Self.searchText(for: row, appName: appName), keys: row.rule.keys)
        }
    }

    public func count(in category: ShortcutCategory?) -> Int {
        category.map { category in rows.filter { $0.category == category }.count } ?? rows.count
    }

    private static func searchText(for row: ShortcutRow, appName: (String) -> String) -> String {
        let scopeApps: [String]
        switch row.rule.scope {
        case .global(let apps), .app(let apps): scopeApps = apps
        }

        var parts = [row.title, row.category.title, row.note ?? "", row.spokenKeys] + scopeApps + scopeApps.map(appName)
        switch row.rule.action {
        case .openApp(let bundleID, _): parts.append(bundleID)
        case .openURL(let url, _): parts.append(url)
        case .window, .spotify, .system: break
        }
        return parts.joined(separator: "\n")
    }
}
