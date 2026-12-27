import Foundation

public struct ShortcutRow: Identifiable, Equatable {
    public var id: String { rule.id }
    public var rule: ShortcutRule
    public var title: String
    public var scope: String
    public var keyParts: [String]
    public var spokenKeys: String
    public var warnings: [String]

    public var category: ShortcutCategory {
        ShortcutCategory(rule.action)
    }
}

public struct ShortcutSection: Identifiable, Equatable {
    public var id: ShortcutCategory { category }
    public var category: ShortcutCategory
    public var rows: [ShortcutRow]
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
        isAccessibilityGranted: Bool = true,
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
            if case .window = rule.action, rule.enabled, !isAccessibilityGranted {
                warnings.append("Needs the Accessibility permission.")
            }

            return ShortcutRow(
                rule: rule,
                title: text.title(for: rule.action),
                scope: text.scope(rule.scope),
                keyParts: KeyboardLayoutLabels.parts(for: rule.keys),
                spokenKeys: KeyChordText.spoken(rule.keys),
                warnings: warnings
            )
        }
    }

    /// Sections in a fixed order, without empty ones. Rows keep their config order.
    public func sections(
        matching query: String = "",
        category: ShortcutCategory? = nil,
        appName: (String) -> String
    ) -> [ShortcutSection] {
        let search = ShortcutSearch(query)
        let matching = rows.filter { row in
            (category == nil || row.category == category)
                && search.matches(text: Self.searchText(for: row, appName: appName), keys: row.rule.keys)
        }

        return ShortcutCategory.allCases.compactMap { category in
            let rows = matching.filter { $0.category == category }
            return rows.isEmpty ? nil : ShortcutSection(category: category, rows: rows)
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

        var parts = [row.title, row.category.title, row.scope, row.spokenKeys] + scopeApps + scopeApps.map(appName)
        switch row.rule.action {
        case .openApp(let bundleID, _): parts.append(bundleID)
        case .openURL(let url, _): parts.append(url)
        case .window, .spotify, .system: break
        }
        return parts.joined(separator: "\n")
    }
}
